"""Font generator for Wellface.

Downloads the V1 source fonts from Google Fonts and reads the pinned
Wellface 2 sources fetched by scripts/get-design-fonts.sh. It writes:

- resources-round-<W>x<H>/fonts/<name>.fnt + <name>.png: text BMFont, one
  8-bit grayscale page per font, white on black (the compiler reads coverage
  as brightness);
- resources-round-<W>x<H>/fonts/fonts.xml: the font resources, antialiased,
  with a filter;
- licenses/OFL-<family>.txt: the license of every source font used, shared
  by every size;
- source-round-<W>x<H>/FontCatalog.mc: the font catalog, one entry per font
  (the icon font included) holding its resource, glyph set, exactly the
  xadvance values written to its .fnt, base, cap height and letter spacing,
  plus the code point of every icon. FaceModel measures text and the
  renderer loads and draws fonts through the same entry.

The pixel size of each V1 font comes from tools/layoutgen/generate.py's
font_sizes(): the master's sizes (tools/fontgen/roles.py) at 416x416,
scaled half up by W/416 at any other size, then that size's `[fonts]`
overrides. The icon size and the time font's cells and digit height come
from the size's source-round-<W>x<H>/Layout.mc (ICON_SIZE,
V1_TIME_DIGIT_ADVANCE, V1_TIME_COLON_ADVANCE, V1_TIME_DIGIT_HEIGHT), read through
tools/layoutgen/layoutmc.py, so the layout and the fonts share one source:
every digit and the colon are forced into those cells, the icons are drawn
from the design's 24-unit grid at ICON_SIZE, and the checks below hold at
every size.

The Wellface 2 sizes come directly from Layout.mc. The glyph sets come
from the design spec. The digit and colon cells use rounded source advances
as in the design, and FontCatalog exposes both widths.

V1 reads google/fonts at GOOGLE_FONTS_COMMIT, or the latest main when
it is unset, and records the resolved SHA in tools/fontgen/FONTS_COMMIT.
Run via scripts/gen-fonts.sh to verify the Wellface 2 sources and generate
every size folder.
"""

from __future__ import annotations

import importlib.util
import json
import math
import os
import re
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass, replace
from fractions import Fraction
from pathlib import Path

from fontTools.pens.basePen import BasePen
from fontTools.pens.boundsPen import BoundsPen
from fontTools.svgLib.path import parse_path
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
LICENSE_DIR = ROOT / "licenses"
# The google/fonts commit the fonts in the repo were generated from.
FONTS_COMMIT = ROOT / "tools" / "fontgen" / "FONTS_COMMIT"
DESIGN = ROOT / "design" / "wellface-2"


def _load(name: str, path: Path):
    """The module at `path`, registered as `name` before it runs (its
    dataclasses look their module up), or the one already registered.
    python3 -I leaves this folder off sys.path, so modules load by path."""
    if name in sys.modules:
        return sys.modules[name]
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    try:
        spec.loader.exec_module(module)
    except BaseException:
        del sys.modules[name]
        raise
    return module


# The Layout.mc evaluator and the layout generator (font_sizes), which loads
# the font roles; all share one LayoutError.
layoutmc = _load("layoutmc", ROOT / "tools" / "layoutgen" / "layoutmc.py")
layoutgen = _load("layoutgen", ROOT / "tools" / "layoutgen" / "generate.py")

REPO_API = "https://api.github.com/repos/google/fonts"
RAW = "https://raw.githubusercontent.com/google/fonts"

# Glyphs are rendered at this multiple of the target size and box-filtered
# down, from the font's unhinted geometry.
SUPERSAMPLE = 4
# Empty pixels kept around each glyph while rendering (1x).
MARGIN = 4
# Width of the texture page and the gap between glyphs on it.
PAGE_WIDTH = 256
SPACING = 1

DIGITS = "0123456789"
LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"


# --- Sources ------------------------------------------------------------------

@dataclass
class SourceFont:
    """A font file ready to render, and where it came from."""
    path: Path
    face: str          # name written to the .fnt (no spaces: the compiler splits on them)
    license_name: str  # OFL-<license_name>.txt
    license_text: bytes
    origin: str        # one line for the report


class GoogleFonts:
    """Reads google/fonts at one commit, so every file comes from the same tree:
    the latest on main, or GOOGLE_FONTS_COMMIT when set, to rebuild exactly
    the fonts generated from that commit (docs/build.md, "Fonts")."""

    def __init__(self, work: Path):
        self.work = work
        ref = os.environ.get("GOOGLE_FONTS_COMMIT") or "main"
        self.sha = _get(f"{REPO_API}/commits/{urllib.parse.quote(ref)}",
                        accept="application/vnd.github.sha").decode().strip()

    def list(self, folder: str) -> list[str]:
        try:
            items = json.loads(_get(f"{REPO_API}/contents/{folder}?ref={self.sha}"))
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return []
            raise
        return [item["name"] for item in items]

    def fetch(self, folder: str, name: str) -> bytes:
        quoted = urllib.parse.quote(name)
        return _get(f"{RAW}/{self.sha}/{folder}/{quoted}")

    def save(self, folder: str, name: str) -> Path:
        path = self.work / name
        path.write_bytes(self.fetch(folder, name))
        return path


def _get(url: str, accept: str | None = None) -> bytes:
    request = urllib.request.Request(url, headers={"User-Agent": "fontgen"})
    if accept:
        request.add_header("Accept", accept)
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read()


# Big Shoulders Display is the opsz=72 subspace of the variable "Big Shoulders"
# family (ofl/bigshouldersdisplay/config.yaml in google/fonts).
DISPLAY_OPSZ = 72


def big_shoulders_display_extrabold(gf: GoogleFonts) -> SourceFont:
    """The time font: a static Display ExtraBold if Google Fonts still
    publishes one, otherwise the variable family instanced at wght 800 and
    the Display opsz."""
    display = "ofl/bigshouldersdisplay"
    display_files = gf.list(display)
    static_name = "BigShouldersDisplay-ExtraBold.ttf"
    for folder, files in ((display, display_files),
                          (f"{display}/static", gf.list(f"{display}/static")
                           if "static" in display_files else [])):
        if static_name in files:
            return SourceFont(
                path=gf.save(folder, static_name),
                face="BigShouldersDisplay-ExtraBold",
                license_name="BigShoulders",
                license_text=gf.fetch(display, "OFL.txt"),
                origin=f"static {folder}/{static_name} @ google/fonts {gf.sha[:12]}",
            )

    if "config.yaml" in display_files:
        config = gf.fetch(display, "config.yaml").decode()
        match = re.search(r"axes:\s*opsz=(\d+)", config)
        if not match or int(match.group(1)) != DISPLAY_OPSZ:
            raise SystemExit(f"{display}/config.yaml no longer subspaces opsz={DISPLAY_OPSZ}")
    else:
        print(f"note: {display}/config.yaml not found; opsz {DISPLAY_OPSZ} not re-verified")

    family = "ofl/bigshoulders"
    variable = "BigShoulders[opsz,wght].ttf"
    if variable not in gf.list(family):
        raise SystemExit(f"{family}/{variable} is not published any more")
    source = TTFont(gf.save(family, variable))
    instance = instancer.instantiateVariableFont(source, {"wght": 800, "opsz": DISPLAY_OPSZ})
    path = gf.work / "BigShouldersDisplay-ExtraBold.ttf"
    instance.save(path)
    return SourceFont(
        path=path,
        face="BigShouldersDisplay-ExtraBold",
        license_name="BigShoulders",
        license_text=gf.fetch(family, "OFL.txt"),
        origin=(f"{family}/{variable} instanced at wght 800, opsz {DISPLAY_OPSZ} "
                f"@ google/fonts {gf.sha[:12]} (no static Display ExtraBold published)"),
    )


def manrope(gf: GoogleFonts, weight: int) -> SourceFont:
    """Manrope at one weight: a static file if Google Fonts publishes one,
    otherwise the variable family instanced at that weight."""
    folder = "ofl/manrope"
    names = {700: "Bold", 800: "ExtraBold"}
    face = f"Manrope-{names[weight]}"
    files = gf.list(folder)
    license_text = gf.fetch(folder, "OFL.txt")
    for sub, sub_files in ((folder, files),
                           (f"{folder}/static", gf.list(f"{folder}/static")
                            if "static" in files else [])):
        if f"{face}.ttf" in sub_files:
            return SourceFont(
                path=gf.save(sub, f"{face}.ttf"),
                face=face,
                license_name="Manrope",
                license_text=license_text,
                origin=f"static {sub}/{face}.ttf @ google/fonts {gf.sha[:12]}",
            )

    variable = "Manrope[wght].ttf"
    if variable not in files:
        raise SystemExit(f"{folder}/{variable} is not published any more")
    source = TTFont(gf.save(folder, variable))
    instance = instancer.instantiateVariableFont(source, {"wght": weight})
    path = gf.work / f"{face}.ttf"
    instance.save(path)
    return SourceFont(
        path=path,
        face=face,
        license_name="Manrope",
        license_text=license_text,
        origin=(f"{folder}/{variable} instanced at wght {weight} "
                f"@ google/fonts {gf.sha[:12]} (no static {face} published)"),
    )


SOURCES = {
    "big-shoulders-display-800": big_shoulders_display_extrabold,
    "manrope-800": lambda gf: manrope(gf, 800),
    "manrope-700": lambda gf: manrope(gf, 700),
}


# --- Fonts to generate ----------------------------------------------------------

@dataclass
class FontSpec:
    resource_id: str  # Rez.Fonts.<resource_id>
    file: str         # resources-round-<W>x<H>/fonts/<file>.fnt and .png
    font_id: str      # FONT_<font_id>, the font's id in the catalog
    source: str       # key in the source font table
    size: int         # pixels per em
    glyphs: str
    # Every digit gets this advance (px), its glyph centered in the cell;
    # None keeps the font's own advances.
    tabular_advance: int | None = None
    # Other glyphs forced into a cell of this advance (px), centered the same way.
    cells: dict[str, int] | None = None
    tracking: int = 0  # px added to every xadvance (baked-in letter spacing)
    # Asserted height of "0" above the baseline in px, +-1: the design's
    # measureText("0").actualBoundingBoxAscent, so the overshoot below the
    # baseline is not counted.
    digit_height: float | None = None
    # Asserted xadvances (px) of these glyphs, as the design measures them.
    advances: dict[str, int] | None = None
    # The Layout.mc constant behind an asserted value, named when a check
    # fails: keyed "digit_height", "digits" (tabular_advance) or a glyph in cells.
    constants: dict[str, str] | None = None
    # Wellface 2 centers the source advance before rounding to a pixel.
    center_on_exact_advance: bool = False
    ceil_advances: str = ""


def v1_specs(layout: dict, sizes: dict[str, int]) -> list[FontSpec]:
    """The V1 fonts, for a size's layout constants and font pixel
    sizes (role -> px, from layoutgen.font_sizes)."""
    return [
        # The time, filled, in both normal mode and Always On (Q12) (Q8/Q16:
        # 86 px on the master). The source digits are proportional; the
        # design gives every digit a V1_TIME_DIGIT_ADVANCE cell and the colon a
        # V1_TIME_COLON_ADVANCE one, both forced, so "08:42" is Layout's
        # V1_TIME_WIDTH. V1_TIME_DIGIT_HEIGHT is the size's own (scaled once, by
        # layoutgen), checked against the rendered "0".
        FontSpec("V1Time", "time", "V1_TIME", "big-shoulders-display-800", sizes["V1Time"],
                 DIGITS + ":", tabular_advance=layout["V1_TIME_DIGIT_ADVANCE"],
                 cells={":": layout["V1_TIME_COLON_ADVANCE"]},
                 digit_height=layout["V1_TIME_DIGIT_HEIGHT"],
                 advances={"0": layout["V1_TIME_DIGIT_ADVANCE"], ":": layout["V1_TIME_COLON_ADVANCE"]},
                 constants={"digit_height": "V1_TIME_DIGIT_HEIGHT", "digits": "V1_TIME_DIGIT_ADVANCE",
                            ":": "V1_TIME_COLON_ADVANCE"}),
        # The date, for example "THU 12/11" (Q38): letter spacing 2 px at
        # every size (M14).
        FontSpec("Date", "date", "DATE", "manrope-800", sizes["Date"],
                 LETTERS + DIGITS + "/ ", tracking=2),
        # The center field's number.
        FontSpec("NumberLarge", "number_large", "NUMBER_LARGE", "manrope-800",
                 sizes["NumberLarge"], DIGITS + "-"),
        # The left and right numbers by character count (<= 3, 4, >= 5): medium,
        # small and extra small; the small and extra-small fonts also draw the
        # step number, with its thousands dot.
        FontSpec("NumberMedium", "number_medium", "NUMBER_MEDIUM", "manrope-800",
                 sizes["NumberMedium"], DIGITS + "-"),
        FontSpec("NumberSmall", "number_small", "NUMBER_SMALL", "manrope-800",
                 sizes["NumberSmall"], DIGITS + ".-"),
        FontSpec("NumberXSmall", "number_xsmall", "NUMBER_XSMALL", "manrope-800",
                 sizes["NumberXSmall"], DIGITS + ".-"),
        # The bottom field's "/ goal", for example "/ 3.110".
        FontSpec("Goal", "goal", "GOAL", "manrope-700", sizes["Goal"], DIGITS + "./ "),
    ]


def saira_fonts(layout: dict) -> tuple[list[FontSpec], dict[str, SourceFont]]:
    """The Wellface 2 bitmap specs and their verified local sources."""
    fonts = json.loads((DESIGN / "out" / "spec.json").read_text())["fonts"]
    font_dir = DESIGN / "fonts"
    license_text = (font_dir / "OFL-Saira.txt").read_bytes()
    pin = (DESIGN / "FONTS_COMMIT").read_text().strip()
    roles = (
        ("Time", "Time", "saira_time", "TIME", "TIME_SIZE"),
        ("Body Battery", "BodyBattery", "body_battery", "BODY_BATTERY", "BB_SIZE"),
        ("Text", "Text", "text", "TEXT", "TEXT_SIZE"),
        ("Small", "Small", "small", "SMALL", "SMALL_SIZE"),
    )
    specs = []
    sources = {}
    for role, resource, file, font_id, size_constant in roles:
        entry = fonts[role]
        filename = entry["file"]
        if filename not in sources:
            # The OFL reserves the Saira name for the original font.
            face = "Wellface2-Time" if role == "Time" else "Wellface2-Readout"
            sources[filename] = SourceFont(
                font_dir / filename, face, "Saira", license_text,
                f"design font {filename} @ google/fonts {pin[:12]}",
            )
        specs.append(FontSpec(resource, file, font_id, filename,
                              layout[size_constant], entry["glyphs"]))

    time, _, text, _ = specs
    with TTFont(sources[time.source].path) as tt:
        cmap = tt.getBestCmap()
        scale = Fraction(time.size, tt["head"].unitsPerEm)
        advances = {c: tt["hmtx"][cmap[ord(c)]][0] * scale for c in time.glyphs}
        time.tabular_advance = math.floor(max(advances[c] for c in DIGITS) + Fraction(1, 2))
        time.cells = {":": math.floor(advances[":"] + Fraction(1, 2))}
    time.center_on_exact_advance = True
    # At 360 px, rounding the slash down makes the tracked 28/12 over 1 px too narrow.
    # Date tracking is applied between glyphs by the date layout. Metrics use Text untracked.
    text.ceil_advances = "/"
    return specs, sources


def _fix(spec: FontSpec, key: str) -> str:
    """Where to adjust the value behind a failed check."""
    name = (spec.constants or {}).get(key)
    if name is None:
        return ""
    return (f"; adjust {name} in the size's Layout.mc (at a generated size, override it "
            "in [layout] of tools/layoutgen/overrides/round-<W>x<H>.toml)")


# --- Icons ----------------------------------------------------------------------

@dataclass
class Icon:
    name: str        # FontCatalog.ICON_<name>, the code point
    code_point: int  # in the Private Use Area
    path: str        # SVG path on the design's 24-unit grid (IC in the design's source)
    # None: filled (nonzero). Otherwise a stroke this wide on the 24-unit
    # grid, with round joins and caps and no fill.
    stroke: float | None = None


# The icon font: every icon is one glyph, ICON_SIZE px square, drawn from its
# box's top-left corner (the glyph keeps its place inside the box). ICON_SIZE
# is Layout's, so the face places the icons on the same box; main() passes
# it in. The paths are on the design's ICON_GRID-unit grid, scaled to
# ICON_SIZE (exactly 1 at 24 px).
ICON_GRID = 24
ICON_FONT_ID = "Icons"  # Rez.Fonts.Icons
ICON_FONT_CATALOG_ID = "ICONS"  # FONT_ICONS
ICON_FONT_FILE = "icons"
ICONS = [
    Icon("BOLT", 0xE000, "M13.5 2 L5 13.5 H11 L10 22 L19 10 H13 Z"),
    Icon("STRESS", 0xE001, "M2 12 H6 L9 5 L13.5 19 L16.5 9 L18.5 12 H22", stroke=2.5),
    # HEART in the design's source (drawn by its own 'heart' op, not IC).
    Icon("HEART", 0xE002, "M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3"
         "c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5"
         "c0 3.78-3.4 6.86-8.55 11.54L12 21.35z"),
    Icon("FOOT", 0xE003, "M8 2.5c2 0 3.2 2.3 3.2 5.2S10 13 8 13 4.8 10.6 4.8 7.7 6 2.5 8 2.5z "
         "M16 7c2 0 3.2 2.3 3.2 5.2S18 17.5 16 17.5s-3.2-2.4-3.2-5.3S14 7 16 7z "
         "M6 14.5h4v2.5a2 2 0 0 1-4 0z M14 19h4v1a2 2 0 0 1-4 0z"),
]

# Wellface 2 has its own shapes and anchors, in each size's Layout.mc.
WELLFACE2_ICONS = (
    ("FOOTPRINT", 0xE010),
    ("CHEVRON", 0xE011),
    ("STRESS", 0xE012),
    ("BOLT", 0xE013),
    ("HEART", 0xE014),
    ("STRESS_FLAT", 0xE015),
    ("BATTERY", 0xE016),
)

# --- Rendering ------------------------------------------------------------------

@dataclass
class Glyph:
    char: str
    image: Image.Image  # cropped coverage, L
    xoffset: int
    yoffset: int
    xadvance: int
    x: int = 0
    y: int = 0


@dataclass
class Metrics:
    line_height: int
    base: int
    cap_height: int  # OS/2 sCapHeight, rounded


def render_font(spec: FontSpec, src: SourceFont) -> tuple[list[Glyph], Metrics]:
    tt = TTFont(src.path)
    upm = tt["head"].unitsPerEm
    scale = spec.size / upm
    cmap = tt.getBestCmap()
    glyph_set = tt.getGlyphSet()

    missing = [c for c in spec.glyphs if ord(c) not in cmap]
    if missing:
        raise SystemExit(f"{spec.file}: {src.face} has no glyph for {missing!r}")

    hhea = tt["hhea"]
    base = round(hhea.ascent * scale)
    metrics = Metrics(line_height=round((hhea.ascent - hhea.descent) * scale), base=base,
                      cap_height=round(tt["OS/2"].sCapHeight * scale))

    if spec.digit_height is not None:
        pen = BoundsPen(glyph_set)
        glyph_set[cmap[ord("0")]].draw(pen)
        _, _, _, y_max = pen.bounds
        height = y_max * scale
        if abs(height - spec.digit_height) > 1:
            raise SystemExit(f"{spec.file}: '0' rises {height:.2f} px above the baseline, "
                             f"expected {spec.digit_height} +-1{_fix(spec, 'digit_height')}")

    advances = {c: tt["hmtx"][cmap[ord(c)]][0] * scale for c in spec.glyphs}

    ss = SUPERSAMPLE
    font = ImageFont.truetype(str(src.path), spec.size * ss,
                              layout_engine=ImageFont.Layout.BASIC)
    glyphs = []
    for c in spec.glyphs:
        advance = math.ceil(advances[c]) if c in spec.ceil_advances else round(advances[c])
        width = advance + 2 * MARGIN + spec.size  # room for any overhang
        height = metrics.line_height + 2 * MARGIN + spec.size // 2
        big = Image.new("L", (width * ss, height * ss), 0)
        origin_x, origin_y = MARGIN + spec.size // 2, MARGIN + base
        ImageDraw.Draw(big).text((origin_x * ss, origin_y * ss), c, font=font,
                                 fill=255, anchor="ls")
        image = big.reduce(ss)

        bbox = image.getbbox()
        if bbox is None:
            if not c.isspace():
                raise SystemExit(f"{spec.file}: glyph {c!r} renders empty")
            bbox = (origin_x, origin_y - base, origin_x, origin_y - base)  # 0x0 glyph
        shift = 0
        cell, cell_key = (spec.cells or {}).get(c), c
        if cell is None and spec.tabular_advance is not None and c in DIGITS:
            cell, cell_key = spec.tabular_advance, "digits"
        if cell is not None:
            ink = bbox[2] - bbox[0]
            if ink > cell:
                raise SystemExit(f"{spec.file}: {c!r} ink is {ink} px, wider than its "
                                 f"{cell} px cell{_fix(spec, cell_key)}")
            if spec.center_on_exact_advance:
                shift = round((cell - advances[c]) / 2)
            else:
                shift = (cell - advance) // 2
            advance = cell
            left = bbox[0] - origin_x + shift
            if left < 0 or left + ink > advance:
                raise SystemExit(f"{spec.file}: {c!r} ink spans {left}..{left + ink} px, "
                                 f"outside its {advance} px cell{_fix(spec, cell_key)}")
        glyphs.append(Glyph(
            char=c,
            image=image.crop(bbox),
            xoffset=bbox[0] - origin_x + shift,
            yoffset=bbox[1] - (origin_y - base),
            xadvance=advance + spec.tracking,
        ))
    for c, expected in (spec.advances or {}).items():
        actual = next(g.xadvance for g in glyphs if g.char == c)
        if actual != expected:
            raise SystemExit(f"{spec.file}: {c!r} advances {actual} px, expected {expected}")
    return glyphs, metrics


@dataclass
class Contour:
    points: list[tuple[float, float]]
    closed: bool = False


class PolygonPen(BasePen):
    """Collects every contour as a polyline, curves flattened into short lines."""

    CURVE_STEPS = 16

    def __init__(self) -> None:
        super().__init__(None)
        self.contours: list[Contour] = []

    def _moveTo(self, pt):
        self.contours.append(Contour([pt]))

    def _lineTo(self, pt):
        self.contours[-1].points.append(pt)

    def _curveToOne(self, pt1, pt2, pt3):
        points, n = self.contours[-1].points, self.CURVE_STEPS
        x0, y0 = points[-1]
        for i in range(1, n + 1):
            t = i / n
            a, b, c, d = (1 - t) ** 3, 3 * (1 - t) ** 2 * t, 3 * (1 - t) * t * t, t ** 3
            points.append((a * x0 + b * pt1[0] + c * pt2[0] + d * pt3[0],
                           a * y0 + b * pt1[1] + c * pt2[1] + d * pt3[1]))

    def _closePath(self):
        self.contours[-1].closed = True

    def _endPath(self):
        pass


def stroke_polyline(draw: ImageDraw.ImageDraw, points: list[tuple[float, float]],
                    width: float) -> None:
    """A stroke with round joins and caps: a disc on every vertex and a
    rectangle along every segment, which together are exactly the stroke."""
    half = width / 2
    for x, y in points:
        draw.ellipse((x - half, y - half, x + half, y + half), fill=255)
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        length = ((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5
        if length == 0:
            continue
        nx, ny = -(y1 - y0) / length * half, (x1 - x0) / length * half
        draw.polygon([(x0 + nx, y0 + ny), (x1 + nx, y1 + ny),
                      (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)], fill=255)


def render_icons(icon_size: int) -> tuple[list[Glyph], Metrics]:
    """Each icon at ICON_SIZE px, supersampled like the text fonts, either
    filled or stroked; the grid and the stroke scale by icon_size / ICON_GRID.
    Filled contours are drawn one by one and merged, which equals the nonzero
    rule as long as no contour cuts a hole into another (true for every
    icon)."""
    ss = SUPERSAMPLE
    k = icon_size / ICON_GRID
    glyphs = []
    for icon in ICONS:
        if not 0xE000 <= icon.code_point <= 0xF8FF:
            raise SystemExit(f"icon {icon.name}: U+{icon.code_point:04X} is not in the PUA")
        pen = PolygonPen()
        parse_path(icon.path, pen)
        side = icon_size + 2 * MARGIN
        big = Image.new("L", (side * ss, side * ss), 0)
        draw = ImageDraw.Draw(big)
        for contour in pen.contours:
            points = [((MARGIN + x * k) * ss, (MARGIN + y * k) * ss) for x, y in contour.points]
            if icon.stroke is None:
                draw.polygon(points, fill=255)
            else:
                stroke_polyline(draw, points + points[:1] if contour.closed else points,
                                icon.stroke * k * ss)
        image = big.reduce(ss)
        bbox = image.getbbox()
        if bbox is None:
            raise SystemExit(f"icon {icon.name} renders empty")
        glyphs.append(Glyph(
            char=chr(icon.code_point),
            image=image.crop(bbox),
            xoffset=bbox[0] - MARGIN,
            yoffset=bbox[1] - MARGIN,
            xadvance=icon_size,
        ))
    return glyphs, Metrics(line_height=icon_size, base=icon_size, cap_height=icon_size)


def render_wellface2_icons(layout: dict) -> tuple[list[Glyph], Metrics]:
    # Leave enough room around the anchor for the wave and the full height
    # of the bolt. An even advance places the center on a whole pixel.
    half = max(layout["BOLT_HALF_SIZE"],
               math.ceil(layout["STRESS_ICON_WIDTH"] / 2) + layout["ICON_PEN"],
               math.ceil(layout["FOOT_SEPARATION_Y"] / 2) + layout["FOOT_HEEL_DROP"]
               + layout["FOOT_HEEL_RADIUS"]) + MARGIN
    size = 2 * half
    ss = SUPERSAMPLE
    glyphs = []
    for name, code_point in WELLFACE2_ICONS:
        image = Image.new("L", (size * ss, size * ss))
        draw = ImageDraw.Draw(image)

        def point(x, y):
            return (half + x) * ss, (half + y) * ss

        if name == "FOOTPRINT":
            w, h = layout["FOOT_SOLE_WIDTH"] / 2, layout["FOOT_SOLE_HEIGHT"] / 2
            radius = layout["FOOT_HEEL_RADIUS"]
            for direction in (-1, 1):
                x = direction * layout["FOOT_SEPARATION_X"] / 2
                y = -direction * layout["FOOT_SEPARATION_Y"] / 2
                draw.rounded_rectangle((*point(x - w, y - h), *point(x + w, y + h)),
                                       radius=w * ss, fill=255)
                heel = y + layout["FOOT_HEEL_DROP"]
                draw.ellipse((*point(x - radius, heel - radius), *point(x + radius, heel + radius)),
                             fill=255)
        elif name == "CHEVRON":
            w, h = layout["CHEVRON_HALF_WIDTH"], layout["CHEVRON_HALF_HEIGHT"]
            pen = layout["ICON_PEN"]
            length = math.hypot(w, 2 * h)
            nx, ny = pen * h / length, pen * w / (2 * length)
            for y in (-layout["CHEVRON_OFFSET"], layout["CHEVRON_OFFSET"]):
                stroke_polyline(draw, [point(-w, y + h), point(0, y - h), point(w, y + h)],
                                pen * ss)
                # The SVG uses a miter at the peak and round caps at the ends.
                draw.polygon([point(-nx, y - h - ny), point(0, y - h - pen * length / (2 * w)),
                              point(nx, y - h - ny)], fill=255)
        elif name in ("STRESS", "STRESS_FLAT"):
            width = layout["STRESS_ICON_WIDTH"]
            amplitude = layout["STRESS_ICON_AMPLITUDE"]
            segments = layout["STRESS_ICON_SEGMENTS"]
            cycles = layout["STRESS_ICON_HALF_CYCLES"]
            points = ([point(-width / 2, 0), point(width / 2, 0)] if name == "STRESS_FLAT" else
                      [point(width * i / segments - width / 2,
                             -amplitude * math.cos(math.pi * i * cycles / segments))
                       for i in range(segments + 1)])
            stroke_polyline(draw, points, layout["ICON_PEN"] * ss)
        elif name == "BOLT":
            factor = layout["BOLT_HALF_SIZE"] / 1000
            draw.polygon([point(x * factor, y * factor) for x, y in layout["BOLT_VERTICES_X1000"]],
                         fill=255)
        elif name == "HEART":
            factor = layout["HEART_HALF_SIZE"] / 1000
            dx, dy, radius = (n * factor for n in layout["HEART_LOBE_X1000"])
            for x in (-dx, dx):
                draw.ellipse((*point(x - radius, dy - radius), *point(x + radius, dy + radius)),
                             fill=255)
            draw.polygon([point(x * factor, y * factor) for x, y in layout["HEART_TIP_X1000"]],
                         fill=255)
        elif name == "BATTERY":
            w, h = layout["BATTERY_WIDTH"] / 2, layout["BATTERY_HEIGHT"] / 2
            pen = layout["BATTERY_PEN"] / 2
            corner = layout["BATTERY_CORNER"]
            draw.rounded_rectangle((*point(-w - pen, -h - pen), *point(w + pen, h + pen)),
                                   radius=(corner + pen) * ss, fill=255)
            draw.rounded_rectangle((*point(-w + pen, -h + pen), *point(w - pen, h - pen)),
                                   radius=(corner - pen) * ss, fill=0)
            nub = layout["BATTERY_NUB_HEIGHT"] / 2
            draw.rectangle((*point(w, -nub), *point(w + layout["BATTERY_NUB_WIDTH"], nub)),
                           fill=255)

        image = image.reduce(ss)
        bounds = image.getbbox()
        if bounds is None:
            raise SystemExit(f"Wellface 2 icon {name} renders empty")
        # On the simulator the battery outline lands one device row low
        # relative to its fill rectangle. Raise the glyph to open the top gap.
        yoffset = bounds[1] - (1 if name == "BATTERY" else 0)
        glyphs.append(Glyph(chr(code_point), image.crop(bounds), bounds[0], yoffset, size))
    return glyphs, Metrics(size, half, size)


def pack(glyphs: list[Glyph]) -> Image.Image:
    """Row packing onto one page, SPACING px between glyphs."""
    x = y = row_height = 0
    for g in glyphs:
        if x + g.image.width > PAGE_WIDTH:
            x, y, row_height = 0, y + row_height + SPACING, 0
        g.x, g.y = x, y
        x += g.image.width + SPACING
        row_height = max(row_height, g.image.height)
    used_width = max(g.x + g.image.width for g in glyphs)
    page = Image.new("L", (used_width, y + row_height), 0)
    for g in glyphs:
        if g.image.width and g.image.height:
            page.paste(g.image, (g.x, g.y))
    return page


# --- Output ---------------------------------------------------------------------

def write_fnt(font_dir: Path, file: str, face: str, size: int, glyphs: list[Glyph],
              metrics: Metrics, page: Image.Image) -> None:
    """Text BMFont with single spaces only: the compiler splits tokens on one space."""
    lines = [
        f'info face="{face}" size={size} bold=0 italic=0 charset="" unicode=1 '
        f"stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing={SPACING},{SPACING} outline=0",
        f"common lineHeight={metrics.line_height} base={metrics.base} "
        f"scaleW={page.width} scaleH={page.height} pages=1 packed=0",
        f'page id=0 file="{file}.png"',
        f"chars count={len(glyphs)}",
    ]
    for g in glyphs:
        lines.append(
            f"char id={ord(g.char)} x={g.x} y={g.y} width={g.image.width} "
            f"height={g.image.height} xoffset={g.xoffset} yoffset={g.yoffset} "
            f"xadvance={g.xadvance} page=0 chnl=15")
    (font_dir / f"{file}.fnt").write_text("\n".join(lines) + "\n")
    page.save(font_dir / f"{file}.png", optimize=True)


def filter_attr(glyphs: str) -> str:
    out = []
    for c in glyphs:
        if " " <= c <= "~" and c not in '"&<>\\':
            out.append(c)
        elif ord(c) <= 0xFFFF:
            out.append(f"\\u{ord(c):04X}")
        else:
            raise SystemExit(f"filter cannot hold {c!r} (outside the BMP)")
    return "".join(out)


def write_fonts_xml(font_dir: Path, specs: list[FontSpec]) -> None:
    fonts = [(spec.resource_id, spec.file, spec.glyphs) for spec in specs]
    fonts.append((ICON_FONT_ID, ICON_FONT_FILE, "".join(chr(icon.code_point) for icon in ICONS)))
    write_font_resources(font_dir, fonts)


def write_font_resources(font_dir: Path, fonts: list[tuple[str, str, str]]) -> None:
    lines = ["<!-- Generated by tools/fontgen/generate.py. Do not edit. -->", "<fonts>"]
    for resource_id, file, glyphs in fonts:
        lines.append(f'    <font id="{resource_id}" filename="{file}.fnt" '
                     f'antialias="true" filter="{filter_attr(glyphs)}"/>')
    lines.append("</fonts>")
    (font_dir / "fonts.xml").write_text("\n".join(lines) + "\n")


def monkey_char(c: str) -> str:
    if c == "'" or c == "\\":
        return f"'\\{c}'"
    if " " <= c <= "~":
        return f"'{c}'"
    return f"(0x{ord(c):04X}).toChar()"


def monkey_string(text: str) -> str:
    """A Monkey C String expression: printable ASCII as literals, anything
    else as (0xXXXX).toChar(), concatenated onto a String."""
    parts, literal = [], ""
    for c in text:
        if " " <= c <= "~" and c not in '"\\':
            literal += c
            continue
        if literal:
            parts.append(f'"{literal}"')
            literal = ""
        parts.append(monkey_char(c))
    if literal:
        parts.append(f'"{literal}"')
    if not parts or not parts[0].startswith('"'):
        parts.insert(0, '""')
    return " + ".join(parts)


@dataclass
class CatalogEntry:
    font_id: str
    resource_id: str
    description: str
    glyphs: list[Glyph]
    metrics: Metrics
    letter_spacing: int


def write_catalog(path: Path, entries: list[CatalogEntry], legacy_count: int,
                  icon_size: int, time: FontSpec) -> None:
    lines = [
        "// Generated by tools/fontgen/generate.py. Do not edit; run scripts/gen-fonts.sh.",
        "import Toybox.Lang;",
        "",
        "// Stable font IDs across the app, test and capture builds.",
        "enum FontId {",
    ]
    lines += [f"    FONT_{e.font_id}{',' if i < len(entries) - 1 else ''}"
              for i, e in enumerate(entries)]
    lines += [
        "}",
        "",
        "// One generated font, described once. FaceModel measures and places",
        "// text with it; the renderer loads and draws the same font from it.",
        "class FontEntry {",
        "    // Rez.Fonts.<name>, loaded by the renderer.",
        "    public var resource as ResourceId;",
        "    public var name as String;",
        "    // Every glyph in the font (its resource filter), in order.",
        "    public var glyphs as String;",
        "    // Every glyph's xadvance exactly as written to its .fnt, so measured",
        "    // and drawn widths agree.",
        "    public var widths as Dictionary<Char, Number>;",
        "    // The BMFont base (line top to baseline, px) and the cap height (px).",
        "    public var base as Number;",
        "    public var capHeight as Number;",
        "    // Letter spacing baked into every xadvance, the last glyph's too (px).",
        "    public var letterSpacing as Number;",
        "",
        "    function initialize(resource as ResourceId, name as String, glyphs as String,",
        "            widths as Dictionary<Char, Number>, base as Number, capHeight as Number,",
        "            letterSpacing as Number) {",
        "        self.resource = resource;",
        "        self.name = name;",
        "        self.glyphs = glyphs;",
        "        self.widths = widths;",
        "        self.base = base;",
        "        self.capHeight = capHeight;",
        "        self.letterSpacing = letterSpacing;",
        "    }",
        "",
        "    // Whether the font has a glyph for c.",
        "    function hasGlyph(c as Char) as Boolean {",
        "        return glyphs.find(c.toString()) != null;",
        "    }",
        "}",
        "",
        "module FontCatalog {",
        "    // Wellface 2 time cells for a single drawText of HH:MM.",
        f"    const TIME_DIGIT_ADVANCE = {time.tabular_advance};",
        f'    const TIME_COLON_ADVANCE = {time.cells[":"]};',
        "",
        "    // Icons are one glyph each in the icon font,",
        f"    // {icon_size} px square, at these Private Use Area code points.",
    ]
    lines += [f"    const ICON_{icon.name} = 0x{icon.code_point:04X};" for icon in ICONS]
    lines += [
        "",
        "    // Built on first use, then kept.",
        "    var _entries as Array<FontEntry>? = null;",
        "",
        "    function entry(id as FontId) as FontEntry {",
        "        return entries()[index(id)];",
        "    }",
        "",
        "    (:v1)",
        "    function index(id as FontId) as Number {",
        "        return id as Number;",
        "    }",
        "",
        "    (:nov1)",
        "    function index(id as FontId) as Number {",
        "        return (id as Number) - FONT_TIME;",
        "    }",
        "",
        "    // Only the active face's fonts, or both faces' fonts in tests.",
        "    function entries() as Array<FontEntry> {",
        "        var all = _entries;",
        "        if (all == null) {",
        "            all = [] as Array<FontEntry>;",
        "            addLegacy(all);",
        "            addWellface2(all);",
        "            _entries = all;",
        "        }",
        "        return all;",
        "    }",
    ]
    for name, annotation, excluded, group in (
        ("addLegacy", "v1", "nov1", entries[:legacy_count]),
        ("addWellface2", "wellface2", "nowellface2", entries[legacy_count:]),
    ):
        lines += [
            "",
            f"    (:{annotation})",
            f"    function {name}(all as Array<FontEntry>) as Void {{",
        ]
        for e in group:
            widths = ", ".join(f"{monkey_char(g.char)} => {g.xadvance}" for g in e.glyphs)
            glyph_set = monkey_string("".join(g.char for g in e.glyphs))
            lines += [
                f"        // {e.description}",
                f'        all.add(new FontEntry(Rez.Fonts.{e.resource_id}, "{e.resource_id}",',
                f"            {glyph_set},",
                f"            {{ {widths} }} as Dictionary<Char, Number>,",
                f"            {e.metrics.base}, {e.metrics.cap_height}, {e.letter_spacing}));",
            ]
        lines += [
            "    }",
            "",
            f"    (:{excluded})",
            f"    function {name}(all as Array<FontEntry>) as Void {{",
            "    }",
        ]
    lines.append("}")
    path.write_text("\n".join(lines) + "\n")


def write_wellface2_extras(out: Path, size: str, layout: dict, specs: list[FontSpec],
                           sources: dict[str, SourceFont]) -> None:
    font_dir = out / "resources-wellface2" / f"round-{size}"
    font_dir.mkdir(parents=True, exist_ok=True)
    text = next(spec for spec in specs if spec.resource_id == "Text")
    small = next(spec for spec in specs if spec.resource_id == "Small")
    source = sources[text.source]
    date = replace(text, resource_id="Wellface2Date", file="tracked_date",
                   glyphs=LETTERS + DIGITS + "/", tracking=layout["DATE_TRACKING"])
    date_glyphs, date_metrics = render_font(date, source)
    icon_glyphs, icon_metrics = render_wellface2_icons(layout)
    (percent,), _ = render_font(replace(small, glyphs="%"), source)
    write_fnt(font_dir, date.file, source.face, date.size, date_glyphs,
              date_metrics, pack(date_glyphs))
    write_fnt(font_dir, "wellface2_icons", "Wellface2-Icons", icon_metrics.line_height,
              icon_glyphs, icon_metrics, pack(icon_glyphs))
    shared_dir = f"../../resources-round-{size}/fonts"
    resources = [(spec.resource_id, f"{shared_dir}/{spec.file}", spec.glyphs)
                 for spec in specs]
    resources.extend([(date.resource_id, date.file, date.glyphs),
                      ("Wellface2Icons", "wellface2_icons",
                       "".join(glyph.char for glyph in icon_glyphs))])
    write_font_resources(font_dir, resources)

    catalog_dir = out / f"source-round-{size}"
    catalog_dir.mkdir(parents=True, exist_ok=True)
    lines = [
        "// Generated by tools/fontgen/generate.py. Do not edit; run scripts/gen-fonts.sh.",
        "",
        "(:wellface2)",
        "module Wellface2Fonts {",
        "    // Draw icons centered on x, with line top y - ICON_ANCHOR_Y.",
        f"    const ICON_ANCHOR_Y = {icon_metrics.base};",
        "    const ICON_RESOURCE = Rez.Fonts.Wellface2Icons;",
        "    const DATE_RESOURCE = Rez.Fonts.Wellface2Date;",
        "    // Right edge of the Small percent glyph's ink from its text position.",
        f"    const SMALL_PERCENT_INK_RIGHT = {percent.xoffset + percent.image.width};",
        "",
    ]
    lines.extend(f"    const {name} = 0x{code_point:04X};"
                 for name, code_point in WELLFACE2_ICONS)
    lines.extend(["}", ""])
    (catalog_dir / "Wellface2Fonts.mc").write_text("\n".join(lines))


def main(argv: list[str]) -> int:
    extras = len(argv) == 4 and argv[1] == "--wellface2-extras"
    if len(argv) != 2 and not extras:
        print("usage: generate.py <W>x<H> | --wellface2-extras <W>x<H> <out>", file=sys.stderr)
        return 2
    size = argv[2] if extras else argv[1]
    try:
        layout = layoutmc.values(layoutmc.load_size(ROOT, size))
    except layoutmc.LayoutError as e:
        raise SystemExit(f"error: {e}") from None
    saira, sources = saira_fonts(layout)
    write_wellface2_extras(Path(argv[3]) if extras else ROOT, size, layout, saira, sources)
    if extras:
        return 0

    sizes = layoutgen.font_sizes(ROOT, size)
    font_dir = ROOT / f"resources-round-{size}" / "fonts"
    catalog_file = ROOT / f"source-round-{size}" / "FontCatalog.mc"
    legacy = v1_specs(layout, sizes)
    if set(sizes) != {spec.resource_id for spec in legacy}:
        raise SystemExit(f"tools/fontgen/roles.py and v1_specs disagree: {sorted(sizes)} vs "
                         f"{sorted(spec.resource_id for spec in legacy)}")
    specs = legacy + saira
    icon_size = layout["ICON_SIZE"]

    with tempfile.TemporaryDirectory() as tmp:
        gf = GoogleFonts(Path(tmp))
        sources.update({key: SOURCES[key](gf) for key in dict.fromkeys(s.source for s in legacy)})

        font_dir.mkdir(parents=True, exist_ok=True)
        results = []
        for spec in specs:
            src = sources[spec.source]
            glyphs, metrics = render_font(spec, src)
            page = pack(glyphs)
            write_fnt(font_dir, spec.file, src.face, spec.size, glyphs, metrics, page)
            results.append((spec, src, glyphs, metrics))
        icons, icon_metrics = render_icons(icon_size)
        write_fnt(font_dir, ICON_FONT_FILE, ICON_FONT_ID, icon_size, icons, icon_metrics,
                  pack(icons))

        LICENSE_DIR.mkdir(exist_ok=True)
        for src in sources.values():
            (LICENSE_DIR / f"OFL-{src.license_name}.txt").write_bytes(src.license_text)
        write_fonts_xml(font_dir, legacy)
        catalog = [CatalogEntry(spec.font_id, spec.resource_id,
                                f"{src.face} {spec.size} px.", glyphs, metrics, spec.tracking)
                   for spec, src, glyphs, metrics in results]
        catalog.insert(len(legacy), CatalogEntry(ICON_FONT_CATALOG_ID, ICON_FONT_ID,
                                                 f"The icon font, {icon_size} px.",
                                                 icons, icon_metrics, 0))
        write_catalog(catalog_file, catalog, len(legacy) + 1, icon_size, saira[0])

        for key, src in sources.items():
            print(f"source {key}: {src.origin}")
        for spec, src, glyphs, metrics in results:
            advances = " ".join(f"{g.char}={g.xadvance}" for g in glyphs)
            zero = next((g for g in glyphs if g.char == "0"), None)
            ink = f", '0' ink {zero.image.height} px" if zero else ""
            print(f"{spec.file}: base {metrics.base}, lineHeight {metrics.line_height}, "
                  f"cap {metrics.cap_height}"
                  f"{ink}; {advances}")
        for icon, glyph in zip(ICONS, icons):
            print(f"{ICON_FONT_FILE}: {icon.name} U+{icon.code_point:04X}, ink "
                  f"{glyph.image.width}x{glyph.image.height} at ({glyph.xoffset}, {glyph.yoffset})")
        if not re.fullmatch(r"[0-9a-f]{40}", gf.sha):
            raise SystemExit(f"google/fonts answered {gf.sha!r}, not a commit SHA")
        sha = (gf.sha + "\n").encode()
        if not FONTS_COMMIT.is_file() or FONTS_COMMIT.read_bytes() != sha:
            FONTS_COMMIT.write_bytes(sha)
            print(f"wrote tools/fontgen/FONTS_COMMIT: {gf.sha}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

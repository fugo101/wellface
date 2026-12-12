"""Generate Wellface bitmap fonts, resource declarations and glyph metrics.

The pinned Saira sources come from scripts/get-design-fonts.sh. Font sizes
come from the size's Layout.mc, and glyph sets come from the design spec.
Both the renderer and FaceModel use the generated font catalog.
"""

from __future__ import annotations

import importlib.util
import json
import math
import sys
from dataclasses import dataclass, replace
from fractions import Fraction
from pathlib import Path

from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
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


layoutmc = _load("layoutmc", ROOT / "tools" / "layoutgen" / "layoutmc.py")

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
    ceil_advances: str = ""


def saira_fonts(layout: dict) -> tuple[list[FontSpec], dict[str, SourceFont]]:
    """The Wellface 2 bitmap specs and their verified local sources."""
    fonts = json.loads((DESIGN / "out" / "spec.json").read_text())["fonts"]
    font_dir = DESIGN / "fonts"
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
            sources[filename] = SourceFont(font_dir / filename, face)
        specs.append(FontSpec(resource, file, font_id, filename,
                              layout[size_constant], entry["glyphs"]))

    time, _, text, _ = specs
    with TTFont(sources[time.source].path) as tt:
        cmap = tt.getBestCmap()
        scale = Fraction(time.size, tt["head"].unitsPerEm)
        advances = {c: tt["hmtx"][cmap[ord(c)]][0] * scale for c in time.glyphs}
        time.tabular_advance = math.floor(max(advances[c] for c in DIGITS) + Fraction(1, 2))
        time.cells = {":": math.floor(advances[":"] + Fraction(1, 2))}
    # At 360 px, rounding the slash down makes the tracked 28/12 over 1 px too narrow.
    # Date tracking is applied between glyphs by the date layout. Metrics use Text untracked.
    text.ceil_advances = "/"
    return specs, sources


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

    missing = [c for c in spec.glyphs if ord(c) not in cmap]
    if missing:
        raise SystemExit(f"{spec.file}: {src.face} has no glyph for {missing!r}")

    hhea = tt["hhea"]
    base = round(hhea.ascent * scale)
    metrics = Metrics(line_height=round((hhea.ascent - hhea.descent) * scale), base=base,
                      cap_height=round(tt["OS/2"].sCapHeight * scale))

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
        cell = (spec.cells or {}).get(c)
        if cell is None and spec.tabular_advance is not None and c in DIGITS:
            cell = spec.tabular_advance
        if cell is not None:
            ink = bbox[2] - bbox[0]
            if ink > cell:
                raise SystemExit(f"{spec.file}: {c!r} ink is {ink} px, wider than its "
                                 f"{cell} px cell")
            shift = round((cell - advances[c]) / 2)
            advance = cell
            left = bbox[0] - origin_x + shift
            if left < 0 or left + ink > advance:
                raise SystemExit(f"{spec.file}: {c!r} ink spans {left}..{left + ink} px, "
                                 f"outside its {advance} px cell")
        glyphs.append(Glyph(
            char=c,
            image=image.crop(bbox),
            xoffset=bbox[0] - origin_x + shift,
            yoffset=bbox[1] - (origin_y - base),
            xadvance=advance + spec.tracking,
        ))
    return glyphs, metrics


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


def write_catalog(path: Path, entries: list[CatalogEntry], time: FontSpec) -> None:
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
        "    // Built on first use, then kept.",
        "    var _entries as Array<FontEntry>? = null;",
        "",
        "    function entry(id as FontId) as FontEntry {",
        "        return entries()[index(id)];",
        "    }",
        "",
        "    function index(id as FontId) as Number {",
        "        return id as Number;",
        "    }",
        "",
        "    function entries() as Array<FontEntry> {",
        "        var all = _entries;",
        "        if (all == null) {",
        "            all = [] as Array<FontEntry>;",
        "            addWellface2(all);",
        "            _entries = all;",
        "        }",
        "        return all;",
        "    }",
    ]
    lines += [
        "",
        "    function addWellface2(all as Array<FontEntry>) as Void {",
    ]
    for e in entries:
        widths = ", ".join(f"{monkey_char(g.char)} => {g.xadvance}" for g in e.glyphs)
        glyph_set = monkey_string("".join(g.char for g in e.glyphs))
        lines += [
            f"        // {e.description}",
            f'        all.add(new FontEntry(Rez.Fonts.{e.resource_id}, "{e.resource_id}",',
            f"            {glyph_set},",
            f"            {{ {widths} }} as Dictionary<Char, Number>,",
            f"            {e.metrics.base}, {e.metrics.cap_height}, {e.letter_spacing}));",
        ]
    lines.extend(["    }", "}"])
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
    if len(argv) not in (2, 3):
        print("usage: generate.py <W>x<H> [<output root>]", file=sys.stderr)
        return 2
    size = argv[1]
    out = Path(argv[2]) if len(argv) == 3 else ROOT
    try:
        layout = layoutmc.values(layoutmc.load_size(out, size))
    except layoutmc.LayoutError as e:
        raise SystemExit(f"error: {e}") from None
    specs, sources = saira_fonts(layout)
    write_wellface2_extras(out, size, layout, specs, sources)

    font_dir = out / f"resources-round-{size}" / "fonts"
    font_dir.mkdir(parents=True, exist_ok=True)
    catalog = []
    for spec in specs:
        src = sources[spec.source]
        glyphs, metrics = render_font(spec, src)
        write_fnt(font_dir, spec.file, src.face, spec.size, glyphs, metrics, pack(glyphs))
        catalog.append(CatalogEntry(spec.font_id, spec.resource_id,
                                    f"{src.face} {spec.size} px.", glyphs, metrics, spec.tracking))
    write_catalog(out / f"source-round-{size}" / "FontCatalog.mc", catalog, specs[0])

    license_dir = out / "licenses"
    license_dir.mkdir(exist_ok=True)
    (license_dir / "OFL-Saira.txt").write_bytes((DESIGN / "fonts" / "OFL-Saira.txt").read_bytes())
    print(f"{size}: generated bitmap fonts and font catalog")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

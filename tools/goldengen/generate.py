"""Golden exporter for Wellface 2: tests-round-416x416/GoldenValues.mc.

Runs the design, design/wellface-2/generate.py, for every 416x416 frame of
its frame_catalog() and writes what each section of each frame draws, in
the description grammar of tools/goldengen/README.md, as one Monkey C
function per section and frame. The design stays the oracle: no layout
code is copied here. Only its measure() is swapped, for the duration of a
run, for one that measures with the generated bitmap fonts' advances
(resources-round-416x416/fonts/*.fnt, the widths FontCatalog.mc holds), so
the values are what the watch can draw exactly.

Reads the design and the generated fonts only, never source/ or the Monkey C
build. Needs fontTools (the design imports it) and the design fonts
(scripts/get-design-fonts.sh). Run it through scripts/gen-golden.sh.
"""

from __future__ import annotations

import argparse
import importlib.util
import sys
from contextlib import contextmanager
from dataclasses import dataclass
from pathlib import Path
from xml.etree import ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
DESIGN = ROOT / "design" / "wellface-2" / "generate.py"
# Only the master size is pinned (CLAUDE.md, Testing).
SIZE = 416
FONT_DIR = ROOT / f"resources-round-{SIZE}x{SIZE}" / "fonts"
OUTPUT = ROOT / f"tests-round-{SIZE}x{SIZE}" / "GoldenValues.mc"

sys.dont_write_bytecode = True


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


bitmap = _load("goldengen_bitmap", HERE / "bitmap.py")
grammar = _load("goldengen_grammar", HERE / "grammar.py")
design = _load("wellface2_design", DESIGN)


# --- Bitmap fonts ----------------------------------------------------------------

def bitmap_fonts(font_dir: Path = FONT_DIR) -> dict:
    """(face, px) as the design names a text style -> (FontCatalog name,
    BitmapFont), for each of the design's bitmap roles (BITMAPS): "Body
    Battery" is the resource BodyBattery, and fonts.xml names its file."""
    files = {font.get("id"): font.get("filename")
             for font in ET.parse(font_dir / "fonts.xml").getroot().iter("font")}
    g = design.layout(SIZE)
    fonts = {}
    for role, (face, size_key, glyphs) in design.BITMAPS.items():
        name = role.replace(" ", "")
        font = bitmap.read_fnt(font_dir / files[name])
        missing = sorted(set(glyphs) - set(font.glyphs))
        if missing:
            raise SystemExit(f"{name}: the bitmap lacks the design's glyphs {missing}: "
                             "run scripts/gen-fonts.sh")
        fonts[(face, getattr(g, size_key))] = (name, font)
    return fonts


@contextmanager
def bitmap_measure(fonts: dict):
    """Within the block, the design's measure() returns the bitmap advance
    and ink box of the font the design names, and nothing else changes."""
    vector = design.measure

    def measure(face, text, px, tracking=0):
        try:
            _, font = fonts[(face, px)]
        except KeyError:
            raise KeyError(f"no bitmap font for {face[0]} {face[1]} at {px} px") from None
        advance, ink = bitmap.measure(font, text, tracking)
        return advance, design.Box(*ink)

    design.measure = measure
    try:
        yield
    finally:
        design.measure = vector


# --- Parts and sections ----------------------------------------------------------

def text_part(text, fonts: dict) -> str:
    """The record of one design text: its anchor rounded half up to whole
    pixels and its baseline moved to the line top by the font's base."""
    name, font = fonts[(text.face, text.size)]
    if text.xs is not None:
        _check_cells(text, font)
    x = design.half_up(text.x)
    top = design.half_up(text.y) - font.base
    return grammar.text(x, top, text.anchor, name, text.tracking, text.paint, text.value)


def _check_cells(text, font):
    """A text the design places glyph by glyph (the time) is drawn by the
    watch as one string: its bitmap cells must put every glyph where the
    design does."""
    advance, _ = bitmap.measure(font, text.value, text.tracking)
    left = text.x - {"start": 0, "middle": advance / 2, "end": advance}[text.anchor]
    centers = []
    for character in text.value:
        cell = font.glyphs[character].xadvance
        centers.append(left + cell / 2)
        left += cell + text.tracking
    if centers != [float(x) for x in text.xs]:
        raise SystemExit(f"{text.role} {text.value!r}: the bitmap cells center the glyphs at "
                         f"{centers}, the design at {list(text.xs)}: run scripts/gen-fonts.sh")


def _texts(snapshot, fonts: dict, roles) -> dict:
    with bitmap_measure(fonts):
        art = design.face_drawing(snapshot)
    texts = {}
    for text in art.texts:
        if text.role in roles:
            if text.role in texts:
                raise SystemExit(f"{text.role} is drawn twice")
            texts[text.role] = text
    return texts


CLOCK_PARTS = ("time", "seconds", "weekday", "date")
AOD_PARTS = ("time", "weekday", "date")


def clock_section(snapshot, fonts: dict) -> dict:
    """The awake time, seconds (none without a second) and date."""
    texts = _texts(snapshot, fonts, CLOCK_PARTS)
    return {part: text_part(texts[part], fonts) if part in texts else None
            for part in CLOCK_PARTS}


def aod_section(snapshot, fonts: dict) -> dict:
    """The Always On time and date, already shifted, and the shift itself."""
    texts = _texts(snapshot, fonts, AOD_PARTS)
    hours, minutes = map(int, snapshot.time.split(":"))
    return {
        **{part: text_part(texts[part], fonts) for part in AOD_PARTS},
        "offset": grammar.point(*design.aod_offset(hours * 60 + minutes)),
    }


# Each section: its name (the functions' prefix), which frames it covers,
# and the function that describes its parts. A model slice adds its section
# here (README.md, "Adding a section").
SECTIONS = (
    ("clock", lambda snapshot: snapshot.mode == "awake", clock_section),
    ("aod", lambda snapshot: snapshot.mode == "aod", aod_section),
)


def catalog() -> dict:
    """The design's catalog frames at the pinned size, in catalog order."""
    return {path: snapshot for path, snapshot in design.frame_catalog().items()
            if snapshot.size == SIZE}


# --- Output ----------------------------------------------------------------------

HEADER = f"""\
// Generated by tools/goldengen/generate.py from design/wellface-2/generate.py.
// Do not edit by hand: run scripts/gen-golden.sh. The description grammar is
// in tools/goldengen/README.md.
import Toybox.Lang;

// The Wellface 2 golden values of the {SIZE}x{SIZE} catalog frames: one
// function per section and frame, <section>_<theme>_<frame>(), returning the
// section's part descriptions by part name.
(:test)
module GoldenValues {{
"""


def render(fonts: dict | None = None) -> str:
    """The whole GoldenValues.mc."""
    fonts = bitmap_fonts() if fonts is None else fonts
    functions = []
    frames = catalog()
    for section, covers, describe in SECTIONS:
        for path, snapshot in frames.items():
            if covers(snapshot):
                name = grammar.function_name(section, path)
                functions.append(grammar.monkey_function(name, path, describe(snapshot, fonts)))
    return HEADER + "\n".join(functions) + "}\n"


@dataclass(frozen=True)
class Difference:
    path: str
    role: str
    value: str
    vector: tuple[int, int]
    bitmap: tuple[int, int]


def substitution_differences(fonts: dict | None = None) -> list[Difference]:
    """Every text of every catalog frame whose whole-pixel anchor moves when
    the bitmap advances replace the design's vector ones."""
    fonts = bitmap_fonts() if fonts is None else fonts
    differences = []
    for path, snapshot in catalog().items():
        vector = design.face_drawing(snapshot).texts
        with bitmap_measure(fonts):
            drawn = design.face_drawing(snapshot).texts
        for a, b in zip(vector, drawn, strict=True):
            at = (design.half_up(a.x), design.half_up(a.y))
            bt = (design.half_up(b.x), design.half_up(b.y))
            if at != bt:
                differences.append(Difference(path, a.role, a.value, at, bt))
    return differences


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", type=Path, default=OUTPUT,
                        help="where to write GoldenValues.mc (default: the tree's)")
    args = parser.parse_args(argv)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(render(), encoding="utf-8", newline="\n")
    try:
        shown = args.out.resolve().relative_to(ROOT)
    except ValueError:
        shown = args.out
    print(f"wrote {shown}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

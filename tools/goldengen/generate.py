"""Golden exporter for Wellface 2: tests-round-416x416/GoldenValues.mc.

Runs the design, design/wellface-2/generate.py, for every 416x416 frame of
its frame_catalog() and writes what each section of each frame draws, in
the description grammar of tools/goldengen/README.md, as one Monkey C
function per section and frame. The design stays the oracle: no layout
code is copied here. Only its measure() is swapped, for the duration of a
run, for one that measures with the generated bitmap fonts' advances
(resources-round-416x416/fonts/*.fnt, the widths FontCatalog.mc holds), so
the values are what the watch can draw exactly.

It also writes catalog/CatalogSnapshots.mc: every sample of the catalog, at
both sizes, as the Monkey C Snapshot that FaceModel takes, for the tests and
the capture face (the release build leaves that folder out).

Reads the design and the generated fonts only, never source/ or the Monkey C
build. Needs fontTools (the design imports it) and the design fonts
(scripts/get-design-fonts.sh). Run it through scripts/gen-golden.sh.
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import sys
from contextlib import contextmanager
from dataclasses import dataclass, replace
from pathlib import Path
from xml.etree import ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
DESIGN = ROOT / "design" / "wellface-2" / "generate.py"
SPEC = DESIGN.parent / "out" / "spec.json"
# Only the master size is pinned (CLAUDE.md, Testing).
SIZE = 416
FONT_DIR = ROOT / f"resources-round-{SIZE}x{SIZE}" / "fonts"
OUTPUT = ROOT / f"tests-round-{SIZE}x{SIZE}" / "GoldenValues.mc"
SNAPSHOTS_OUTPUT = ROOT / "catalog" / "CatalogSnapshots.mc"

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


def _drawing(snapshot, fonts: dict):
    with bitmap_measure(fonts):
        return design.face_drawing(snapshot)


def _texts(art, roles) -> dict:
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
    texts = _texts(_drawing(snapshot, fonts), CLOCK_PARTS)
    return {part: text_part(texts[part], fonts) if part in texts else None
            for part in CLOCK_PARTS}


def aod_section(snapshot, fonts: dict) -> dict:
    """The Always On time and date, already shifted, and the shift itself."""
    texts = _texts(_drawing(snapshot, fonts), AOD_PARTS)
    hours, minutes = map(int, snapshot.time.split(":"))
    return {
        **{part: text_part(texts[part], fonts) for part in AOD_PARTS},
        "offset": grammar.point(*design.aod_offset(hours * 60 + minutes)),
    }


def line_part(shape) -> str:
    (x1, y1), (x2, y2) = shape.points
    return grammar.line(
        *(design.half_up(p) for p in (x1, y1, x2, y2, 2 * shape.radius)), shape.paint,
    )


def static_section(snapshot, fonts: dict) -> dict:
    """The disc, well, lip and the goal ticks, in order within each arc."""
    art = _drawing(snapshot, fonts)
    g = design.layout(snapshot.size)
    parts = {}
    tick_indices = {"steps-ticks": 0, "im-ticks": 0}
    for shape in art.shapes:
        if shape.role in ("ring-background", "well", "lip"):
            (x, y), = shape.points
            pen = g.lip_pen if shape.role == "lip" else 0
            parts[shape.role] = grammar.circle(
                design.half_up(x), design.half_up(y), design.half_up(shape.radius - pen / 2),
                pen, shape.paint,
            )
        elif shape.role in tick_indices:
            part = f"{shape.role}-{tick_indices[shape.role]}"
            parts[part] = line_part(shape)
            tick_indices[shape.role] += 1

    # The design emits the lit steps arc followed by the lit intensity arc.
    lit_ticks = [shape for shape in art.shapes if shape.role == "lit-tick"]
    steps_lit = design.goal_ticks(snapshot.steps, snapshot.steps_goal, g.tick_count)
    im_lit = design.goal_ticks(snapshot.im, snapshot.im_goal, g.tick_count)
    if len(lit_ticks) != steps_lit + im_lit:
        raise SystemExit("the lit-tick lines do not match the design's goal tick counts")
    for arc, ticks in (("steps", lit_ticks[:steps_lit]), ("im", lit_ticks[steps_lit:])):
        for index in range(g.tick_count):
            parts[f"{arc}-lit-ticks-{index}"] = line_part(ticks[index]) if index < len(ticks) else None
    return parts


def icon_part(art, role: str, kind: str) -> str | None:
    """Reduce an icon's primitives to one glyph with their common paint."""
    paints = {shape.paint for shape in art.shapes if shape.role == role}
    if not paints:
        return None
    if len(paints) != 1 or None in paints or role not in art.icon_anchors:
        raise SystemExit(f"{role}: expected one paint and a design anchor for the glyph")
    x, y = art.icon_anchors[role]
    return grammar.icon(kind, design.half_up(x), design.half_up(y), paints.pop())


def goal_section(snapshot, fonts: dict) -> dict:
    """The numbers and glyphs, and the lit-tick count in each arc."""
    art = _drawing(snapshot, fonts)
    texts = _texts(art, ("steps", "im"))
    count = design.layout(snapshot.size).tick_count
    return {
        "steps": text_part(texts["steps"], fonts),
        "steps-icon": icon_part(art, "steps-icon", "footprint"),
        "steps-lit": grammar.count(design.goal_ticks(snapshot.steps, snapshot.steps_goal, count)),
        "im": text_part(texts["im"], fonts),
        "im-icon": icon_part(art, "im-icon", "chevron"),
        "im-lit": grammar.count(design.goal_ticks(snapshot.im, snapshot.im_goal, count)),
    }


def pool_section(snapshot, fonts: dict) -> dict:
    """The well circle's pool fill and its vertical clip."""
    art = _drawing(snapshot, fonts)
    if "pool" not in art.clips:
        return {"pool": None, "pool-clip": None}
    top, bottom = art.clips["pool"]
    shape, = (shape for shape in art.shapes if shape.role == "pool")
    (x, y), = shape.points
    return {
        "pool": grammar.circle(x, y, design.half_up(shape.radius), 0, shape.paint),
        "pool-clip": grammar.box(0, top, art.size, bottom - top),
    }


def rectangle_part(rect) -> str:
    geometry = [int(rect.get(key, "0")) for key in ("x", "y", "width", "height", "rx", "stroke-width")]
    paint = rect.get("stroke") if rect.get("fill") == "none" else rect.get("fill")
    return grammar.rectangle(*geometry, paint)


def waterline_section(snapshot, fonts: dict) -> dict:
    """The integer waterline pieces in left-to-right draw order."""
    art = _drawing(snapshot, fonts)
    return {f"waterline-{i}": rectangle_part(rect)
            for i, rect in enumerate(art.rectangles.get("waterline", ()))}


def bb_readout_section(snapshot, fonts: dict) -> dict:
    """The centered number and bolt, reserved box and optional capsule paints."""
    art = _drawing(snapshot, fonts)
    text = _texts(art, ("bb",))["bb"]
    _, box = design.bb_readout_layout(text.value, design.layout(snapshot.size))
    parts = {
        "bb": text_part(text, fonts),
        "bb-bolt": icon_part(art, "bb-bolt", "bolt"),
        "bb-capsule-box": grammar.box(box.left, box.top, box.right - box.left, box.bottom - box.top),
        "bb-capsule-fill": None,
        "bb-capsule-outline": None,
    }
    for rect in art.rectangles.get("bb-capsule", ()):
        part = "bb-capsule-outline" if rect.get("fill") == "none" else "bb-capsule-fill"
        parts[part] = rectangle_part(rect)
    return parts


def long_press_section() -> dict:
    """The design's target circles, named by field, with Garmin complication types."""
    # Type IDs from docs/research/wellface-2-timing.md, API findings.
    fields = {
        "Steps": ("left-arc", 2),
        "Intensity minutes": ("right-arc", 5),
        "Heart rate": ("left-bubble", 18),
        "Stress": ("right-bubble", 22),
        "Body Battery": ("pool", 23),
    }
    parts = {}
    for metric, (x, y, radius) in design.targets(SIZE).items():
        field, complication = fields[metric]
        parts[field] = grammar.hit_target(
            design.half_up(x), design.half_up(y), design.half_up(radius), complication,
        )
    return parts


# Each section: its name (the functions' prefix), which frames it covers,
# and the function that describes its parts. A model slice adds its section
# here (README.md, "Adding a section").
SECTIONS = (
    ("clock", lambda snapshot: snapshot.mode == "awake", clock_section),
    ("aod", lambda snapshot: snapshot.mode == "aod", aod_section),
    ("static", lambda snapshot: snapshot.mode == "awake", static_section),
    ("goal", lambda snapshot: snapshot.mode == "awake", goal_section),
    ("pool", lambda snapshot: snapshot.mode == "awake", pool_section),
    ("waterline", lambda snapshot: snapshot.mode == "awake", waterline_section),
    ("bb_readout", lambda snapshot: snapshot.mode == "awake", bb_readout_section),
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


def pool_sweep() -> str:
    """The 416-only Body Battery level and snap tables from the design spec."""
    spec = json.loads(SPEC.read_text(encoding="utf-8"))
    levels = spec["pool"]["levels"][str(SIZE)]
    ranges = sorted((entry["bb"][0], entry["bb"][1], entry["y"])
                    for edge in spec["snap"][str(SIZE)].values() for entry in edge["ranges"])
    level_rows = "\n".join("            " + ", ".join(map(str, levels[i:i + 10])) + ","
                           for i in range(0, len(levels), 10)).rstrip(",")
    range_rows = ",\n".join(f"            [{first}, {last}, {level}]" for first, last, level in ranges)
    return (
        "    // spec.json pool.levels[416], indexed by Body Battery.\n"
        "    function pool_levels() as Array<Number> {\n"
        f"        return [\n{level_rows}\n        ] as Array<Number>;\n"
        "    }\n\n"
        "    // spec.json snap[416], in Body Battery order: [first, last, snapped y].\n"
        "    function pool_snap_ranges() as Array<Array<Number> > {\n"
        f"        return [\n{range_rows}\n        ] as Array<Array<Number> >;\n"
        "    }\n"
    )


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
    functions.append(grammar.monkey_function("long_press", "targets.svg", long_press_section()))
    functions.append(pool_sweep())
    return HEADER + "\n".join(functions) + "}\n"


# --- Catalog snapshots -----------------------------------------------------------

# The design's weekday forms, by the watch's weekday number - 1 (1 = Sunday).
WEEKDAYS = ("SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT")
# The lower bounds of heart-rate zones 1 to 5 that every catalog snapshot with
# a zone gets. The design gives each heart rate its zone, not the watch's
# thresholds, so this is a sample set, checked to put every catalog heart rate
# in the design's zone: the zone is the number of lower bounds at or below the
# heart rate (0 below zone 1).
HR_ZONES = (60, 100, 120, 140, 160)


def catalog_samples() -> dict:
    """Every sample of the design's catalog at both sizes, by frame name in
    catalog order, with the paths of the frames that draw it. A frame's
    theme and size are not part of its snapshot, so every frame of one name
    must hold the same sample."""
    samples = {}
    for path, snapshot in design.frame_catalog().items():
        name = Path(path).stem
        sample = replace(snapshot, theme=design.DEFAULT_THEME, size=SIZE)
        known, paths = samples.setdefault(name, (sample, []))
        if known != sample:
            raise SystemExit(f"{path}: the frames named {name} hold different snapshots")
        paths.append(path)
    return samples


def heart_rate_zones(snapshot) -> tuple | None:
    """HR_ZONES for a snapshot with a heart-rate zone, None without one."""
    if snapshot.hr_zone is None:
        return None
    zone = None if snapshot.hr is None else sum(bound <= snapshot.hr for bound in HR_ZONES)
    if zone != snapshot.hr_zone:
        raise SystemExit(f"heart rate {snapshot.hr} is in zone {zone} of {HR_ZONES}, "
                         f"the design says {snapshot.hr_zone}: change HR_ZONES")
    return HR_ZONES


def _monkey(value) -> str:
    if value is None:
        return "null"
    if type(value) is not int:
        raise TypeError(f"a snapshot value is a whole number or missing, got {value!r}")
    return str(value)


def snapshot_function(name: str, snapshot, paths) -> str:
    """One catalog snapshot as a Monkey C function that builds it, with a
    comment naming the sizes and themes of the frames that draw it."""
    function = name.replace("-", "_")
    if not grammar.IDENTIFIER.fullmatch(function):
        raise ValueError(f"not a Monkey C function name: {function!r}")
    hours, minutes = map(int, snapshot.time.split(":"))
    weekday, day_month = snapshot.date
    if weekday not in WEEKDAYS:
        raise SystemExit(f"{name}: {weekday!r} is not one of the weekdays {WEEKDAYS}")
    day, month = map(int, day_month.split("/"))
    zones = heart_rate_zones(snapshot)
    zones = "null" if zones is None else f"[{', '.join(map(str, zones))}] as Array<Number>"
    fields = (
        ("second", _monkey(snapshot.seconds)),
        ("day", _monkey(day)),
        ("month", _monkey(month)),
        ("weekday", _monkey(WEEKDAYS.index(weekday) + 1)),
        ("weekdayName", f'"{weekday}"'),
        ("battery", _monkey(snapshot.battery)),
        ("bb", _monkey(snapshot.bb)),
        ("stress", _monkey(snapshot.stress)),
        ("hr", _monkey(snapshot.hr)),
        ("hrZones", zones),
        ("steps", _monkey(snapshot.steps)),
        ("stepsGoal", _monkey(snapshot.steps_goal)),
        ("im", _monkey(snapshot.im)),
        ("imGoal", _monkey(snapshot.im_goal)),
    )
    themes = {}
    for path in paths:
        size, theme, _ = path.split("/")
        themes.setdefault(size, []).append(theme)
    frames = "; ".join(f"{size}: {', '.join(names)}" for size, names in themes.items())
    mode = " (Always On)" if snapshot.mode == "aod" else ""
    body = "".join(f"        s.{field} = {value};\n" for field, value in fields)
    return (
        f"    // {frames}{mode}\n"
        f"    function {function}() as Snapshot {{\n"
        f"        var s = new Snapshot({hours}, {minutes});\n"
        f"{body}"
        f"        return s;\n"
        f"    }}\n"
    )


SNAPSHOTS_HEADER = """\
// Generated by tools/goldengen/generate.py from design/wellface-2/generate.py.
// Do not edit by hand: run scripts/gen-golden.sh.
import Toybox.Lang;

// Every sample of the design's frame_catalog(), at both sizes, as the
// Snapshot FaceModel takes: one function per sample, named after its frames
// (- as _), with the sizes and themes of the frames that draw it. A frame's
// theme and size are not part of its snapshot. Only the test build (test.jungle) and the capture
// build (tools/capture/monkey.jungle) compile this folder; the release build
// leaves it out.
(:wellface2)
module CatalogSnapshots {
"""


def render_snapshots() -> str:
    """The whole CatalogSnapshots.mc."""
    functions = [snapshot_function(name, snapshot, paths)
                 for name, (snapshot, paths) in catalog_samples().items()]
    return SNAPSHOTS_HEADER + "\n".join(functions) + "}\n"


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
    parser.add_argument("--snapshots-out", type=Path, default=SNAPSHOTS_OUTPUT,
                        help="where to write CatalogSnapshots.mc (default: the tree's)")
    args = parser.parse_args(argv)
    for out, source in ((args.out, render()), (args.snapshots_out, render_snapshots())):
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(source, encoding="utf-8", newline="\n")
        try:
            shown = out.resolve().relative_to(ROOT)
        except ValueError:
            shown = out
        print(f"wrote {shown}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

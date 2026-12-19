"""Generate the Waterline SVGs and design reference from the 416 px master."""

import argparse
import base64
import json
import math
import shutil
from collections import Counter
from copy import deepcopy
from dataclasses import dataclass, replace
from fractions import Fraction
from functools import cache
from html import escape
from io import BytesIO
from pathlib import Path
from string import ascii_uppercase
from types import SimpleNamespace
from xml.etree import ElementTree as ET

from fontTools import subset
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.pointInsidePen import PointInsidePen
from fontTools.ttLib import TTFont

HERE = Path(__file__).resolve().parent
OUT = HERE / "out"
# Gitignored; filled by scripts/get-design-fonts.sh (Saira, OFL, pinned in FONTS_COMMIT).
FONTS = HERE / "fonts"
if not (FONTS / "SairaExtraCondensed-SemiBold.ttf").is_file():
    raise SystemExit(f"Missing fonts in {FONTS.relative_to(HERE.parents[1])}: run scripts/get-design-fonts.sh")

# Q54 scales geometry and keeps pixel pens, tracking, and offsets.
MASTER_SIZE = 416
SIZES = (MASTER_SIZE, 360)
DEFAULT_THEME = "mint"
THEMES = {
    "mint": "#8EE3B8",
    "volt": "#D4F26A",
    "aqua": "#66E0F0",
    "glacier": "#8CCFFF",
    "lavender": "#B9A8FF",
    "platinum": "#D5DBE0",
}
MULTIPLIERS = {
    "accent": 1,  # Keep the full accent for the time and lit ticks.
    "background": 0.20,  # Separate the ring from the well.
    "well": 0.07,  # Keep the well darker than the surrounding ring.
    "pool": 0.36,  # Start with a deeper pool tint for each theme.
    "lip": 0.45,  # Keep the edge visible around the water.
    "track": 0.55,  # Keep unlit progress readable across themes.
    "seconds": 0.75,  # Give seconds less visual weight.
}
WELL_MULTIPLIER_OVERRIDES = {"lavender": 0.008}  # Keep accent-on-well at or above 10:1.
POOL_MULTIPLIER_OVERRIDES = {"volt": 0.30}
FIXED_COLORS = {
    "black": "#000000",  # Keep AOD and the area outside the face black.
    "ink": "#000000",  # Keep ink on solid warning fills readable.
    "white": "#FFFFFF",  # Keep secondary values readable over any theme.
    "gray": "#8C8C8C",  # Let neutral icons and battery recede.
    "orange": "#FF8A3D",  # Keep level-one warnings consistent.
    "red": "#FF4D4D",  # Keep level-two warnings consistent.
    "targets": "#FFE4A3",  # Distinguish the documentation overlay.
}
ZONE_COLORS = ("#B4B4B4", "#4DA6FF", "#4CD964", "#FF8A3D", "#FF4D4D")

# Each entry supplies its 416 value, scaling rule, and reason for the spec.
CONSTANTS = {
    "size": (MASTER_SIZE, True, "The Forerunner 265 is the round master."),
    "center": (208, True, "Align the well and the time on the face axis."),
    "disc_radius": (208, True, "Use the whole round screen."),
    "well_radius": (184, True, "Leave a ring for the goal ticks."),
    "lip_radius": (186, True, "Place the lip just outside the water."),
    "lip_pen": (3, False, "Define the edge of the well."),
    "time_size": (168, True, "Keep the time dominant."),
    "time_baseline": (264, True, "Set the time above the readouts."),
    "pool_full_y": (276, True, "Keep a full pool below the time."),
    "pool_empty_y": (388, True, "Keep the lowest pool near the bottom of the well."),
    "waterline_pen": (3, False, "Give the awake waterline a crisp edge."),
    "waterline_gap": (6, False, "Clear the readout and bubbles on either side."),
    "waterline_min_piece": (24, True, "Omit short pieces between gaps."),
    "waterline_bubble_guard": (3, False, "Open a gap just beyond a bubble tangent."),
    "level_step": (2, False, "Avoid tiny changes between adjacent BB levels."),
    "bb_red_end": (14, False, "Start the critical Body Battery warning."),
    "bb_orange_end": (24, False, "Start the low Body Battery warning."),
    "percent_max": (100, False, "Use the same range for percentage metrics."),
    "stress_thresholds": ((50, 75), False, "Separate the two stress warnings."),
    "tick_count": (15, False, "Mirror steps and weekly intensity minutes."),
    "steps_angles": ((292, 348), False, "Fill the left arc toward twelve."),
    "im_angles": ((68, 12), False, "Fill the right arc toward twelve."),
    "unlit_tick_radii": ((192, 200), True, "Leave space around the unlit ticks."),
    "lit_tick_radii": ((190, 202), True, "Use longer ticks as a progress cue."),
    "tick_pen": (4, False, "Keep goal ticks readable even when unlit."),
    "turn": (360, False, "Measure arcs clockwise from twelve."),
    "goal_baseline": (126, True, "Put numbers at their goal arcs' feet."),
    "steps_x": (70, True, "Anchor the left-aligned steps number."),
    "im_x": (346, True, "Anchor the right-aligned intensity number."),
    "goal_icon_gap": (13, True, "Clear the goal numbers' advances."),
    "goal_icon_y": (117, True, "Align the icons with the goal number ink."),
    "foot_separation": ((8, 5), True, "Stagger the two footprints."),
    "foot_sole_diameter": ((7, 11), True, "Make room for a separate heel."),
    "foot_heel_radius": (2, True, "Keep the heel secondary to the sole."),
    "foot_heel_drop": (8, True, "Separate the heel from the sole."),
    "chevron_offset": (4, True, "Separate the two intensity marks."),
    "chevron_half_size": ((6, 3), True, "Keep the intensity icon compact."),
    "icon_pen": (2, False, "Keep small line icons readable."),
    "date_baseline": (86, True, "Separate the date from battery and goals."),
    "date_tracking": (2, False, "Set the date apart from the metrics."),
    "date_gap": (8, True, "Separate the weekday and numeric date."),
    "date_width_limit": (200, True, "Keep the date within the well chord."),
    "text_size": (24, True, "Share one bitmap among date and secondary values."),
    "small_size": (19, True, "Share one bitmap between battery and seconds."),
    "seconds_x": (360, True, "Hang seconds beside the minutes."),
    "seconds_baseline": (166, True, "Align seconds with the minutes' cap line."),
    "battery_y": (44, True, "Keep the battery above the date."),
    "battery_text_gap": (4, True, "Clear the battery nub."),
    "battery_baseline": (50, True, "Align battery text with its icon."),
    "battery_size": ((18, 9), True, "Keep the battery icon small."),
    "battery_nub": ((2, 4), True, "Make the battery silhouette recognizable."),
    "battery_corner": (2, True, "Soften the battery outline."),
    "battery_pen": (2, False, "Keep the battery outline secondary."),
    "battery_fill_inset": (2, True, "Clear the battery outline with the fill."),
    "battery_min_fill": (1, False, "Keep a sliver for a known low reading."),
    "battery_red_end": (10, False, "Start the critical battery warning."),
    "battery_orange_end": (20, False, "Start the low battery warning."),
    "battery_dash_count": (2, False, "Show missing battery without another glyph."),
    "battery_dash_size": ((5, 2), True, "Match the missing-data mark to the small number."),
    "battery_dash_gap": (1, False, "Separate the missing battery marks."),
    "battery_dash_rise": (6, True, "Align the missing battery marks to the text."),
    "hr_center": ((118, 304), True, "Leave the center position for Body Battery."),
    "stress_center": ((298, 304), True, "Mirror the heart-rate bubble."),
    "bubble_radius": (32, True, "Keep ink and rings clear of the water."),
    "bubble_ring_radius": (28, True, "Leave a dark moat around the gauge."),
    "bubble_ring_pen": (3, False, "Use the same pen for track and progress."),
    "stress_fill_radius": (26, True, "Keep a visible moat around the filled warning."),
    "bubble_icon_rise": (10, True, "Keep bubble icons above the numbers."),
    "bubble_baseline_drop": (17, True, "Leave a gap between icon and number."),
    "heart_half_size": (6, True, "Keep the heart smaller than its readout."),
    "heart_lobe": ((0.48, -0.18, 0.52), False, "Join the lobes to the heart tip."),
    "heart_tip": (((-0.98, -0.05), (0.98, -0.05), (0, 0.95)), False, "Join the tip under both lobes."),
    "stress_icon_width": (20, True, "Fit the stress icon inside its bubble."),
    "stress_icon_amplitude": (2, True, "Keep the stress icon legible."),
    "stress_icon_half_cycles": (3, False, "Draw one and a half cycles in the stress icon."),
    "stress_icon_segments": (12, False, "Keep the stress icon rounded."),
    "bb_center_x": (208, True, "Keep the bolt and number together at center."),
    "bb_baseline_drop": (14, True, "Align the readout with the bolt."),
    "bb_size": (40, True, "Give Body Battery the largest metric readout."),
    "bb_capsule_height": (44, True, "Protect the low reading from the waterline."),
    "bb_capsule_padding": (10, True, "Give the warning readout breathing room."),
    "bolt_half_size": (12, True, "Bring the bolt closer to the readout cap height."),
    "bolt_cell": (12, True, "Reserve space for the bolt before the value."),
    "bolt_gap": (4, True, "Keep the bolt clear of the value."),
    "bolt_center_inset": (5, True, "Center the bolt in its visible cell."),
    "bolt_vertices": (
        ((0.25, -1), (-0.7, 0.12), (-0.02, 0.12), (-0.25, 1), (0.7, -0.15), (0.02, -0.15)),
        False,
        "Make a recognizable six-point bolt.",
    ),
    "aod_shift_radius": (4, False, "Keep the shift inside the burn-in square."),
    "aod_ink_luma": (0.38, False, "Keep AOD below six percent over the visible disc."),
    "aod_max_multiplier": (0.75, False, "Cap dimming for potentially darker accents."),
    "luma_weights": ((0.2126, 0.7152, 0.0722), False, "Use the approved screen-luma formula."),
    "target_padding": (12, False, "Keep touch padding in pixels at both sizes."),
    "bb_target": ((208, 344), True, "Keep the Body Battery touch area inside the well."),
    "steps_target": ((112, 118), True, "Cover the steps number inside the well."),
    "im_target": ((304, 118), True, "Cover intensity minutes inside the well."),
    "target_pen": (2, False, "Show the touch boundary over the black outline."),
    "target_backing_pen": (4, False, "Keep the boundary readable over the water."),
    "target_badge_radius": (9, True, "Keep the target numbers compact."),
    "target_badge_size": (14, True, "Make the target numbers readable."),
    "target_badge_angles": ((0, 0, 225, 135, 180), False, "Place badges clear of the readouts."),
    "target_legend_height": (84, True, "Leave room for the legend below the face."),
    "target_legend_baselines": ((29, 56), True, "Separate the legend's two rows."),
    "target_legend_size": (17, True, "Keep target names readable."),
}

TIME = "Saira Extra Condensed", 600
SMALL = "Saira Semi Condensed", 600
FONT_FILES = {
    TIME: "SairaExtraCondensed-SemiBold.ttf",
    SMALL: "SairaSemiCondensed-SemiBold.ttf",
}
DIGITS = "0123456789"
MISSING = "--"
BITMAPS = {
    "Time": (TIME, "time_size", DIGITS + ":"),
    "Body Battery": (SMALL, "bb_size", DIGITS + "-"),
    "Text": (SMALL, "text_size", ascii_uppercase + DIGITS + "./-"),
    "Small": (SMALL, "small_size", DIGITS + "%"),
}
SVG_NS = "http://www.w3.org/2000/svg"
TEXT_CSS = "text{font-kerning:none;font-variant-ligatures:none}"


@cache
def font_face(face, characters):
    options = subset.Options()
    options.name_IDs.extend((13, 14))
    with TTFont(FONTS / FONT_FILES[face], recalcTimestamp=False) as font:
        subsetter = subset.Subsetter(options)
        subsetter.populate(text=characters)
        subsetter.subset(font)
        font.flavor = "woff"
        buffer = BytesIO()
        font.save(buffer)
    payload = base64.b64encode(buffer.getvalue()).decode("ascii")
    family, weight = face
    return (
        f'@font-face{{font-family:"{family}";font-weight:{weight};'
        f'src:url(data:font/woff;base64,{payload}) format("woff")}}'
    )


def embedded_fonts(root):
    characters = {}
    for node in root.iter():
        if node.tag.rsplit("}", maxsplit=1)[-1] == "text":
            face = node.get("font-family"), int(node.get("font-weight"))
            characters.setdefault(face, set()).update(node.text)
    return characters


def font_css(root):
    return " ".join([
        *(font_face(face, "".join(sorted(characters)))
          for face, characters in sorted(embedded_fonts(root).items())),
        TEXT_CSS,
    ])


def half_up(value):
    return math.floor(value + Fraction(1, 2))


def scale(value, size):
    if isinstance(value, tuple):
        return tuple(scale(item, size) for item in value)
    return half_up(Fraction(str(value)) * size / MASTER_SIZE)


def sized(value, scales, size):
    return scale(value, size) if scales and size != MASTER_SIZE else value


@cache
def layout(size):
    if size not in SIZES:
        raise ValueError(f"Unsupported face size: {size}")
    g = SimpleNamespace(
        **{key: sized(value, changes, size) for key, (value, changes, _) in CONSTANTS.items()}
    )
    g.bb_capsule_top = g.hr_center[1] + g.bubble_radius
    g.bb_capsule_bottom = g.bb_capsule_top + g.bb_capsule_height
    g.bb_center = (g.bb_center_x, g.bb_capsule_top + g.bb_capsule_height / 2)
    return g


def tinted_color(rgb, multiplier):
    factor = Fraction(str(multiplier))
    return "#" + "".join(f"{half_up(channel * factor):02X}" for channel in rgb)


def relative_luminance(color):
    channels = (channel / 255 for channel in bytes.fromhex(color[1:]))
    linear = (channel / 12.92 if channel <= 0.04045 else ((channel + 0.055) / 1.055)**2.4
              for channel in channels)
    return sum(weight * channel for weight, channel in zip(layout(MASTER_SIZE).luma_weights, linear))


def contrast_ratio(first, second):
    darker, lighter = sorted((relative_luminance(first), relative_luminance(second)))
    return (lighter + 0.05) / (darker + 0.05)


@cache
def pool_multiplier(theme):
    accent = THEMES[theme]
    rgb = tuple(bytes.fromhex(accent[1:]))
    starting_multiplier = POOL_MULTIPLIER_OVERRIDES.get(theme, MULTIPLIERS["pool"])
    start = half_up(Fraction(str(starting_multiplier)) * 100)
    for hundredths in range(start, -1, -1):
        multiplier = Fraction(hundredths, 100)
        pool = tinted_color(rgb, multiplier)
        if contrast_ratio(accent, pool) >= 4.5 and contrast_ratio(FIXED_COLORS["white"], pool) >= 7:
            return multiplier
    raise ValueError(f"No pool tint meets the contrast targets for {theme}")


def theme_palette(theme):
    rgb = tuple(bytes.fromhex(THEMES[theme][1:]))
    g = layout(MASTER_SIZE)
    luma = sum(Fraction(str(w)) * c for w, c in zip(g.luma_weights, rgb)) / 255
    aod = min(Fraction(str(g.aod_max_multiplier)), Fraction(str(g.aod_ink_luma)) / luma)
    factors = {**MULTIPLIERS, "well": WELL_MULTIPLIER_OVERRIDES.get(theme, MULTIPLIERS["well"]),
               "pool": pool_multiplier(theme), "aod": aod}
    return {
        name: {
            "multiplier": float(factor),
            "color": tinted_color(rgb, factor),
        }
        for name, factor in factors.items()
    }


@dataclass(frozen=True)
class Snapshot:
    time: str = "08:42"
    seconds: int | None = 37
    date: tuple[str, str] = ("THU", "12/11")
    bb: int | None = 56
    stress: int | None = 27
    hr: int | None = 62
    hr_zone: int | None = 1
    steps: int | None = 1147
    steps_goal: int | None = 3110
    im: int | None = 95
    im_goal: int | None = 150
    battery: int | None = 78
    mode: str = "awake"
    theme: str = DEFAULT_THEME
    size: int = MASTER_SIZE


@dataclass(frozen=True)
class Box:
    left: float
    top: float
    right: float
    bottom: float

    def corners(self):
        return ((self.left, self.top), (self.left, self.bottom),
                (self.right, self.top), (self.right, self.bottom))

    def expand(self, amount):
        return Box(self.left - amount, self.top - amount,
                   self.right + amount, self.bottom + amount)

    def transform(self, ratio, x, y):
        return Box(self.left * ratio + x, self.top * ratio + y,
                   self.right * ratio + x, self.bottom * ratio + y)


def union(boxes):
    return Box(min(b.left for b in boxes), min(b.top for b in boxes),
               max(b.right for b in boxes), max(b.bottom for b in boxes))


@cache
def font_data(face):
    font = TTFont(FONTS / FONT_FILES[face])
    return font.getBestCmap(), font.getGlyphSet(), font["head"].unitsPerEm


@cache
def glyph_metrics(face, character, px):
    cmap, glyphs, units = font_data(face)
    glyph = glyphs[cmap[ord(character)]]
    pen = BoundsPen(glyphs)
    glyph.draw(pen)
    factor = Fraction(px, units)
    return float(glyph.width * factor), (
        tuple(float(value * factor) for value in pen.bounds) if pen.bounds else None
    )


@cache
def measure(face, text, px, tracking=0):
    """Return the advance and ink box relative to a left-anchored baseline."""
    boxes = []
    offset = 0
    for character in text:
        advance, bounds = glyph_metrics(face, character, px)
        if bounds:
            left, bottom, right, top = bounds
            boxes.append(Box(offset + left, -top, offset + right, -bottom))
        offset += advance + tracking
    return offset - tracking, union(boxes)


@cache
def time_cells(size):
    px = layout(size).time_size
    digit = max(glyph_metrics(TIME, ch, px)[0] for ch in DIGITS)
    colon = glyph_metrics(TIME, ":", px)[0]
    return half_up(digit), half_up(colon)


def time_positions(size):
    digit, colon = time_cells(size)
    start = layout(size).center - (4 * digit + colon) / 2
    return tuple(start + delta for delta in (
        digit / 2, digit * 1.5, 2 * digit + colon / 2,
        2.5 * digit + colon, 3.5 * digit + colon,
    ))


def centered_glyph_ink(face, ch, size, x, y):
    advance, box = measure(face, ch, size)
    return box.transform(1, x - advance / 2, y)


@cache
def time_ink_box(size):
    g = layout(size)
    digits = []
    colon = None
    for index, x in enumerate(time_positions(size)):
        for character in (":" if index == 2 else DIGITS):
            ink = centered_glyph_ink(TIME, character, g.time_size, x, g.time_baseline)
            if character == ":":
                colon = ink
            else:
                digits.append(ink)
    digit_ink = union(digits)
    return replace(union([digit_ink, colon]), bottom=digit_ink.bottom)


@cache
def seconds_ink(size):
    g = layout(size)
    _, ink = measure(SMALL, "00", g.small_size)
    return ink.transform(1, g.seconds_x, g.seconds_baseline)


def unrounded_pool_level(bb, g):
    return g.pool_empty_y - Fraction(bb, g.percent_max) * (g.pool_empty_y - g.pool_full_y)


def pool_level(bb, size):
    if bb is None:
        return None
    g = layout(size)
    y = unrounded_pool_level(bb, g)
    return g.level_step * half_up(y / g.level_step)


def snapped_pool_level(bb, g):
    y = pool_level(bb, g.size)
    if y is None:
        return None
    clearance = Fraction(g.waterline_pen, 2) + g.waterline_bubble_guard
    step = g.level_step
    for edge in (g.bb_capsule_top, g.bb_capsule_bottom):
        if abs(y - edge) < clearance:
            if unrounded_pool_level(bb, g) < edge:
                return step * math.floor((edge - clearance) / step)
            return step * math.ceil((edge + clearance) / step)
    return y


def aod_offset(minute):
    """Walk a diamond staircase one pixel at a time."""
    radius = layout(MASTER_SIZE).aod_shift_radius

    def triangle(index):
        index %= 4 * radius
        return index - radius if index <= 2 * radius else 3 * radius - index

    return triangle(minute // 2), triangle((minute + 1) // 2 + radius)


def number(value):
    """Use stable SVG precision for both the SVG and its geometry checks."""
    if isinstance(value, (int, float, Fraction)):
        return f"{float(value):.6f}".rstrip("0").rstrip(".")
    return str(value)


@dataclass(frozen=True)
class Shape:
    role: str
    points: tuple
    radius: float = 0
    paint: str | None = None

    def transform(self, ratio, x, y):
        return Shape(self.role, tuple((px * ratio + x, py * ratio + y)
                                     for px, py in self.points), self.radius * ratio, self.paint)


@dataclass(frozen=True)
class Text:
    role: str
    value: str
    face: tuple
    size: int
    x: float
    y: float
    anchor: str
    tracking: float
    xs: tuple | None = None
    paint: str | None = None

    def bounds(self):
        if self.xs is not None:
            bounds = union([
                centered_glyph_ink(self.face, ch, self.size, x, self.y)
                for ch, x in zip(self.value, self.xs, strict=True)
            ])
        else:
            advance, ink = measure(self.face, self.value, self.size, self.tracking)
            offset = {"start": 0, "middle": advance / 2, "end": advance}[self.anchor]
            bounds = ink.transform(1, self.x - offset, self.y)
        return bounds


class Drawing:
    """Build SVG nodes and keep the actual draw calls available to the checker."""

    def __init__(self, size, *, height=None, disc=True, background=FIXED_COLORS["black"]):
        self.size = size
        self.height = size if height is None else height
        self.disc = disc
        self.root = ET.Element("svg", {
            "xmlns": SVG_NS, "width": str(size),
            "height": str(self.height), "viewBox": f"0 0 {size} {self.height}",
        })
        self.node("rect", width=size, height=self.height, fill=background)
        self.style = self.node("style")
        self.defs = self.node("defs")
        self.shapes = []
        self.rectangles = {}
        self.texts = []
        self.icon_anchors = {}
        self.clips = {}
        self.embedded = []
        self.leaders = []
        self.operations = {tier: Counter() for tier in ("static", "minute", "second")}

    def count(self, role, operation, count=1):
        if role == "seconds" or role.startswith("hr"):
            tier = "second"
        elif role in ("ring-background", "well", "lip", "steps-ticks", "im-ticks", "aod-background"):
            tier = "static"
        else:
            tier = "minute"
        self.operations[tier][operation] += count

    def call_totals(self):
        return {tier: {**dict(sorted(calls.items())), "total": sum(calls.values())}
                for tier, calls in self.operations.items()}

    def node(self, tag, parent=None, **attrs):
        attrs = {key.replace("_", "-"): number(value) for key, value in attrs.items()}
        return ET.SubElement(self.root if parent is None else parent, tag, attrs)

    def circle(self, role, x, y, radius, fill, pen=0, stroke="none", parent=None, **attrs):
        if pen:
            attrs.update(stroke=stroke, stroke_width=pen)
            self.count(role, "drawCircle")
        if fill != "none":
            self.count(role, "fillCircle")
        self.node("circle", parent, cx=x, cy=y, r=radius, fill=fill, **attrs)
        self.shapes.append(Shape(role, ((x, y),), radius + pen / 2,
                                 stroke if fill == "none" else fill))

    def rect(self, role, x, y, w, h, fill, pen=0, stroke="none", corner=0):
        attrs = {"rx": corner} if corner else {}
        if pen:
            attrs.update(stroke=stroke, stroke_width=pen)
            self.count(role, "drawRoundedRectangle" if corner else "drawRectangle")
        if fill != "none":
            self.count(role, "fillRoundedRectangle" if corner else "fillRectangle")
        rect = self.node("rect", x=x, y=y, width=w, height=h, fill=fill, **attrs)
        self.rectangles.setdefault(role, []).append(rect)
        if corner and corner * 2 == h and w >= h:
            points = ((x + corner, y + corner), (x + w - corner, y + corner))
            self.shapes.append(Shape(role, points, corner + pen / 2, stroke if fill == "none" else fill))
        else:
            self.shapes.append(Shape(role, Box(x, y, x + w, y + h).corners(), pen / 2,
                                     stroke if fill == "none" else fill))

    def line(self, role, a, b, pen, stroke):
        self.count(role, "drawLine")
        self.node("line", x1=a[0], y1=a[1], x2=b[0], y2=b[1],
                  stroke=stroke, stroke_width=pen)
        self.shapes.append(Shape(role, (a, b), pen / 2, stroke))

    def polygon(self, role, points, fill, parent=None, **attrs):
        self.count(role, "fillPolygon")
        coords = " ".join(f"{number(x)},{number(y)}" for x, y in points)
        self.node("polygon", parent, points=coords, fill=fill, **attrs)
        self.shapes.append(Shape(role, tuple(points), paint=fill))

    def polyline(self, role, points, pen, stroke, join="round"):
        self.count(role, "drawLine", len(points) - 1)
        coords = " ".join(f"{number(x)},{number(y)}" for x, y in points)
        self.node("polyline", points=coords, fill="none", stroke=stroke, stroke_width=pen,
                  stroke_linejoin=join, stroke_linecap="round")
        # The default SVG miter limit is four half-pen widths.
        self.shapes.append(Shape(role, tuple(points), pen * (2 if join == "miter" else 0.5), stroke))

    def vertical_clip(self, name, top, bottom):
        self.count(name, "setClip")
        clip = self.node("clipPath", self.defs, id=name)
        self.node("rect", clip, x=0, y=top, width=self.size, height=bottom - top)
        self.clips[name] = (top, bottom)
        return f"url(#{name})"

    def text(self, role, value, x, y, face, px, fill, *, anchor="start", tracking=0, xs=None):
        self.count(role, "drawText")
        attrs = {"letter_spacing": tracking} if tracking else {}
        svg_x = " ".join(map(number, xs)) if xs is not None else x
        position = dict(x=svg_x, y=y, text_anchor=anchor, font_size=px,
                        font_family=face[0], font_weight=face[1])
        self.node("text", fill=fill, **position, **attrs).text = value
        self.texts.append(Text(role, value, face, px, x, y, anchor, tracking, xs, fill))

    def embed(self, drawing, ratio, x, y):
        group = self.node("g", transform=f"translate({number(x)} {number(y)}) scale({number(ratio)})")
        group.extend(deepcopy(list(drawing.root)[2:]))
        prefix = f"face-{len(self.embedded)}-"
        ids = {node.get("id"): prefix + node.get("id") for node in group.iter() if "id" in node.attrib}
        for node in group.iter():
            if "id" in node.attrib:
                node.set("id", ids[node.get("id")])
            clip = node.get("clip-path", "")
            if clip.startswith("url(#") and clip[5:-1] in ids:
                node.set("clip-path", f"url(#{ids[clip[5:-1]]})")
        self.embedded.append((drawing, ratio, x, y))

    def svg(self):
        self.style.text = font_css(self.root)
        ET.indent(self.root)
        svg = ET.tostring(self.root, encoding="unicode")
        # Preserve the XML namespace without emitting a literal URL.
        namespace = SVG_NS.replace(":", "&#58;", 1)
        return svg.replace(f'xmlns="{SVG_NS}"', f'xmlns="{namespace}"', 1) + "\n"


def polar(x, y, radius, degrees):
    angle = math.radians(degrees)
    return x + radius * math.sin(angle), y - radius * math.cos(angle)


def chord(y, g):
    return math.sqrt(max(0, g.well_radius**2 - (y - g.center)**2))


def readiness_color(bb, palette, g):
    if bb is not None and bb <= g.bb_red_end:
        return FIXED_COLORS["red"]
    if bb is not None and bb <= g.bb_orange_end:
        return FIXED_COLORS["orange"]
    return palette["accent"]


def draw_time(art, snapshot, g, palette, dx=0, dy=0):
    xs = tuple(x + dx for x in time_positions(snapshot.size))
    fill = palette["aod"] if snapshot.mode == "aod" else palette["accent"]
    art.text("time", snapshot.time, g.center + dx, g.time_baseline + dy, TIME, g.time_size,
             fill, anchor="middle", xs=xs)


def draw_date(art, snapshot, g, palette, dx=0, dy=0):
    weekday, day = snapshot.date
    weekday_width, _ = measure(SMALL, weekday, g.text_size, g.date_tracking)
    day_width, _ = measure(SMALL, day, g.text_size, g.date_tracking)
    x = g.center + dx - (weekday_width + g.date_gap + day_width) / 2
    y = g.date_baseline + dy
    aod = snapshot.mode == "aod"
    art.text("weekday", weekday, x, y, SMALL, g.text_size,
             palette["aod"] if aod else palette["accent"], tracking=g.date_tracking)
    art.text("date", day, x + weekday_width + g.date_gap, y, SMALL, g.text_size,
             palette["aod"] if aod else FIXED_COLORS["white"], tracking=g.date_tracking)


def goal_ticks(value, goal, count):
    return min(count, count * value // goal) if value is not None and goal and goal > 0 else 0


def draw_ticks(art, g, angles, count, radii, color, role):
    start, end = angles
    inner, outer = radii
    for index in range(count):
        angle = start + index * (end - start) / (g.tick_count - 1)
        art.line(role, polar(g.center, g.center, inner, angle),
                 polar(g.center, g.center, outer, angle), g.tick_pen, color)


def format_metric(value):
    return MISSING if value is None else f"{value:,}".replace(",", ".")


def draw_goal_numbers(art, snapshot, g, palette, steps_lit, im_lit):
    for role, value, goal, x, anchor, lit in (
        ("steps", snapshot.steps, snapshot.steps_goal, g.steps_x, "start", steps_lit),
        ("im", snapshot.im, snapshot.im_goal, g.im_x, "end", im_lit),
    ):
        label = format_metric(value)
        art.text(role, label, x, g.goal_baseline, SMALL, g.text_size,
                 FIXED_COLORS["white"], anchor=anchor)
        if goal is None or goal <= 0:
            continue
        width, _ = measure(SMALL, label, g.text_size)
        color = palette["accent"] if lit == g.tick_count else FIXED_COLORS["gray"]
        if role == "steps":
            icon_x = x + width + g.goal_icon_gap
            dx, dy = g.foot_separation
            w, h = g.foot_sole_diameter
            for direction in (-1, 1):
                cx = icon_x + direction * dx / 2
                cy = g.goal_icon_y - direction * dy / 2
                art.rect("steps-icon", cx - w / 2, cy - h / 2, w, h, color, corner=w / 2)
                art.circle("steps-icon", cx, cy + g.foot_heel_drop, g.foot_heel_radius, color)
        else:
            icon_x = x - width - g.goal_icon_gap
            w, h = g.chevron_half_size
            for dy in (-g.chevron_offset, g.chevron_offset):
                y = g.goal_icon_y + dy
                art.polyline("im-icon", ((icon_x - w, y + h), (icon_x, y - h),
                                        (icon_x + w, y + h)), g.icon_pen, color, join="miter")
        art.icon_anchors[f"{role}-icon"] = (icon_x, g.goal_icon_y)


def draw_battery(art, value, g):
    color = FIXED_COLORS["gray"]
    if value is not None:
        if value <= g.battery_red_end:
            color = FIXED_COLORS["red"]
        elif value <= g.battery_orange_end:
            color = FIXED_COLORS["orange"]
    cy = g.battery_y
    width, height = g.battery_size
    nub_w, nub_h = g.battery_nub
    text_offset = width + nub_w + g.battery_text_gap
    value_text = f"{value}%" if value is not None else None
    dash_w, dash_h = g.battery_dash_size
    if value_text is None:
        text_end = g.battery_dash_count * dash_w + (g.battery_dash_count - 1) * g.battery_dash_gap
    else:
        _, label_ink = measure(SMALL, value_text, g.small_size)
        text_end = label_ink.right
    x = g.center - (text_offset + text_end - g.battery_pen / 2) / 2
    text_x = x + text_offset
    y = cy - height / 2
    art.icon_anchors["battery-icon"] = (x + width / 2, cy)
    art.rect("battery", x, y, width, height, "none", g.battery_pen, color, g.battery_corner)
    art.rect("battery", x + width, cy - nub_h / 2, nub_w, nub_h, color)
    if value is None:
        for index in range(g.battery_dash_count):
            dash_x = text_x + index * (dash_w + g.battery_dash_gap)
            art.rect("battery", dash_x, g.battery_baseline - g.battery_dash_rise,
                     dash_w, dash_h, color)
    else:
        inset = g.battery_fill_inset
        fill_w = max(g.battery_min_fill, half_up(Fraction((width - 2 * inset) * value, g.percent_max)))
        art.rect("battery", x + inset, y + inset, fill_w, height - 2 * inset, color)
        art.text("battery", value_text, text_x, g.battery_baseline,
                 SMALL, g.small_size, color)


def draw_ring(art, role, x, y, g, fraction, color, track):
    radius = g.bubble_ring_radius
    pen = g.bubble_ring_pen
    art.circle(role, x, y, radius, "none", pen, track)
    if fraction == 1:
        art.circle(role, x, y, radius, "none", pen, color)
    elif fraction > 0:
        end = g.turn * fraction
        tx, ty = polar(x, y, radius, end)
        large = int(end > g.turn / 2)
        path = f"M{number(x)},{number(y - radius)} A{radius},{radius} 0 {large} 1 {number(tx)},{number(ty)}"
        art.node("path", d=path, fill="none", stroke=color, stroke_width=pen)
        art.count(role, "drawArc")
        art.shapes.append(Shape(role, ((x, y),), radius + pen / 2, color))


def draw_heart(art, x, y, g, color):
    art.icon_anchors["hr-icon"] = (x, y)
    size = g.heart_half_size
    dx, dy, radius = (factor * size for factor in g.heart_lobe)
    for cx in (x - dx, x + dx):
        art.circle("hr-icon", cx, y + dy, radius, color)
    art.polygon("hr-icon", [(x + px * size, y + py * size) for px, py in g.heart_tip], color)


def draw_stress_icon(art, x, y, g, missing, color):
    art.icon_anchors["stress-icon"] = (x, y)
    width = g.stress_icon_width
    start = x - width / 2
    if missing:
        art.polyline("stress-icon", ((start, y), (start + width, y)), g.icon_pen, color)
        return
    half_cycles = g.stress_icon_half_cycles
    amplitude = g.stress_icon_amplitude
    n = g.stress_icon_segments
    points = [
        (start + width * i / n, y - amplitude * math.cos(math.pi * i / n * half_cycles))
        for i in range(n + 1)
    ]
    art.polyline("stress-icon", points, g.icon_pen, color)


def draw_hr(art, snapshot, g, palette):
    x, y = g.hr_center
    zone = (snapshot.hr_zone or 0) if snapshot.hr is not None else 0
    color = ZONE_COLORS[zone - 1] if zone else FIXED_COLORS["gray"]
    art.circle("hr-moat", x, y, g.bubble_radius, palette["well"])
    draw_ring(art, "hr-ring", x, y, g, zone / len(ZONE_COLORS), color, palette["track"])
    draw_heart(art, x, y - g.bubble_icon_rise, g, color)
    art.text("hr", format_metric(snapshot.hr), x, y + g.bubble_baseline_drop,
             SMALL, g.text_size, FIXED_COLORS["white"], anchor="middle")


def draw_stress(art, snapshot, g, palette):
    x, y = g.stress_center
    stress = snapshot.stress
    orange_start, red_start = g.stress_thresholds
    art.circle("stress-moat", x, y, g.bubble_radius, palette["well"])
    if stress is not None and stress > red_start:
        art.circle("stress-fill", x, y, g.stress_fill_radius, FIXED_COLORS["red"])
        ink = icon_color = FIXED_COLORS["ink"]
    else:
        ink = FIXED_COLORS["white"]
        icon_color = palette["accent"]
        if stress is None:
            icon_color = FIXED_COLORS["gray"]
        elif stress > orange_start:
            icon_color = FIXED_COLORS["orange"]
        draw_ring(art, "stress-ring", x, y, g, (stress or 0) / g.percent_max,
                  icon_color, palette["track"])
    draw_stress_icon(art, x, y - g.bubble_icon_rise, g, stress is None, icon_color)
    art.text("stress", format_metric(stress), x, y + g.bubble_baseline_drop,
             SMALL, g.text_size, ink, anchor="middle")


def bb_readout_layout(value, g):
    x = g.bb_center_x
    width, _ = measure(SMALL, value, g.bb_size)
    group_width = width + g.bolt_gap + g.bolt_cell
    start = x - group_width / 2
    digit_width = max(glyph_metrics(SMALL, digit, g.bb_size)[0] for digit in DIGITS)
    half_width = digit_width + (g.bolt_gap + g.bolt_cell) / 2 + g.bb_capsule_padding
    left = math.floor(x - half_width)
    return start, Box(left, g.bb_capsule_top, 2 * x - left, g.bb_capsule_bottom)


def draw_bb(art, snapshot, g, palette):
    _, y = g.bb_center
    value = format_metric(snapshot.bb)
    start, capsule = bb_readout_layout(value, g)
    bolt_x = start + g.bolt_center_inset
    vertices = [(bolt_x + dx * g.bolt_half_size, y + dy * g.bolt_half_size)
                for dx, dy in g.bolt_vertices]
    color = readiness_color(snapshot.bb, palette, g)
    bolt_color = ink = color
    if snapshot.bb is None:
        bolt_color, ink = FIXED_COLORS["gray"], FIXED_COLORS["white"]
    elif snapshot.bb <= g.bb_orange_end:
        width = capsule.right - capsule.left
        height = g.bb_capsule_height
        critical = snapshot.bb <= g.bb_red_end
        art.rect("bb-capsule", capsule.left, capsule.top, width, height,
                 color if critical else palette["well"], corner=height / 2)
        if critical:
            bolt_color = ink = FIXED_COLORS["ink"]
        else:
            art.rect("bb-capsule", capsule.left + 1, capsule.top + 1, width - 2, height - 2,
                     "none", pen=2, stroke=color, corner=height / 2 - 1)
    art.polygon("bb-bolt", vertices, bolt_color)
    art.icon_anchors["bb-bolt"] = (bolt_x, y)
    art.text("bb", value, start + g.bolt_gap + g.bolt_cell, y + g.bb_baseline_drop,
             SMALL, g.bb_size, ink)


def waterline_gaps(g, top, bottom, bb_box):
    if bottom >= bb_box.top and top <= bb_box.bottom:
        yield bb_box.left - g.waterline_gap, bb_box.right + g.waterline_gap
    for x, y in (g.hr_center, g.stress_center):
        distance = max(top - y, y - bottom, 0)
        if distance <= g.bubble_radius + g.waterline_bubble_guard:
            clearance_radius = g.bubble_radius + g.waterline_gap
            half = math.sqrt(max(0, clearance_radius**2 - distance**2))
            yield x - half, x + half


def draw_waterline(art, g, bb, color, bb_box):
    if bb is None or bb <= g.bb_red_end:
        return
    y = snapped_pool_level(bb, g)
    pen = g.waterline_pen
    top = y - pen // 2
    bottom = top + pen
    # Keep the nominal wall inset and fit the lower corners of the integer rectangle.
    half = min(chord(y + pen / 2, g) - 1, chord(bottom, g))
    start, right = math.ceil(g.center - half), math.floor(g.center + half)
    for gap_left, gap_right in sorted(waterline_gaps(g, top, bottom, bb_box)):
        end = min(math.floor(gap_left), right)
        if end - start >= g.waterline_min_piece:
            art.rect("waterline", start, top, end - start, pen, color)
        start = max(start, math.ceil(gap_right))
    if right - start >= g.waterline_min_piece:
        art.rect("waterline", start, top, right - start, pen, color)


def draw_pool(art, snapshot, g, palette):
    y = snapped_pool_level(snapshot.bb, g)
    if y is None:
        return
    clip = art.vertical_clip("pool", y, g.size)
    art.circle("pool", g.center, g.center, g.well_radius, palette["pool"], clip_path=clip)
    art.count("pool", "setClip")
    _, bb_box = bb_readout_layout(format_metric(snapshot.bb), g)
    draw_waterline(art, g, snapshot.bb, readiness_color(snapshot.bb, palette, g), bb_box)


def draw_awake(art, snapshot, g, palette):
    steps_lit = goal_ticks(snapshot.steps, snapshot.steps_goal, g.tick_count)
    im_lit = goal_ticks(snapshot.im, snapshot.im_goal, g.tick_count)

    art.circle("ring-background", g.center, g.center, g.disc_radius, palette["background"])
    art.circle("well", g.center, g.center, g.well_radius, palette["well"])
    art.circle("lip", g.center, g.center, g.lip_radius, "none", g.lip_pen, palette["lip"])
    draw_ticks(art, g, g.steps_angles, g.tick_count, g.unlit_tick_radii, palette["track"], "steps-ticks")
    draw_ticks(art, g, g.im_angles, g.tick_count, g.unlit_tick_radii, palette["track"], "im-ticks")
    draw_pool(art, snapshot, g, palette)
    draw_ticks(art, g, g.steps_angles, steps_lit, g.lit_tick_radii, palette["accent"], "lit-tick")
    draw_ticks(art, g, g.im_angles, im_lit, g.lit_tick_radii, palette["accent"], "lit-tick")
    draw_time(art, snapshot, g, palette)
    if snapshot.seconds is not None:
        art.text("seconds", f"{snapshot.seconds:02d}", g.seconds_x, g.seconds_baseline,
                 SMALL, g.small_size, palette["seconds"])
    draw_battery(art, snapshot.battery, g)
    draw_date(art, snapshot, g, palette)
    draw_goal_numbers(art, snapshot, g, palette, steps_lit, im_lit)
    draw_stress(art, snapshot, g, palette)
    draw_bb(art, snapshot, g, palette)
    draw_hr(art, snapshot, g, palette)


def face_drawing(snapshot):
    g = layout(snapshot.size)
    art = Drawing(g.size)
    palette = {role: data["color"] for role, data in theme_palette(snapshot.theme).items()}
    if snapshot.mode == "awake":
        draw_awake(art, snapshot, g, palette)
    elif snapshot.mode == "aod":
        art.count("aod-background", "fillRectangle")
        hours, minutes = map(int, snapshot.time.split(":"))
        dx, dy = aod_offset(hours * 60 + minutes)
        draw_time(art, snapshot, g, palette, dx, dy)
        draw_date(art, snapshot, g, palette, dx, dy)
    else:
        raise ValueError(f"Unsupported face mode: {snapshot.mode}")
    return art


def render(snapshot) -> str:
    """Return the SVG for one awake or AOD snapshot."""
    return face_drawing(snapshot).svg()


def target_radius(g):
    return g.bubble_radius + g.target_padding


def targets(size):
    g = layout(size)
    radius = target_radius(g)
    return {
        "Steps": (*g.steps_target, radius),
        "Intensity minutes": (*g.im_target, radius),
        "Heart rate": (*g.hr_center, radius),
        "Stress": (*g.stress_center, radius),
        "Body Battery": (*g.bb_target, radius),
    }


def targets_drawing(size=MASTER_SIZE):
    g = layout(size)
    art = Drawing(size, height=size + g.target_legend_height, disc=False)
    art.embed(face_drawing(Snapshot(size=size)), 1, 0, 0)
    color = FIXED_COLORS["targets"]
    black = FIXED_COLORS["black"]
    targets_by_name = targets(size)
    draw_target_rings(art, size, color)
    for i, ((x, y, radius), angle) in enumerate(
        zip(targets_by_name.values(), g.target_badge_angles, strict=True), start=1
    ):
        badge_x, badge_y = polar(x, y, radius, angle)
        number_text = str(i)
        _, ink = measure(SMALL, number_text, g.target_badge_size)
        art.circle("target-badge", badge_x, badge_y, g.target_badge_radius, black)
        art.text("target-number", number_text, badge_x, badge_y - (ink.top + ink.bottom) / 2,
                 SMALL, g.target_badge_size, color, anchor="middle")
    names = [f"{i}  {label}" for i, label in enumerate(targets_by_name, start=1)]
    for row, y in zip((names[:3], names[3:]), g.target_legend_baselines, strict=True):
        for i, label in enumerate(row):
            x = size * (i + 0.5) / len(row)
            art.text("target-legend", label, x, size + y, SMALL, g.target_legend_size,
                     color, anchor="middle")
    return art


def draw_target_rings(art, size, color):
    g = layout(size)
    for name, (x, y, radius) in targets(size).items():
        art.circle("target-backing", x, y, radius, "none", g.target_backing_pen, FIXED_COLORS["black"])
        art.circle(f"target-{name}", x, y, radius, "none", g.target_pen, color)


def frame_catalog():
    normal = Snapshot()
    widest = replace(
        normal, time="23:58", seconds=59, date=("MON", "28/12"), bb=100, stress=100,
        hr=199, hr_zone=5, steps=100000, steps_goal=10000, im=1234, battery=100,
    )
    aod = replace(normal, seconds=None, mode="aod")
    samples = {
        "normal": normal,
        "normal-noseconds": replace(normal, seconds=None),
        "warn-orange": replace(normal, bb=20, stress=60, hr=150, hr_zone=4, battery=18, seconds=None),
        "warn-red": replace(normal, bb=10, stress=80, hr=180, hr_zone=5, im=40, battery=9, seconds=None),
        **{f"bb-{bb}": replace(normal, bb=bb) for bb in (0, 6, 10, 15, 20, 30, 42, 48, 56, 75, 90, 100)},
        **{f"stress-{stress}": replace(normal, stress=stress) for stress in (65, 90)},
        "missing": replace(normal, bb=None, stress=None, hr=None, hr_zone=None,
                           steps=None, im=None, battery=None),
        "goal-reached": replace(normal, steps=3512, im=162),
        "widest": widest,
        "aod": aod,
        "aod-0808": replace(aod, time="08:08"),
    }
    themed = ("normal", "warn-orange", "warn-red", "aod-0808")
    frames = {}
    for theme in THEMES:
        names = samples if theme == DEFAULT_THEME else themed
        for name in names:
            frames[f"{MASTER_SIZE}/{theme}/{name}.svg"] = replace(samples[name], theme=theme)
    size = SIZES[-1]
    preview = ("normal", "warn-orange", "warn-red", "widest", "bb-60", "aod", "aod-0808")
    samples["bb-60"] = replace(normal, bb=60)
    for name in preview:
        frames[f"{size}/{DEFAULT_THEME}/{name}.svg"] = replace(samples[name], size=size)
    return frames


# Use an intermediate tint so the dark well and lighter bezel both stay visible.
STORE_SNAPSHOT = Snapshot(bb=75)
STORE_PALETTE = {role: entry["color"] for role, entry in theme_palette("mint").items()}
STORE_MULTIPLIERS = {
    "background": 0.13,  # Separate the Store canvas from the face's well and bezel.
    "target-fill": 0.12,  # Identify the long-press areas without hiding their readings.
}
STORE_INKS = {
    role: tinted_color(bytes.fromhex(THEMES["mint"][1:]), multiplier)
    for role, multiplier in STORE_MULTIPLIERS.items()
}
STORE_BACKGROUND = STORE_INKS["background"]
STORE_TARGET_PEN = 2.5
STORE_LEADER_PEN = 2.5
STORE_DOT_RADIUS = 7
STORE_DOT_PEN = 3
STORE_HALO = 2
STORE_DOT_OUTER_RADIUS = STORE_DOT_RADIUS + STORE_DOT_PEN / 2 + STORE_HALO
STORE_ANATOMY_GAP = 6


@dataclass(frozen=True)
class StoreLeader:
    name: str
    element: str
    points: tuple
    endpoint: tuple
    sample: tuple
    color: str
    dot_color: str


def store_canvas(width=1000, height=1000):
    return Drawing(width, height=height, disc=False, background=STORE_BACKGROUND)


def store_face(art, diameter, x, y, snapshot=STORE_SNAPSHOT):
    face = face_drawing(snapshot)
    if snapshot.mode == "aod":
        g = layout(snapshot.size)
        art.circle("aod-disc", x + diameter / 2, y + diameter / 2,
                   diameter * g.disc_radius / g.size, FIXED_COLORS["black"])
    art.embed(face, diameter / snapshot.size, x, y)
    return face


def store_headline(art, value, px=76, *, x=None, y=132):
    art.text("store-headline", value, art.size / 2 if x is None else x, y, TIME, px,
             STORE_PALETTE["accent"], anchor="middle" if x is None else "start")


def store_caption(art, role, value, x, y, px, *, anchor="middle", tracking=0, ink="white"):
    art.text(role, value, x, y, SMALL, px, FIXED_COLORS[ink], anchor=anchor, tracking=tracking)


def store_cover_drawing():
    art = store_canvas(500, 500)
    store_face(art, 480, 10, 10)
    return art


def store_hero_drawing():
    art = store_canvas(1440, 720)
    store_face(art, 580, 88, 70)
    x = 748
    store_headline(art, "Wellface", 148, x=x, y=282)
    store_caption(art, "store-tagline", "Wellness at a glance", x, 354, 54, anchor="start")
    for i, line in enumerate((
        "Body Battery fills the well",
        "Always On that limits burn-in",
        "Press and hold a reading for details",
    )):
        y = 447 + i * 64
        art.circle("store-bullet", x + 5, y - 11, 5, STORE_PALETTE["accent"])
        store_caption(art, "store-callout", line, x + 28, y, 40, anchor="start")
    return art


def store_face_drawing():
    art = store_canvas()
    store_headline(art, "Wellness at a glance")
    store_face(art, 780, 110, 174)
    return art


def store_leader(art, label, side, element, local_point, color, *,
                 inset=247, tracking=0, detail=None, elbow=None, sample=None, dot_color=None):
    _, ratio, x, y = art.embedded[0]
    endpoint = x + ratio * local_point[0], y + ratio * local_point[1]
    left = side == "left"
    label_x = inset if left else art.size - inset
    anchor = "end" if left else "start"
    bend = None if elbow is None else (elbow[0], endpoint[1] - elbow[1])
    label_y = endpoint[1] if bend is None else bend[1]
    _, ink = measure(SMALL, label, 32, tracking)
    baseline = label_y - (ink.top + ink.bottom) / 2
    store_caption(art, "store-label", label, label_x, baseline, 32, anchor=anchor, tracking=tracking)
    if detail:
        _, detail_ink = measure(SMALL, detail, 24)
        store_caption(art, "store-detail", detail, label_x, baseline + ink.bottom + 8 - detail_ink.top,
                      24, anchor=anchor, ink="gray")

    start = label_x + (10 if left else -10), label_y
    points = (start,) if bend is None else (start, bend)
    dx, dy = (end - prior for end, prior in zip(endpoint, points[-1], strict=True))
    stop = STORE_DOT_RADIUS / math.hypot(dx, dy)
    points += ((endpoint[0] - dx * stop, endpoint[1] - dy * stop),)
    art.leaders.append(StoreLeader(label, element, points, endpoint,
                                   endpoint if sample is None else sample, color, dot_color or color))
    # The halo separates the line from face markings and leaves the dot center clear.
    art.polyline("store-leader-halo", points, STORE_LEADER_PEN + 2 * STORE_HALO, STORE_BACKGROUND)
    art.polyline("store-leader", points, STORE_LEADER_PEN, STORE_PALETTE["seconds"])
    art.circle("store-dot-halo", *endpoint, STORE_DOT_RADIUS, "none",
               STORE_DOT_PEN + 2 * STORE_HALO, STORE_BACKGROUND)
    art.circle("store-dot", *endpoint, STORE_DOT_RADIUS, "none", STORE_DOT_PEN, FIXED_COLORS["white"])


def store_diagram_top(art, diameter):
    headline = next(text for text in art.texts if text.role == "store-headline")
    return half_up((headline.bounds().bottom + art.height - diameter) / 2)


def shape_box(shape):
    xs, ys = zip(*shape.points)
    return Box(min(xs), min(ys), max(xs), max(ys)).expand(shape.radius)


def store_reading_parts(face, role):
    text_roles = ("weekday", "date") if role == "date" else (role,)
    icon_role = {"battery": "battery", "bb": "bb-bolt"}.get(role)
    return ([text for text in face.texts if text.role in text_roles],
            [shape for shape in face.shapes if shape.role == icon_role])


def store_reading_box(texts, icons):
    return union([text.bounds() for text in texts] + [shape_box(shape) for shape in icons])


def store_glyph_origins(text):
    advance, _ = measure(text.face, text.value, text.size, text.tracking)
    offset = {"start": 0, "middle": advance / 2, "end": advance}[text.anchor]
    x = text.x - offset
    cmap, glyphs, units = font_data(text.face)
    scale = text.size / units
    for index, character in enumerate(text.value):
        glyph = glyphs[cmap[ord(character)]]
        origin = x if text.xs is None else text.xs[index] - glyph.width * scale / 2
        yield glyph, glyphs, origin, scale
        x += glyph.width * scale + text.tracking


def store_text_sample(text, pixel_y, left, ratio, x, y):
    box = text.bounds().transform(ratio, x, y)
    first, last = math.floor(box.left), math.floor(box.right)
    pixels = range(first, last + 1) if left else range(last, first - 1, -1)
    glyphs = list(store_glyph_origins(text))
    for pixel_x in pixels:
        for glyph, glyph_set, start, scale in glyphs:
            # Start at the label side and leave the sample clear of the antialiased edge.
            svg_x = ((pixel_x + 0.5 - x) / ratio - start) / scale
            svg_y = (text.y - (pixel_y + 0.5 - y) / ratio) / scale
            if not -1 / scale <= svg_x <= glyph.width + 1 / scale:
                continue
            margin = 0.7 / (ratio * scale)
            for dx, dy in ((0, 0), (-margin, 0), (margin, 0), (0, -margin), (0, margin)):
                pen = PointInsidePen(glyph_set, (svg_x + dx, svg_y + dy))
                glyph.draw(pen)
                if not pen.getResult():
                    break
            else:
                return pixel_x + 0.5, pixel_y + 0.5
    raise ValueError(f"No interior sample on the {text.role} center line")


def store_reading_sample(embedded, role, dot_y, left):
    face, ratio, x, y = embedded
    pixel_y = math.floor(y + dot_y * ratio)
    if role == "battery" and left:
        # The left wall of the outline is the first stroke reached from this side.
        wall = face.rectangles["battery"][0]
        return (math.floor(x + float(wall.get("x")) * ratio) + 0.5, pixel_y + 0.5), wall.get("stroke")
    texts, _ = store_reading_parts(face, role)
    text = texts[0 if left else -1]
    return store_text_sample(text, pixel_y, left, ratio, x, y), text.paint


def store_reading_leader(art, label, side, role, **placement):
    face, ratio, _, _ = art.embedded[0]
    box = store_reading_box(*store_reading_parts(face, role))
    left = side == "left"
    clear = (STORE_DOT_OUTER_RADIUS + STORE_ANATOMY_GAP) / ratio
    dot = (box.left - clear if left else box.right + clear), (box.top + box.bottom) / 2
    sample, color = store_reading_sample(art.embedded[0], role, dot[1], left)
    dot_color = STORE_PALETTE["pool" if dot[1] >= face.clips["pool"][0] else "well"]
    store_leader(art, label, side, role, dot, color, sample=sample, dot_color=dot_color, **placement)


def store_anatomy_drawing():
    art = store_canvas()
    store_headline(art, "Every reading at a glance")
    diameter = 500
    face = store_face(art, diameter, 250, store_diagram_top(art, diameter))
    store_reading_leader(art, "Watch battery", "left", "battery")
    store_reading_leader(art, "Date", "right", "date", elbow=(714, 8))
    store_reading_leader(art, "Steps", "left", "steps", detail="toward today's goal")
    # Tighten the longest label to preserve the 40 px outer margin at 32 px.
    store_reading_leader(art, "Intensity minutes", "right", "im", tracking=-1.6, detail="this week")
    store_reading_leader(art, "Time", "left", "time")
    store_reading_leader(art, "Body Battery", "right", "bb")

    g = layout(face.size)
    for label, side, role, (cx, cy), ink, elbow in (
        ("Heart rate", "left", "hr-ring", g.hr_center, "track", 288),
        ("Stress", "right", "stress-ring", g.stress_center, "accent", 712),
    ):
        dot = cx + (-1 if side == "left" else 1) * g.bubble_ring_radius, cy
        # Approach the ring at an angle to keep the leader off the waterline.
        store_leader(art, label, side, role, dot, STORE_PALETTE[ink], elbow=(elbow, 26))
    return art


def store_comparison(headline, left, right, note):
    art = store_canvas()
    store_headline(art, headline)
    diameter = 450
    for x, (snapshot, caption) in zip((33, 517), (left, right), strict=True):
        store_face(art, diameter, x, 260, snapshot)
        store_caption(art, "store-caption", caption, x + diameter / 2, 790, 44)
    store_caption(art, "store-note", note, 500, 880, 36)
    return art


def store_always_on_drawing():
    aod = replace(STORE_SNAPSHOT, mode="aod", seconds=None)
    return store_comparison("Always On: time and date only", (STORE_SNAPSHOT, "Awake"),
                            (aod, "Always On"), "Dim ink, shifts one pixel a minute")


def store_press_and_hold_drawing():
    art = store_canvas()
    store_headline(art, "Hold a reading to open its details")
    diameter = 580
    face = store_face(art, diameter, 210, store_diagram_top(art, diameter))
    _, ratio, offset_x, offset_y = art.embedded[0]
    g = layout(face.size)
    art.circle("store-target-shade", offset_x + g.center * ratio, offset_y + g.center * ratio,
               g.disc_radius * ratio, FIXED_COLORS["black"], fill_opacity=0.5, id="store-target-shade")
    angles = {"Steps": 300, "Intensity minutes": 60, "Heart rate": 300, "Stress": 60, "Body Battery": 120}
    rings = targets(face.size)
    white = FIXED_COLORS["white"]
    for index, (name, (x, y, radius)) in enumerate(rings.items(), start=1):
        cx, cy, r = offset_x + x * ratio, offset_y + y * ratio, radius * ratio
        art.circle("store-target-fill", cx, cy, r, STORE_INKS["target-fill"],
                   fill_opacity=0.35, id=f"store-target-fill-{index}")
        art.circle(f"target-{name}", cx, cy, r, "none", STORE_TARGET_PEN, white)
    for name, (x, y, radius) in rings.items():
        left = name in ("Steps", "Heart rate")
        store_leader(art, name, "left" if left else "right", f"target-{name}",
                     polar(x, y, radius, angles[name]), white,
                     inset=226 if name in ("Steps", "Intensity minutes") else 200,
                     tracking=-1.6 if name == "Intensity minutes" else 0)
    return art


def store_states_drawing():
    frames = frame_catalog()
    warning = frames["416/mint/warn-red.svg"]
    goals = replace(frames["416/mint/goal-reached.svg"], bb=STORE_SNAPSHOT.bb, seconds=warning.seconds)
    return store_comparison("Colors warn you, goals light up", (warning, "Warnings"),
                            (goals, "Goals reached"), "Red: low battery, high stress, high heart rate")


def store_themes_drawing():
    art = store_canvas(1440, 360)
    for index, theme in enumerate(THEMES):
        center = (index + 0.5) * 240
        store_face(art, 204, center - 102, 46, replace(STORE_SNAPSHOT, theme=theme))
        store_caption(art, "store-caption", theme.title(), center, 310, 34)
    return art


STORE_ART = {
    "cover": (store_cover_drawing, "Store cover"),
    "hero": (store_hero_drawing, "Store hero"),
    "screen-1-face": (store_face_drawing, "Wellness at a glance"),
    "screen-2-anatomy": (store_anatomy_drawing, "Every reading at a glance"),
    "screen-3-always-on": (store_always_on_drawing, "Always On"),
    "screen-4-press-and-hold": (store_press_and_hold_drawing, "Press and hold"),
    "screen-5-states": (store_states_drawing, "Warning and goal states"),
}


def store_anchors(art):
    return {
        leader.name: {
            "dot": [math.floor(v) for v in leader.endpoint],
            "dot_color": leader.dot_color,
            "point": [math.floor(v) for v in leader.sample],
            "color": leader.color,
        }
        for leader in art.leaders
    }


def gallery():
    for path, snapshot in frame_catalog().items():
        yield path, face_drawing(snapshot)
    for name, (drawing, _) in STORE_ART.items():
        yield f"store/{name}.svg", drawing()
    yield "readme/themes.svg", store_themes_drawing()
    yield "targets.svg", targets_drawing()
    size = SIZES[-1]
    yield f"{size}/targets.svg", targets_drawing(size)


def time_spec(size):
    digit, colon = time_cells(size)
    return {
        "ink_box": {edge: float(number(value)) for edge, value in vars(time_ink_box(size)).items()},
        "digit_cell_width": digit,
        "colon_cell_width": colon,
        "seconds_ink_box": {
            edge: float(number(value)) for edge, value in vars(seconds_ink(size)).items()
        },
    }


def snap_spec(g, levels):
    result = {}
    for name, edge in (("E", g.bb_capsule_top), ("B", g.bb_capsule_bottom)):
        affected = {}
        for bb, y in enumerate(levels):
            rounded = pool_level(bb, g.size)
            if y != rounded and abs(rounded - edge) < g.waterline_pen / 2 + g.waterline_bubble_guard:
                affected.setdefault(y, []).append(bb)
        result[name] = {"edge_y": edge, "ranges": [
            {"bb": [values[0], values[-1]], "y": y} for y, values in affected.items()
        ]}
    return result


def theme_spec(theme):
    palette = theme_palette(theme)
    pool = palette["pool"]
    pool["contrast"] = {
        "accent": round(contrast_ratio(palette["accent"]["color"], pool["color"]), 4),
        "white": round(contrast_ratio(FIXED_COLORS["white"], pool["color"]), 4),
    }
    return palette


def rules(g):
    return {
        "thresholds": {
            "bb_red_end": g.bb_red_end,
            "bb_orange_end": g.bb_orange_end,
            "stress_thresholds": g.stress_thresholds,
            "battery_red_end": g.battery_red_end,
            "battery_orange_end": g.battery_orange_end,
        },
        "body_battery": "Body Battery leads. From 15 through 24, use an orange waterline and "
                        "an orange-outlined capsule. Through 14, use a solid red capsule with "
                        "black ink. Above 24, use the accent for the line and readout.",
        "stress": "Stress stays in its own bubble. Use an orange arc and icon at 51–75, "
                  "and a solid red bubble with black ink at 76–100.",
        "battery": "Red through 10 percent, orange from 11 through 20, gray above 20.",
        "goals": "Light floor(15 × value / goal) ticks up to 15. Use the accent for the icon at 15.",
        "heart_rate": "Use gray for zone 0.",
        "contrast": "Use black ink on solid warning fills. Lavender uses a lower well multiplier "
                    "to reach 10:1 for accent on the well. The pool requires at least 4.5:1 for "
                    "accent and 7:1 for white.",
        "contrast_exemptions": {
            "warning_red_fill": {
                "foreground": "ink", "background": "red",
                "reason": "The maintainer approved black on solid warning red outside the 10:1 rule.",
            },
        },
        "missing": {
            "bb": "Skip the pool and waterline. Draw a gray bolt and white dashes.",
            "stress": "Use an empty stress track, gray icon, and dashes.",
            "hr": "Empty heart rate track, gray icon, and dashes.",
            "steps_im": "Show dashes for missing values. Keep ticks unlit for missing values "
                        "or goals. Show only the number when a goal is missing.",
            "battery": "Draw an empty outline and two gray dashes.",
        },
        "aod_offset_index": "(hours × 60 + minutes) mod 32",
        "aod": "AOD shows only the whole filled time and date. AOD ink is accent multiplied by "
               "min(0.75, 0.38 / luma(accent)). Mean luminance over the screen disc must be "
               "at most 6% at 08:08 and 08:42 on all six themes at both sizes.",
        "pool": "Keep the pool below the whole time. Snap the rounded level in 2 px steps "
                "away from E or B to the nearest safe level on the side of the unrounded level. "
                "The pool edge follows the snapped level. Tint it with accent × 0.36, or × 0.30 for Volt.",
        "waterline": "Use flat, integer rectangles mirrored around the face centre. Body Battery "
                     "sets the level and warning colour. Draw pieces at least 24 px long at 416 px "
                     "and 21 px at 360 px. Through BB 14 the pool edge alone shows the level.",
        "bb_readout": "Keep the integer, mirror-symmetric capsule box under the bubbles in every state. "
                      "The shared top edge is E, and the bottom edge is B.",
        "draw_calls": "Counts are for the watch primitives. The static layer holds all unlit "
                      "ticks, the minute layer redraws lit ticks, and the second layer updates "
                      "seconds and heart rate. Clip counts include restoring the full clip. "
                      "Buffer copies are separate.",
    }


def spec():
    g = layout(MASTER_SIZE)
    loop_steps = 8 * g.aod_shift_radius
    layouts = {str(size): layout(size) for size in SIZES}
    levels = {size: [snapped_pool_level(bb, geometry) for bb in range(g.percent_max + 1)]
              for size, geometry in layouts.items()}
    return {
        "constants": {
            name: {
                **{str(size): sized(value, scales, size) for size in SIZES},
                "scales": scales,
                "comment": comment,
            }
            for name, (value, scales, comment) in CONSTANTS.items()
        },
        "themes": {theme.title(): theme_spec(theme) for theme in THEMES},
        "fixed_colors": FIXED_COLORS,
        "hr_zone_colors": dict(enumerate(ZONE_COLORS, start=1)),
        "pool": {
            "formula": "y = 2 * half_up((388 - BB * 1.12) / 2) at 416 px before snapping. "
                       "Scale the empty and full endpoints before interpolation at 360 px.",
            "levels": levels,
        },
        "snap": {size: snap_spec(geometry, levels[size]) for size, geometry in layouts.items()},
        "waterline": {
            "pen": g.waterline_pen,
            "edge_clearance": g.waterline_bubble_guard,
            "bubble_guard": g.waterline_bubble_guard,
            "gap_clearance": g.waterline_gap,
            "minimum_piece": {size: geometry.waterline_min_piece for size, geometry in layouts.items()},
            "l2": "Draw only the pool at BB ≤ 14.",
            "clearance_rule": "Line ends at a bubble break stay at least 6 px from the circle. "
                              "The line band stays at least 3 px from E and B. "
                              "A break around the capsule leaves 6 px on each side.",
        },
        "bb_readout": {
            size: {"center": geometry.bb_center, "capsule_box": vars(bb_readout_layout("24", geometry)[1])}
            for size, geometry in layouts.items()
        },
        "time_geometry": {str(size): time_spec(size) for size in SIZES},
        "fonts": {
            name: {
                "family": face[0],
                "weight": face[1],
                "file": FONT_FILES[face],
                "sizes": {str(size): getattr(layout(size), key) for size in SIZES},
                "glyphs": glyphs,
            }
            for name, (face, key, glyphs) in BITMAPS.items()
        },
        "targets": {
            str(size): {
                name: {"x": x, "y": y, "radius": radius}
                for name, (x, y, radius) in targets(size).items()
            }
            for size in SIZES
        },
        "aod_offsets": [aod_offset(minute) for minute in range(loop_steps)],
        "aod_luminance_metric": "mean gamma luma over the screen disc",
        "rules": rules(g),
        "draw_calls": {path: face_drawing(snapshot).call_totals()
                       for path, snapshot in frame_catalog().items()},
    }


CAPTIONS = {
    "normal": "Normal",
    "normal-noseconds": "Normal without seconds",
    "warn-orange": "Orange warning",
    "warn-red": "Red warning",
    "missing": "Missing data",
    "goal-reached": "Both goals reached",
    "widest": "Widest values",
    "aod": "AOD at 08:42",
    "aod-0808": "AOD at 08:08",
}


def caption(name):
    if name.startswith("bb-"):
        return f"Body Battery {name.split('-')[1]}"
    if name.startswith("stress-"):
        return f"Stress {name.split('-')[1]}"
    return CAPTIONS[name]


def frame_caption(name, snapshot):
    if snapshot.mode == "aod":
        return caption(name)
    time = snapshot.time
    if snapshot.seconds is not None:
        time += f":{snapshot.seconds:02d}"
    return " · ".join((
        caption(name), time, f"BB {snapshot.bb if snapshot.bb is not None else 'missing'}",
        f"stress {snapshot.stress if snapshot.stress is not None else 'missing'}",
        f"HR {snapshot.hr if snapshot.hr is not None else 'missing'}",
    ))


VIEWER_CSS = """
:root { color-scheme: dark; background: #101214; color: #ecedef; font: 16px/1.5 system-ui; }
body { max-width: 94rem; padding: 1.75rem; margin: auto; }
h1, h2, h3 { line-height: 1.2; }
section { margin-block: 2.5rem; }
.frames { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 15rem), 1fr)); gap: 1rem; }
figure { margin: 0; padding: 0.75rem; background: #191c1f; text-align: center; }
img { display: block; width: 100%; max-width: 500px; height: auto; margin: auto; }
figcaption { margin-top: 0.65rem; }
.table { overflow: auto; }
table { width: 100%; border-collapse: collapse; font-variant-numeric: tabular-nums; }
th, td { text-align: left; padding: 0.36rem 0.65rem; border-bottom: 1px solid #3b3e42; }
th { background: #202428; }
.swatch { display: inline-block; width: 0.8em; height: 0.8em; margin-right: 0.45em; }
"""


def table(headers, rows):
    head = "".join(f"<th scope=\"col\">{escape(str(value))}</th>" for value in headers)
    body = "\n".join("<tr>" + "".join(f"<td>{value}</td>" for value in row) + "</tr>" for row in rows)
    return (
        f'<div class="table"><table><thead><tr>{head}</tr></thead>'
        f"<tbody>\n{body}\n</tbody></table></div>"
    )


def spec_value(value):
    return escape(json.dumps(value, ensure_ascii=False).replace('"', ""))


def color_cell(color):
    return f'<span class="swatch" style="background:{color}"></span>{color}'


def spec_tables(data):
    titles = tuple(str(size) for size in SIZES)
    yield "<h3>Constants</h3>"
    yield table(
        ("Constant", *titles, "Scaling", "Reason"),
        ((escape(key.replace("_", " ")), *(spec_value(values[size]) for size in titles),
          "Scale" if values["scales"] else "Keep", escape(values["comment"]))
         for key, values in data["constants"].items()),
    )
    yield "<h3>Themes and derived colors</h3>"
    yield table(
        ("Theme", "Role", "Multiplier", "Color", "Accent contrast", "White contrast"),
        ((theme, role, f'{item["multiplier"]:.6f}', color_cell(item["color"]),
          *(f"{ratio:.2f}:1" for ratio in item["contrast"].values()))
         if "contrast" in item else (theme, role, f'{item["multiplier"]:.6f}',
                                     color_cell(item["color"]), "", "")
         for theme, roles in data["themes"].items() for role, item in roles.items()),
    )
    yield "<h3>Fixed colors</h3>"
    yield table(
        ("Role", "Color"),
        [(name, color_cell(color)) for name, color in data["fixed_colors"].items()]
        + [(f"HR zone {zone}", color_cell(color)) for zone, color in data["hr_zone_colors"].items()],
    )
    yield "<h3>Time geometry</h3>"
    yield table(
        ("Size", "Ink box (left, top, right, bottom)", "Digit cell", "Colon cell"),
        (
            (size, spec_value(list(geometry["ink_box"].values())),
             number(geometry["digit_cell_width"]), number(geometry["colon_cell_width"]))
            for size, geometry in data["time_geometry"].items()
        ),
    )
    yield "<details><summary>Body Battery pool and waterline</summary>"
    yield f'<p>{escape(data["pool"]["formula"])}</p>'
    yield f'<p>{escape(data["waterline"]["clearance_rule"])} {escape(data["waterline"]["l2"])}</p>'
    yield table(
        ("Size", "Readout centre", "Capsule (left, top, right, bottom)", "Minimum line piece"),
        ((size, spec_value(item["center"]), spec_value(list(item["capsule_box"].values())),
          data["waterline"]["minimum_piece"][size]) for size, item in data["bb_readout"].items()),
    )
    yield table(
        ("Size", "Edge", "Edge y", "BB range", "Snapped y"),
        ((size, name, edge["edge_y"], spec_value(entry["bb"]), entry["y"])
         for size, edges in data["snap"].items() for name, edge in edges.items()
         for entry in edge["ranges"]),
    )
    yield table(
        ("BB", *titles),
        ((bb, *levels) for bb, levels in enumerate(
            zip(*(data["pool"]["levels"][size] for size in titles), strict=True)
        )),
    )
    yield "</details>"
    yield "<h3>Bitmap fonts</h3>"
    yield table(
        ("Bitmap", "Family", "Weight", *titles, "Glyphs"),
        ((escape(name), escape(item["family"]), item["weight"],
          *(item["sizes"][size] for size in titles), escape(" ".join(item["glyphs"])))
         for name, item in data["fonts"].items()),
    )
    yield "<h3>Long-press targets</h3>"
    yield table(
        ("Size", "Target", "X", "Y", "Radius", "Diameter"),
        ((size, escape(name), item["x"], item["y"], item["radius"], 2 * item["radius"])
         for size, entries in data["targets"].items() for name, item in entries.items()),
    )
    yield "<details><summary>AOD offsets</summary>"
    yield table(("Minute", "X", "Y"),
                ((minute, x, y) for minute, (x, y) in enumerate(data["aod_offsets"])))
    yield "</details>"


def viewer(data):
    sections = {
        "States": [],
        "Themes": [],
        "AOD": [],
        "360 px": [],
        "Store art": [(f"store/{name}.svg", caption) for name, (_, caption) in STORE_ART.items()],
        "README": [("readme/themes.svg", "Sideload builds: six themes (hard-coded per build)")],
        "Long-press targets": [
            ("targets.svg", "416 px Mint with all five long-press targets"),
            (f"{SIZES[-1]}/targets.svg", "360 px Mint with all five long-press targets"),
        ],
    }
    for path, snapshot in frame_catalog().items():
        name = Path(path).stem
        label = frame_caption(name, snapshot)
        if snapshot.size != MASTER_SIZE:
            section = "360 px"
        elif snapshot.mode == "aod":
            section = "AOD"
            label = f"{snapshot.theme.title()} · {label}"
        elif name in ("normal", "warn-orange", "warn-red"):
            sections["Themes"].append((path, f"{snapshot.theme.title()} · {label}"))
            if snapshot.theme != DEFAULT_THEME:
                continue
            section = "States"
        else:
            section = "States"
        sections[section].append((path, label))

    page = [
        '<!doctype html>\n<html lang="en"><head><meta charset="utf-8">',
        '<meta name="viewport" content="width=device-width, initial-scale=1">',
        f"<title>Wellface 2 · Waterline</title><style>{VIEWER_CSS}</style></head>",
        "<body><h1>Wellface 2 · Waterline</h1>",
    ]
    for heading, frames in sections.items():
        page.append(f'<section><h2>{heading}</h2><div class="frames">')
        for path, label in frames:
            label = escape(label, quote=True)
            page.append(
                f'<figure><img src="{escape(path, quote=True)}" alt="{label}">'
                f"<figcaption>{label}</figcaption></figure>"
            )
        page.append("</div></section>")
    page += ["<section><h2>Design spec</h2>", *spec_tables(data), "</section></body></html>"]
    return "\n".join(page) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=OUT, help="Output directory")
    args = parser.parse_args()

    if args.out.absolute() == OUT and OUT.exists():
        shutil.rmtree(OUT)
    count = 0
    # The exporter checks the corners of every capture against this colour.
    anchors = {"background": STORE_BACKGROUND}
    for path, art in gallery():
        file = args.out / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(art.svg(), encoding="utf-8")
        count += 1
        if art.leaders:
            anchors[Path(path).stem] = store_anchors(art)
    (args.out / "store/anchors.json").write_text(json.dumps(anchors, indent=2) + "\n", encoding="utf-8")
    data = spec()
    (args.out / "spec.json").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    (args.out / "index.html").write_text(viewer(data), encoding="utf-8")
    try:
        destination = args.out.resolve().relative_to(HERE.parents[1])
    except ValueError:
        destination = args.out
    print(f"Wrote {count} SVGs, store/anchors.json, spec.json, and index.html to {destination}")


if __name__ == "__main__":
    main()

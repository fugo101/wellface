"""Check the generated Waterline design and measure AOD ink coverage."""

import argparse
import base64
import json
import math
import re
import sys
from dataclasses import replace
from decimal import ROUND_HALF_UP, Decimal, localcontext
from functools import cache
from io import BytesIO
from itertools import combinations, pairwise
from pathlib import Path
from xml.etree import ElementTree as ET

from fontTools.ttLib import TTFont
from PIL import Image, ImageChops, ImageDraw, ImageFont

sys.dont_write_bytecode = True
import generate as design  # noqa: E402

EPSILON = 0.00001
BANNED_TAGS = {"linearGradient", "radialGradient", "filter", "mask", "image", "foreignObject", "script"}
OPACITY_ATTRIBUTES = {"opacity", "fill-opacity", "stroke-opacity"}
SHAPE_TAGS = {"circle", "ellipse", "line", "path", "polygon", "polyline", "rect"}
SVG = "{http://www.w3.org/2000/svg}"
WATERLINE_PEN = 3
EDGE_CLEARANCE = 3
BUBBLE_GUARD = 3
GAP_CLEARANCE = 6
MINIMUM_WATERLINE_PIECE = {416: 24, 360: 21}
CAPSULE_BOXES = {416: (166, 336, 250, 380), 360: (143, 291, 217, 329)}
POOL_ENDPOINTS = {416: (388, 276), 360: (336, 239)}
POOL_SNAPS = {
    416: {"E": ((42, 46, 342), (47, 50, 330)), "B": ((3, 7, 386), (8, 11, 374))},
    360: {"E": ((43, 46, 296), (47, 50, 286)), "B": ((4, 7, 334), (8, 11, 324))},
}
PRIMARY_INK_CONTRAST = 10
WARNING_RED_FILL_EXEMPTION = "warning_red_fill"
AOD_TIMES = ("08:08", "08:42")
AWAKE_CALL_LIMITS = {"static": 33, "minute": 70, "second": 8}
EMBEDDED_FONT = re.compile(
    r'@font-face\{font-family:"([^"]+)";font-weight:(\d+);'
    r'src:url\(data:font/woff;base64,([A-Za-z0-9+/=]+)\) format\("woff"\)\}'
)


class Checks:
    def __init__(self):
        self.errors = []

    def require(self, condition, context, message):
        if not condition:
            self.errors.append(f"{context}: {message}")


def tag_name(element):
    return element.tag.rsplit("}", maxsplit=1)[-1]


def visible_nodes(root):
    for element in root:
        if tag_name(element) != "defs":
            yield element
            yield from visible_nodes(element)


@cache
def woff_cmap(payload):
    with TTFont(BytesIO(base64.b64decode(payload, validate=True))) as font:
        return font.flavor, set(font.getBestCmap())


def check_embedded_fonts(check, path, root, styles):
    check.require(styles == [design.font_css(root)], path, "Incorrect embedded font style")
    drawn = design.embedded_fonts(root)
    embedded = {}
    for family, weight, payload in EMBEDDED_FONT.findall(" ".join(styles)):
        face = family, int(weight)
        check.require(face in design.FONT_FILES, path, f"Unexpected embedded font {face}")
        if face in drawn:
            flavor, cmap = woff_cmap(payload)
            check.require(flavor == "woff" and cmap == set(map(ord, drawn[face])), path,
                          f"{family} must embed a WOFF subset of the drawn glyphs")
        check.require(face not in embedded, path, f"{family} {weight} is embedded twice")
        embedded[face] = payload
    check.require(embedded.keys() == drawn.keys(), path, "Missing or unused font faces")


def check_svg(check, path, svg, art, allowed_colors):
    check.require(not any(token in svg.lower() for token in ("https:", "http:", "@import")),
                  path, "External URL or font import in SVG")
    try:
        root = ET.fromstring(svg)
    except ET.ParseError as error:
        check.require(False, path, f"Invalid SVG: {error}")
        return

    size, height = str(art.size), str(art.height)
    check.require(root.tag == f"{SVG}svg", path, "Missing the SVG root")
    check.require(root.get("width") == size and root.get("height") == height
                  and root.get("viewBox") == f"0 0 {size} {height}", path, "Incorrect canvas size")
    check.require(
        len(root) > 0 and root[0].tag == f"{SVG}rect" and root[0].attrib == {
            "width": size, "height": height, "fill": design.FIXED_COLORS["black"],
        },
        path, "First element must be the full black background",
    )

    families = set()
    styles = []
    for element in root.iter():
        tag = tag_name(element)
        check.require(tag not in BANNED_TAGS, path, f"Forbidden <{tag}> element")
        check.require("filter" not in element.attrib, path, "Forbidden filter attribute")
        if tag == "style":
            styles.append(element.text)
        if tag == "clipPath":
            check.require([tag_name(child) for child in element] == ["rect"], path,
                          "A clip path must contain exactly one rectangle")
        check.require(not OPACITY_ATTRIBUTES & element.attrib.keys(), path,
                      "Opacity attributes are forbidden")
        if "font-family" in element.attrib:
            families.add(element.get("font-family"))
        check.require(element.get("font-weight") != "700", path, "Weight 700 is forbidden")
        for attribute in ("fill", "stroke"):
            value = element.get(attribute)
            if value and value != "none":
                check.require(value in allowed_colors, path, f"Undocumented {attribute} {value}")

    check_embedded_fonts(check, path, root, styles)
    allowed_families = {font[0] for font in design.FONT_FILES}
    check.require(families <= allowed_families and len(families) <= 2, path,
                  f"Unexpected font families {sorted(families)}")

    nodes = list(visible_nodes(root))
    shapes, ink, text_count = geometry(art)
    check.require(sum(tag_name(node) in SHAPE_TAGS for node in nodes) == len(shapes) + 1,
                  path, "Some visible shapes are missing geometry checks")
    check.require(sum(tag_name(node) == "text" for node in nodes) == text_count,
                  path, "Some visible text runs are missing font measurements")
    ids = [element.get("id") for element in root.iter() if "id" in element.attrib]
    check.require(len(ids) == len(set(ids)), path, "Clip or shape IDs are duplicated")
    check_geometry(check, path, art, shapes, ink)


def geometry(art, ratio=1, x=0, y=0):
    shapes = [shape.transform(ratio, x, y) for shape in art.shapes]
    labels = []
    text_count = len(art.texts)
    for text in art.texts:
        box = text.bounds()
        if box is not None:
            labels.append((text.role, box.transform(ratio, x, y)))
    for child, child_ratio, child_x, child_y in art.embedded:
        extra_shapes, extra_labels, extra_count = geometry(
            child, ratio * child_ratio, x + ratio * child_x, y + ratio * child_y
        )
        shapes.extend(extra_shapes)
        labels.extend(extra_labels)
        text_count += extra_count
    return shapes, labels, text_count


def in_disc(points, margin, x, y, radius):
    return all(math.hypot(px - x, py - y) + margin <= radius + EPSILON
               for px, py in points)


def inside(box, outer):
    return (
        box.left >= outer.left - EPSILON and box.top >= outer.top - EPSILON
        and box.right <= outer.right + EPSILON and box.bottom <= outer.bottom + EPSILON
    )


def overlaps(a, b):
    return (
        min(a.right, b.right) - max(a.left, b.left) > EPSILON
        and min(a.bottom, b.bottom) - max(a.top, b.top) > EPSILON
    )


def check_geometry(check, path, art, shapes, labels):
    center = art.size / 2
    canvas = design.Box(0, 0, art.size, art.height)

    def fits(points, margin):
        if art.disc:
            return in_disc(points, margin, center, center, center)
        return all(margin <= x <= art.size - margin and margin <= y <= art.height - margin
                   for x, y in points)

    for shape in shapes:
        check.require(fits(shape.points, shape.radius), path,
                      f"{shape.role} extends outside the drawing area")
    for role, box in labels:
        check.require(inside(box, canvas) and fits(box.corners(), 0), path,
                      f"{role} ink extends outside the drawing area")
    for (role_a, a), (role_b, b) in combinations(labels, 2):
        check.require(not overlaps(a, b), path, f"{role_a} text overlaps {role_b} text")


def check_widest(check, path, art):
    g = design.layout(art.size)
    shapes, labels, _ = geometry(art)
    target_by_role = {
        "hr": (*g.hr_center, g.bubble_ring_radius - g.bubble_ring_pen / 2),
        "stress": (*g.stress_center, g.stress_fill_radius),
        "bb": (*g.bb_center, design.target_radius(g)),
    }

    date = design.union([box for role, box in labels if role in ("weekday", "date")])
    battery_top = min(box.top for role, box in labels if role == "battery")
    check.require(date.right - date.left <= g.date_width_limit + EPSILON, path,
                  "Date exceeds its width limit")
    goal_top = min(box.top for role, box in labels if role in ("steps", "im"))
    goal_bottom = max(box.bottom for role, box in labels if role in ("steps", "im"))
    time_box = design.time_ink_box(g.size)
    for role, box in labels:
        if role == "time":
            check.require(inside(box, time_box), path, f"{role} exceeds the measured time box")
        elif role in target_by_role:
            check.require(in_disc(box.corners(), 0, *target_by_role[role]), path,
                          f"{role} exceeds its readout bounds")
        elif role == "battery":
            check.require(box.bottom < date.top and battery_top > 0, path,
                          "Battery text crosses the date row")
        elif role in ("steps", "im"):
            x0, x1 = (0, g.center) if role == "steps" else (g.center, g.size)
            sky = design.Box(x0, date.bottom, x1, time_box.top)
            check.require(inside(box, sky) and date.bottom < goal_top and goal_bottom < time_box.top,
                          path, f"{role} exceeds its goal row")
            check.require(in_disc(box.corners(), 0, g.center, g.center, g.well_radius),
                          path, f"{role} goal text extends past the well")
        elif role == "seconds":
            check.require(box.left > time_box.right, path, "Seconds enter the time box")
            check.require(in_disc(box.corners(), 0, g.center, g.center, g.well_radius),
                          path, "Seconds extend past the well")

    for shape in shapes:
        if shape.role in ("steps-icon", "im-icon", "bb-bolt", "stress-icon"):
            if shape.role == "bb-bolt":
                disc = target_by_role["bb"]
            elif shape.role == "stress-icon":
                disc = target_by_role["stress"]
            else:
                disc = g.center, g.center, g.well_radius
            check.require(in_disc(shape.points, shape.radius, *disc), path,
                          f"{shape.role} exceeds its available bounds")


def check_waterline_piece(check, context, g, box, y, capsule, spans):
    check.require(all(type(value) is int for value in vars(box).values()), context,
                  f"Waterline rectangle {box} must use integer coordinates")
    check.require(box.top == y - 1 and box.bottom - box.top == WATERLINE_PEN, context,
                  "Waterline rectangle has the wrong height or position")
    check.require(all(max(box.top - edge, edge - box.bottom) >= EDGE_CLEARANCE
                      for edge in (capsule.top, capsule.bottom)), context,
                  "Waterline rectangle must stay 3 px clear of E and B")
    minimum = MINIMUM_WATERLINE_PIECE[g.size]
    check.require(box.right - box.left >= minimum, context,
                  f"Waterline piece is {box.right - box.left} px, below the {minimum} px minimum")
    check.require((2 * g.center - box.right, 2 * g.center - box.left) in spans, context,
                  "Waterline piece needs a mirrored partner")
    check.require(in_disc(box.corners(), 0, g.center, g.center, g.well_radius), context,
                  "Waterline piece extends outside the well")
    if box.bottom >= capsule.top and box.top <= capsule.bottom:
        check.require(max(capsule.left - box.right, box.left - capsule.right) >= GAP_CLEARANCE,
                      context, "Waterline break must clear the capsule by 6 px")
    for cx, cy in (g.hr_center, g.stress_center):
        dy = max(box.top - cy, cy - box.bottom, 0)
        if dy <= g.bubble_radius + BUBBLE_GUARD:
            dx = max(box.left - cx, cx - box.right, 0)
            clearance = math.hypot(dx, dy) - g.bubble_radius
            check.require(clearance >= GAP_CLEARANCE, context,
                          f"Line end at a bubble break clears the circle by {clearance:.2f} px, below 6 px")


def check_pool(check, spec):
    level_cases = piece_cases = corner_cases = 0
    for size in design.SIZES:
        g = design.layout(size)
        context = f"{size} px pool"
        key = str(size)
        waterline = spec["waterline"]
        for field, value in (("pen", WATERLINE_PEN), ("edge_clearance", EDGE_CLEARANCE),
                             ("bubble_guard", BUBBLE_GUARD), ("gap_clearance", GAP_CLEARANCE)):
            check.require(waterline[field] == value, context, f"Expected {field} of {value} px")
        minimum = MINIMUM_WATERLINE_PIECE[size]
        check.require(waterline["minimum_piece"][key] == minimum, context,
                      f"Expected {minimum} px minimum waterline piece")
        expected_capsule = design.Box(*CAPSULE_BOXES[size])
        edges = {"E": expected_capsule.top, "B": expected_capsule.bottom}
        check.require(edges["E"] == g.hr_center[1] + g.bubble_radius
                      == g.stress_center[1] + g.bubble_radius, context,
                      "Capsule edge E must meet the bottom of the bubble row")
        expected_readout = g.center, (edges["E"] + edges["B"]) / 2
        check.require(g.bb_center == expected_readout and spec["bb_readout"][key] == {
            "center": expected_readout, "capsule_box": vars(expected_capsule),
        }, context, "Incorrect Body Battery readout geometry")

        expected_snaps = {}
        snapped = {}
        for edge, ranges in POOL_SNAPS[size].items():
            expected_snaps[edge] = {"edge_y": edges[edge], "ranges": [
                {"bb": [start, end], "y": y} for start, end, y in ranges
            ]}
            for start, end, y in ranges:
                snapped.update(dict.fromkeys(range(start, end + 1), y))
        check.require(spec["snap"][key] == expected_snaps, context, "Incorrect E/B snap ranges")

        levels = spec["pool"]["levels"][key]
        check.require(len(levels) == 101, context, "Expected BB 0 through 100")
        empty, full = POOL_ENDPOINTS[size]
        previous = size
        for bb in range(101):
            case = f"{context}, BB {bb}"
            raw = Decimal(empty) - Decimal(bb) * (empty - full) / 100
            rounded = 2 * int((raw / 2).to_integral_value(rounding=ROUND_HALF_UP))
            y = design.snapped_pool_level(bb, g)
            check.require(design.pool_level(bb, size) == rounded and y == snapped.get(bb, rounded),
                          case, f"Incorrect rounded or snapped level at y {y}")
            check.require(y % 2 == 0 and y <= previous, case, "Pool levels must rise in even steps")
            previous = y
            check.require(all(abs(y - edge) - WATERLINE_PEN / 2 >= EDGE_CLEARANCE
                              for edge in edges.values()), case, "Pool band must stay 3 px clear of E and B")
            check.require(bb < len(levels) and levels[bb] == y, case, "Wrong spec table level")
            check.require(y > design.time_ink_box(size).bottom, case, "Pool extends into the time")

            _, capsule = design.bb_readout_layout(str(bb), g)
            check.require(all(type(value) is int for value in vars(capsule).values())
                          and capsule.left + capsule.right == 2 * g.center
                          and capsule == expected_capsule, case,
                          "Capsule box must be integer and mirror-symmetric")
            if bb <= 24:
                check.require(in_disc(capsule.corners(), 4, g.center, g.center, g.well_radius), case,
                              "Capsule corners must stay at least 4 px inside the well")
                corner_cases += 1

            art = design.face_drawing(design.Snapshot(size=size, bb=bb))
            check.require(art.clips == {"pool": (y, size)}, case, "Pool clip disagrees with the snapped level")
            boxes = [design.Box(*piece.points[0], *piece.points[-1])
                     for piece in art.shapes if piece.role == "waterline"]
            if bb <= 14:
                check.require(not boxes, case, "BB L2 must have no waterline")
            spans = {(box.left, box.right) for box in boxes}
            for box in boxes:
                check_waterline_piece(check, case, g, box, y, capsule, spans)
            check_bb_readout(check, case, art, bb)
            level_cases += 1
            piece_cases += len(boxes)

        missing = design.face_drawing(design.Snapshot(size=size, bb=None))
        check.require(design.snapped_pool_level(None, g) is None and not missing.clips
                      and not any(shape.role in ("pool", "waterline") for shape in missing.shapes),
                      context, "Missing BB must have no pool or waterline")
        check_bb_readout(check, f"{context}, missing BB", missing, None)
    return level_cases, piece_cases, corner_cases


def check_targets(check, spec):
    group_parts = {
        "Steps": ("steps", "steps-icon"),
        "Intensity minutes": ("im", "im-icon"),
        "Heart rate": ("hr", "hr-icon"),
        "Stress": ("stress", "stress-icon"),
        "Body Battery": ("bb", "bb-bolt"),
    }
    frames = design.frame_catalog()
    for size in design.SIZES:
        g = design.layout(size)
        entries = spec["targets"][str(size)]
        context = f"{size} px long-press targets"
        check.require(len(entries) == 5, context, "Expected five targets")
        scaled_readout = int((Decimal(32) * size / 416).quantize(Decimal(1), ROUND_HALF_UP))
        minimum = 2 * (scaled_readout + 12)
        art = design.face_drawing(frames[f"{size}/{design.DEFAULT_THEME}/widest.svg"])
        shapes, labels, _ = geometry(art)
        for name, target in entries.items():
            radius = target["radius"]
            check.require(radius * 2 >= minimum, context, f"{name} is under {minimum} px wide")
            check.require(in_disc(((target["x"], target["y"]),), radius, g.center, g.center,
                                  g.well_radius), context, f"{name} extends past the well")
            text_part, icon_part = group_parts[name]
            boxes = [box for role, box in labels if role == text_part]
            for shape in shapes:
                if shape.role == icon_part:
                    px, py = zip(*shape.points)
                    boxes.append(design.Box(min(px), min(py), max(px), max(py)).expand(shape.radius))
            ink = design.union(boxes)
            center = ((ink.left + ink.right) / 2, (ink.top + ink.bottom) / 2)
            check.require(in_disc((center,), 0, target["x"], target["y"], radius), context,
                          f"{name} misses its widest readout center")
        for (label_a, a), (label_b, b) in combinations(entries.items(), 2):
            distance = math.hypot(a["x"] - b["x"], a["y"] - b["y"])
            check.require(distance >= a["radius"] + b["radius"], context,
                          f"{label_a} overlaps {label_b}")
        sheet = design.targets_drawing(size)
        _, labels, _ = geometry(sheet)
        legend = [box for role, box in labels if role == "target-legend"]
        check.require(len(legend) == 5 and all(box.top >= size for box in legend), context,
                      "The legend must have five entries below the face disc")


def check_palettes(check, spec):
    g = design.layout(design.MASTER_SIZE)
    exemptions = spec["rules"]["contrast_exemptions"]
    warning_red = exemptions.get(WARNING_RED_FILL_EXEMPTION, {})
    approved = (warning_red.get("foreground"), warning_red.get("background")) == ("ink", "red")
    check.require(approved and set(exemptions) == {WARNING_RED_FILL_EXEMPTION}
                  and bool(warning_red.get("reason")), "Contrast", "Missing or expanded warning-red exemption")
    for name, colors in spec["themes"].items():
        channels = bytes.fromhex(design.THEMES[name.lower()][1:])
        with localcontext() as ctx:
            ctx.prec = 40
            luma = sum(c * Decimal(w) for c, w in zip(channels, ("0.2126", "0.7152", "0.0722"))) / 255
            factors = {
                **{use: Decimal(str(factor)) for use, factor in design.MULTIPLIERS.items()},
                "well": Decimal(str(design.WELL_MULTIPLIER_OVERRIDES.get(
                    name.lower(), design.MULTIPLIERS["well"]
                ))),
                "pool": Decimal("0.30" if name == "Volt" else "0.36"),
                "aod": min(Decimal(str(g.aod_max_multiplier)), Decimal(str(g.aod_ink_luma)) / luma),
            }
            check.require(colors.keys() == factors.keys(), name, "Incorrect themed color roles")
            for use, factor in factors.items():
                expected = "#" + "".join(
                    f"{int((c * factor).quantize(Decimal(1), ROUND_HALF_UP)):02X}" for c in channels
                )
                check.require(colors[use]["color"] == expected, name, f"Incorrect {use} color")
                check.require(math.isclose(colors[use]["multiplier"], float(factor)),
                              name, f"Incorrect {use} multiplier")
        paint = {use: item["color"] for use, item in colors.items()} | spec["fixed_colors"]
        pairs = (
            ("ink", "accent", PRIMARY_INK_CONTRAST), ("ink", "orange", 4.5),
            ("ink", "red", PRIMARY_INK_CONTRAST), ("accent", "well", PRIMARY_INK_CONTRAST),
            ("seconds", "well", 4.5), ("track", "background", 2.5), ("track", "well", 3),
            ("accent", "track", 2.8), ("accent", "pool", 4.5), ("white", "pool", 7),
        )
        for foreground, background, minimum in pairs:
            if approved and (foreground, background) == ("ink", "red"):
                continue
            ratio = contrast(paint[foreground], paint[background])
            check.require(ratio >= minimum, name,
                          f"{foreground} on {background} is {ratio:.3f}:1, below {minimum}:1")
            if background == "pool":
                check.require(colors["pool"]["contrast"][foreground] == round(ratio, 4), name,
                              f"Wrong documented {foreground}-on-pool contrast")


def contrast(a, b):
    def luminance(color):
        channels = [c / 255 for c in bytes.fromhex(color[1:])]
        linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055)**2.4 for c in channels]
        return sum(c * w for c, w in zip(linear, (0.2126, 0.7152, 0.0722)))

    low, high = sorted((luminance(a), luminance(b)))
    return (high + 0.05) / (low + 0.05)


def check_aod(check, spec):
    offsets = [tuple(offset) for offset in spec["aod_offsets"]]
    context = "AOD"
    check.require(len(offsets) == len(set(offsets)) == 32, context, "Expected 32 distinct offsets")
    for minute, (a, b) in enumerate(pairwise([*offsets, offsets[0]])):
        check.require(a == design.aod_offset(minute) == design.aod_offset(minute + 32),
                      context, "The offset table disagrees with the loop")
        check.require(max(map(abs, a)) <= 4 and abs(a[0] - b[0]) + abs(a[1] - b[1]) == 1,
                      context, "AOD must move one pixel on one axis within ±4 px")
    for axis in zip(*offsets, strict=True):
        cyclic = (*axis, *axis[:2])
        check.require(all(not a == b == c for a, b, c in zip(cyclic, cyclic[1:], cyclic[2:])),
                      context, "An AOD coordinate is held for three minutes")
        check.require(axis.count(-4) <= 2 and axis.count(4) <= 2, context,
                      "An AOD extreme is visited more than twice")

    cases = 0
    for size in design.SIZES:
        g = design.layout(size)
        for theme, palette in spec["themes"].items():
            for time in AOD_TIMES:
                case = f"{size} px {theme} AOD {time}"
                snapshot = design.Snapshot(time=time, theme=theme.lower(), mode="aod", size=size)
                art = design.face_drawing(snapshot)
                alt = design.face_drawing(design.Snapshot(time=time, theme=theme.lower(), mode="aod",
                                                         size=size, bb=None, hr=None, stress=100))
                hours, minutes = map(int, time.split(":"))
                dx, dy = design.aod_offset(hours * 60 + minutes)
                check.require(not art.clips and not art.shapes and art.texts == alt.texts
                              and not alt.shapes and not alt.clips, case,
                              "AOD must contain only time and date regardless of readiness")
                check.require([text.role for text in art.texts] == ["time", "weekday", "date"], case,
                              "Expected one whole time and two date runs")
                for text in art.texts:
                    check.require(text.paint == palette["aod"]["color"], case, "Wrong AOD ink")
                    if text.role == "time":
                        check.require(text.xs == tuple(x + dx for x in design.time_positions(size))
                                      and text.y == g.time_baseline + dy, case, "Wrong time offset")
                    else:
                        check.require(text.y == g.date_baseline + dy, case, "Wrong date offset")
                date = design.Drawing(size)
                design.draw_date(date, snapshot, g, {"aod": palette["aod"]["color"]})
                check.require([text.x for text in art.texts[1:]] == [text.x + dx for text in date.texts],
                              case, "Wrong horizontal date offset")
                check_draw_counts(check, case, snapshot, art)
                cases += 1
    return cases


@cache
def raster_font(face, size):
    return ImageFont.truetype(str(design.FONTS / design.FONT_FILES[face]), size)


@cache
def screen_disc(size):
    center = size / 2
    pixels = bytes(
        255 if (x + 0.5 - center)**2 + (y + 0.5 - center)**2 <= center**2 else 0
        for y in range(size) for x in range(size)
    )
    return Image.frombytes("L", (size, size), pixels), pixels.count(255)


def raster_text(text, size):
    mask = Image.new("L", (size, size))
    painter = ImageDraw.Draw(mask)
    font = raster_font(text.face, text.size)
    if text.xs is not None:
        for ch, x in zip(text.value, text.xs, strict=True):
            painter.text((x, text.y), ch, font=font, fill=255, anchor="ms")
    elif text.anchor == "middle":
        painter.text((text.x, text.y), text.value, font=font, fill=255, anchor="ms")
    else:
        x = text.x
        for ch in text.value:
            painter.text((x, text.y), ch, font=font, fill=255, anchor="ls")
            x += design.glyph_metrics(text.face, ch, text.size)[0] + text.tracking
    return mask


def aod_coverage(snapshot):
    art = design.face_drawing(snapshot)
    mask = Image.new("L", (snapshot.size, snapshot.size))
    for text in art.texts:
        mask = ImageChops.lighter(mask, raster_text(text, snapshot.size))
    disc, pixels = screen_disc(snapshot.size)
    visible = ImageChops.multiply(mask, disc)
    return sum(ink * count for ink, count in enumerate(visible.histogram())) / (255 * pixels)


def check_aod_luminance(check, spec):
    measurements = {}
    for size in design.SIZES:
        g = design.layout(size)
        coverage = {time: aod_coverage(design.Snapshot(time=time, size=size, mode="aod"))
                    for time in AOD_TIMES}
        for theme, colors in spec["themes"].items():
            channels = bytes.fromhex(colors["aod"]["color"][1:])
            luma = sum(c * weight for c, weight in zip(channels, g.luma_weights)) / 255
            for time in AOD_TIMES:
                mean = coverage[time] * luma
                measurements[size, theme, time] = mean
                check.require(mean <= 0.06, f"{size} px {theme} {time}",
                              f"AOD over the screen disc is {mean:.2%}, above 6.0%")
    return measurements


def check_awake(check):
    for size in design.SIZES:
        snapshot = design.Snapshot(size=size)
        standard = design.face_drawing(snapshot)
        no_seconds = design.face_drawing(design.Snapshot(size=size, seconds=None))
        context = f"{size} px awake"
        check.require(standard.shapes == no_seconds.shapes, context, "Hiding seconds moves shapes")
        check.require(
            [text for text in standard.texts if text.role != "seconds"] == no_seconds.texts,
            context, "Hiding seconds moves other text",
        )
        no_goals = design.face_drawing(design.Snapshot(size=size, steps_goal=None, im_goal=None))
        check.require(
            {"steps", "im"} <= {text.role for text in no_goals.texts}
            and not {"steps-icon", "im-icon"} & {shape.role for shape in no_goals.shapes},
            context, "Missing goals should show only the numbers",
        )


def check_draw_counts(check, context, snapshot, art):
    aod = snapshot.mode == "aod"
    counts = art.call_totals()
    totals = {tier: calls["total"] for tier, calls in counts.items()}
    roles = [text.role for text in art.texts]
    check.require(roles.count("time") == 1, context, "Time requires one whole draw")
    check.require(roles.count("seconds") == int(not aod and snapshot.seconds is not None),
                  context, "Seconds require one draw when shown")
    check.require(roles.count("bb") == int(not aod), context, "Body Battery requires one awake draw")
    if aod:
        check.require(totals == {"static": 1, "minute": 3, "second": 0}, context,
                      "Wrong AOD draw call totals")
    else:
        check.require(totals["static"] == AWAKE_CALL_LIMITS["static"], context, "Wrong static call count")
        for tier in ("minute", "second"):
            limit = AWAKE_CALL_LIMITS[tier]
            check.require(totals[tier] <= limit, context, f"{tier.title()} tier exceeds {limit} calls")
        check.require(counts["minute"].get("setClip", 0) == (0 if snapshot.bb is None else 2),
                      context, "The pool requires a rectangular clip and a restore")


def check_draw_samples(check, calls):
    expected = {
        "416/mint/normal.svg": (33, 53, 8),
        "416/mint/bb-75.svg": (33, 55, 8),
        "416/mint/widest.svg": (33, 70, 8),
        "360/mint/widest.svg": (33, 70, 8),
    }
    for path, target in expected.items():
        actual = tuple(count["total"] for count in calls[path].values())
        check.require(actual == target, path, f"Watch calls {actual} differ from target {target}")


def check_time_cells(check, spec):
    for size in design.SIZES:
        g = design.layout(size)
        context = f"{size} px tabular time"
        widths = spec["time_geometry"][str(size)]
        check.require(all(type(widths[name]) is int for name in
                          ("digit_cell_width", "colon_cell_width")),
                      context, "Cell widths must be integers")
        boxes = []
        for index, x in enumerate(design.time_positions(size)):
            chars = ":" if index == 2 else design.DIGITS
            boxes.append(design.union([
                design.centered_glyph_ink(design.TIME, ch, g.time_size, x, g.time_baseline)
                for ch in chars
            ]))
        for left, right in pairwise(boxes):
            check.require(right.left - left.right >= 2 - EPSILON, context,
                          "Adjacent time ink must have at least 2 px of clearance")


def check_bb_readout(check, context, art, bb):
    g = design.layout(art.size)
    texts = [text for text in art.texts if text.role == "bb"]
    capsules = [shape for shape in art.shapes if shape.role == "bb-capsule"]
    bolts = [shape for shape in art.shapes if shape.role == "bb-bolt"]
    check.require(len(texts) == 1 and texts[0].face == design.SMALL and len(bolts) == 1,
                  context, "Expected one 600-weight readout and its bolt")
    expected = 0 if bb is None or bb > 24 else 1 if bb <= 14 else 2
    check.require(len(capsules) == expected, context, "Wrong fill or outline count for the BB capsule")
    if bb is None or bb > 24:
        return
    capsule = design.Box(*CAPSULE_BOXES[art.size])
    palette = design.theme_palette("mint")
    fixed = design.FIXED_COLORS
    critical = bb <= 14
    paints = [fixed["red"]] if critical else [palette["well"]["color"], fixed["orange"]]
    check.require([shape.paint for shape in capsules] == paints, context,
                  "L1 needs a well-coloured fill and orange outline, and L2 a solid red fill")
    ink = fixed["ink"] if critical else fixed["orange"]
    check.require([text.paint for text in texts] == [ink] and [bolt.paint for bolt in bolts] == [ink],
                  context, "Wrong warning ink for the BB readout")
    if texts and bolts:
        check.require(inside(texts[0].bounds(), capsule) and all(
            capsule.left <= x <= capsule.right and capsule.top <= y <= capsule.bottom
            for x, y in bolts[0].points
        ), context, "Warning readout extends outside its capsule")
    for shape in capsules:
        left, right = shape.points
        check.require(
            (left[0] - shape.radius, left[1] - shape.radius,
             right[0] + shape.radius, right[1] + shape.radius) == tuple(vars(capsule).values()),
            context, "Rendered capsule differs from its reserved box",
        )
        for cx, cy in (g.hr_center, g.stress_center):
            nearest = min(max(cx, left[0]), right[0])
            separation = math.hypot(cx - nearest, cy - left[1])
            check.require(separation > shape.radius + g.bubble_radius, context, "Capsule overlaps a bubble")


def allowed_frame_colors(path, frames, spec):
    fixed = design.FIXED_COLORS
    names = ("black", "white", "gray", "orange", "red")
    allowed = {fixed[name] for name in names} | set(design.ZONE_COLORS)
    if path == "hero-themes.svg":
        for theme in spec["themes"].values():
            allowed.update(item["color"] for item in theme.values())
    if path.endswith("targets.svg"):
        allowed.add(fixed["targets"])
    snapshot = frames.get(path, design.Snapshot())
    themed = spec["themes"][snapshot.theme.title()]
    if snapshot.mode == "aod":
        return {fixed["black"], themed["aod"]["color"]}
    return allowed | {item["color"] for item in themed.values()}


def check_integer_constants(check, spec):
    ratios = {"heart_lobe", "heart_tip", "bolt_vertices", "luma_weights", "aod_ink_luma",
              "aod_max_multiplier"}

    def integers(value):
        if isinstance(value, (tuple, list)):
            return all(integers(item) for item in value)
        return type(value) is int

    for name, entry in spec["constants"].items():
        if name not in ratios:
            for size in design.SIZES:
                check.require(integers(entry[str(size)]), name, f"Noninteger value at {size} px")


def check_stress(check, path, snapshot, art, spec):
    if snapshot.mode != "awake":
        return
    g = design.layout(snapshot.size)
    stress = snapshot.stress
    palette = spec["themes"][snapshot.theme.title()]
    colors = spec["fixed_colors"]
    critical = stress is not None and stress >= 76
    icon_paint = colors["ink"] if critical else palette["accent"]["color"]
    if stress is None:
        icon_paint = colors["gray"]
    elif 51 <= stress <= 75:
        icon_paint = colors["orange"]
    icons = [shape for shape in art.shapes if shape.role == "stress-icon"]
    check.require([icon.paint for icon in icons] == [icon_paint], path, "Wrong stress icon colour")
    if icons:
        segments = len(icons[0].points) - 1
        check.require(segments == 1 if stress is None else segments >= 3 * g.stress_icon_half_cycles,
                      path, "Wrong stress icon sampling")
    fill = [shape.paint for shape in art.shapes if shape.role == "stress-fill"]
    check.require(fill == ([colors["red"]] if critical else []), path, "Wrong stress L2 fill")
    rings = [shape.paint for shape in art.shapes if shape.role == "stress-ring"]
    expected_ring = [] if critical else [palette["track"]["color"]]
    if stress and not critical:
        expected_ring.append(icon_paint)
    check.require(rings == expected_ring, path, "Wrong stress arc or track colour")

    baseline = design.face_drawing(replace(snapshot, stress=None))
    check.require(art.clips == baseline.clips and all(
        [item for item in items if not item.role.startswith("stress")]
        == [item for item in reference if not item.role.startswith("stress")]
        for items, reference in ((art.shapes, baseline.shapes), (art.texts, baseline.texts))
    ), path, "Stress changes content outside its bubble")


def check_contrast_roles(check, path, snapshot, art, spec):
    if snapshot.mode != "awake":
        return
    palette = {name: color["color"] for name, color in spec["themes"][snapshot.theme.title()].items()}
    fixed = spec["fixed_colors"]
    pool = [] if snapshot.bb is None else [palette["pool"]]
    for role, paints in (("ring-background", [palette["background"]]), ("well", [palette["well"]]),
                         ("pool", pool)):
        check.require([shape.paint for shape in art.shapes if shape.role == role] == paints,
                      path, f"{role} does not use its contrast-checked colour")
    for role in ("steps-ticks", "im-ticks", "lit-tick"):
        expected = palette["accent"] if role == "lit-tick" else palette["track"]
        check.require(all(shape.paint == expected for shape in art.shapes if shape.role == role),
                      path, f"{role} uses the wrong contrast-checked colour")

    bb = snapshot.bb
    bb_ink = palette["accent"]
    if bb is None:
        bb_ink = fixed["white"]
    elif bb <= 14:
        bb_ink = fixed["ink"]
    elif bb <= 24:
        bb_ink = fixed["orange"]
    inks = {"time": palette["accent"], "seconds": palette["seconds"], "bb": bb_ink,
            "stress": fixed["ink"] if snapshot.stress is not None and snapshot.stress >= 76 else fixed["white"]}
    for text in art.texts:
        if text.role in inks:
            check.require(text.paint == inks[text.role], path, f"{text.role} uses the wrong ink")
    line = fixed["orange"] if bb is not None and 15 <= bb <= 24 else palette["accent"]
    check.require(all(shape.paint == line for shape in art.shapes if shape.role == "waterline"),
                  path, "Waterline uses the wrong readiness colour")


def check_battery_center(check, path, art):
    battery = [shape for shape in art.shapes if shape.role == "battery"]
    if not battery:
        return
    left = min(x - shape.radius for shape in battery for x, _ in shape.points)
    right = max(x + shape.radius for shape in battery for x, _ in shape.points)
    text_right = [text.bounds().right for text in art.texts if text.role == "battery"]
    right = max([right, *text_right])
    check.require(abs(left + right - art.size) <= EPSILON, path, "Battery group is not centered")


def check_dates(check):
    weekdays = ("SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT", "T2", "T3", "T4", "T5", "T6", "T7", "CN")
    glyphs = set(design.BITMAPS["Text"][2])
    for size in design.SIZES:
        g = design.layout(size)
        palette = {name: data["color"] for name, data in design.theme_palette("mint").items()}
        for weekday in weekdays:
            context = f"{size} px date {weekday} 28/12"
            date = weekday, "28/12"
            snapshot = design.Snapshot(size=size, date=date)
            art = design.Drawing(size)
            design.draw_date(art, snapshot, g, palette)
            ink = design.union([text.bounds() for text in art.texts])
            check.require(set("".join(date)) <= glyphs, context, "Missing date glyph")
            check.require(ink.right - ink.left <= g.date_width_limit + EPSILON, context,
                          "Date exceeds the width limit")
            check.require(in_disc(ink.corners(), 0, g.center, g.center, g.well_radius),
                          context, "Date extends past the well")


def check_catalog(check, paths):
    themed = {"normal", "warn-orange", "warn-red", "aod-0808"}
    mint = {
        "normal-noseconds", "missing", "goal-reached", "widest", "aod", "bb-0", "bb-6", "bb-10",
        "bb-15", "bb-20", "bb-30", "bb-42", "bb-48", "bb-56", "bb-75", "bb-90", "bb-100",
        "stress-65", "stress-90",
    }
    preview = {"normal", "warn-orange", "warn-red", "widest", "bb-60", "aod", "aod-0808"}
    required = {f"416/{theme}/{state}.svg" for theme in design.THEMES for state in themed}
    required.update(f"416/mint/{state}.svg" for state in mint)
    required.update(f"360/mint/{state}.svg" for state in preview)
    required.update(("targets.svg", "360/targets.svg", "hero.svg", "hero-themes.svg"))
    check.require(required == paths, "SVG inventory",
                  f"Missing {sorted(required - paths)} and unexpected {sorted(paths - required)}")


def check_hero(check, path, art):
    check.require((art.size, art.height) == (500, 500), path, "Hero must be 500 × 500")
    cols = 3
    grid = path == "hero-themes.svg"
    check.require(len(art.embedded) == (6 if grid else 1), path, "Wrong number of hero faces")
    themes = tuple(design.THEMES) if grid else ("mint",)
    for (face, _, _, _), theme in zip(art.embedded, themes):
        expected = design.face_drawing(design.Snapshot(theme=theme, bb=75))
        check.require(face.texts == expected.texts and face.shapes == expected.shapes
                      and face.clips == expected.clips, path, f"Incorrect BB 75 hero for {theme}")
    if grid:
        for a, b in combinations(art.embedded, 2):
            _, ratio, x, y = a
            _, other_ratio, other_x, other_y = b
            diameter, other_diameter = 416 * ratio, 416 * other_ratio
            horizontal = abs(x - other_x) - (diameter + other_diameter) / 2
            vertical = abs(y - other_y) - (diameter + other_diameter) / 2
            check.require(max(horizontal, vertical) >= 10 - EPSILON, path,
                          "Theme faces have less than a 10 px gap")
        check.require(len({x for _, _, x, _ in art.embedded}) == cols
                      and len({y for _, _, _, y in art.embedded}) == 2, path,
                      "Expected three theme columns and two rows")
    else:
        _, ratio, x, y = art.embedded[0]
        check.require(abs(416 * ratio - 440) <= EPSILON and x == y == 30, path,
                      "Expected the centered 440 px Mint face")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=design.OUT, help="Generated output directory")
    args = parser.parse_args()

    check = Checks()
    frames = design.frame_catalog()
    paths = {file.relative_to(args.out).as_posix() for file in args.out.rglob("*.svg")}
    check_catalog(check, paths)

    spec = design.spec()
    checked = 0
    for path, art in design.gallery():
        if path not in paths:
            continue
        svg = (args.out / path).read_text(encoding="utf-8")
        check.require(svg == art.svg(), path, "SVG differs from the generator")
        snapshot = frames.get(path)
        check_svg(check, path, svg, art, allowed_frame_colors(path, frames, spec))
        if snapshot is not None:
            check_draw_counts(check, path, snapshot, art)
            check_stress(check, path, snapshot, art, spec)
            check_contrast_roles(check, path, snapshot, art, spec)
            check_battery_center(check, path, art)
            counts = art.call_totals()
            check.require(spec["draw_calls"].get(path) == counts, path, "Draw call totals disagree")
        elif path.startswith("hero"):
            check_hero(check, path, art)
        if path.endswith("/widest.svg"):
            check_widest(check, path, art)
        checked += 1

    spec_file = args.out / "spec.json"
    index_file = args.out / "index.html"
    expected_spec = json.dumps(spec, indent=2) + "\n"
    check.require(spec_file.is_file() and spec_file.read_text(encoding="utf-8") == expected_spec,
                  "spec.json", "Missing or different from the generator")
    check.require(index_file.is_file() and index_file.read_text(encoding="utf-8") == design.viewer(spec),
                  "index.html", "Missing or different from the generator")

    levels, pieces, corners = check_pool(check, spec)
    check_targets(check, spec)
    check_palettes(check, spec)
    aod_cases = check_aod(check, spec)
    luma = check_aod_luminance(check, spec)
    check_awake(check)
    check_time_cells(check, spec)
    check_integer_constants(check, spec)
    check_dates(check)
    check_draw_samples(check, spec["draw_calls"])
    if check.errors:
        print("\n".join(check.errors), file=sys.stderr)
        print(f"Failed {len(check.errors)} checks across {checked} SVGs.", file=sys.stderr)
        return 1
    print(f"Passed {checked} SVGs, {levels} BB levels and clearance cases, {pieces} waterline pieces, "
          f"{corners} warning capsule fits, and 2 missing-BB cases.")
    print(f"Passed 10 targets, 6 palettes, 28 date fits, 32 AOD offsets, "
          f"and {aod_cases} time-and-date AOD cases.")
    print(f"Pillow AOD luminance over the visible disc ({len(luma)} cases, peak {max(luma.values()):.2%}):")
    for size in design.SIZES:
        for theme in spec["themes"]:
            values = ", ".join(f"{time} {luma[size, theme, time]:.2%}" for time in AOD_TIMES)
            print(f"  {size} px {theme}: {values}")
    calls = spec["draw_calls"]
    sample = calls["416/mint/normal.svg"]
    sample_totals = " / ".join(str(count["total"]) for count in sample.values())
    peaks = " / ".join(str(max(totals[tier]["total"] for totals in calls.values()))
                       for tier in sample)
    print(f"Watch calls (static / minute / second): sample {sample_totals}, worst {peaks}.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

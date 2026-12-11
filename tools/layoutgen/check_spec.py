"""Check both round layouts against the Wellface 2 design spec. Stdlib only."""

from __future__ import annotations

import importlib.util
import json
import sys
from decimal import Decimal
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC_PATH = Path("design/wellface-2/out/spec.json")
SIZES = ("416", "360")

# python -I leaves this folder off sys.path. Register layoutmc before loading
# it so its dataclass can look up its module.
_spec = importlib.util.spec_from_file_location("layoutmc", Path(__file__).with_name("layoutmc.py"))
layoutmc = importlib.util.module_from_spec(_spec)
sys.modules["layoutmc"] = layoutmc
_spec.loader.exec_module(layoutmc)

# A tuple names separate constants in spec order. Scaled pairs use scalar
# constants so layoutgen can scale each coordinate or length.
SPEC_CONSTANTS = {
    "size": ("SCREEN_WIDTH", "SCREEN_HEIGHT"),
    "center": ("CENTER_X", "CENTER_Y"),
    "disc_radius": "DISC_RADIUS",
    "well_radius": "WELL_RADIUS",
    "lip_radius": "LIP_RADIUS",
    "lip_pen": "LIP_PEN",
    "time_size": "TIME_SIZE",
    "time_baseline": "TIME_BASELINE_Y",
    "pool_full_y": "POOL_FULL_Y",
    "pool_empty_y": "POOL_EMPTY_Y",
    "waterline_pen": "WATERLINE_PEN",
    "waterline_gap": "WATERLINE_GAP",
    "waterline_min_piece": "WATERLINE_MIN_PIECE",
    "waterline_bubble_guard": "WATERLINE_BUBBLE_GUARD",
    "level_step": "LEVEL_STEP",
    "bb_red_end": "BB_RED_END",
    "bb_orange_end": "BB_ORANGE_END",
    "percent_max": "PERCENT_MAX",
    "stress_thresholds": "STRESS_THRESHOLDS",
    "tick_count": "TICK_COUNT",
    "steps_angles": "STEPS_ANGLES",
    "im_angles": "IM_ANGLES",
    "unlit_tick_radii": ("UNLIT_TICK_INNER_RADIUS", "UNLIT_TICK_OUTER_RADIUS"),
    "lit_tick_radii": ("LIT_TICK_INNER_RADIUS", "LIT_TICK_OUTER_RADIUS"),
    "tick_pen": "TICK_PEN",
    "turn": "TURN",
    "goal_baseline": "GOAL_BASELINE_Y",
    "steps_x": "STEPS_X",
    "im_x": "IM_X",
    "goal_icon_gap": "GOAL_ICON_GAP",
    "goal_icon_y": "GOAL_ICON_Y",
    "foot_separation": ("FOOT_SEPARATION_X", "FOOT_SEPARATION_Y"),
    "foot_sole_diameter": ("FOOT_SOLE_WIDTH", "FOOT_SOLE_HEIGHT"),
    "foot_heel_radius": "FOOT_HEEL_RADIUS",
    "foot_heel_drop": "FOOT_HEEL_DROP",
    "chevron_offset": "CHEVRON_OFFSET",
    "chevron_half_size": ("CHEVRON_HALF_WIDTH", "CHEVRON_HALF_HEIGHT"),
    "icon_pen": "ICON_PEN",
    "date_baseline": "DATE_BASELINE_Y",
    "date_tracking": "DATE_TRACKING",
    "date_gap": "DATE_GAP",
    "date_width_limit": "DATE_WIDTH_LIMIT",
    "text_size": "TEXT_SIZE",
    "small_size": "SMALL_SIZE",
    "seconds_x": "SECONDS_X",
    "seconds_baseline": "SECONDS_BASELINE_Y",
    "battery_y": "BATTERY_Y",
    "battery_text_gap": "BATTERY_TEXT_GAP",
    "battery_baseline": "BATTERY_BASELINE_Y",
    "battery_size": ("BATTERY_WIDTH", "BATTERY_HEIGHT"),
    "battery_nub": ("BATTERY_NUB_WIDTH", "BATTERY_NUB_HEIGHT"),
    "battery_corner": "BATTERY_CORNER",
    "battery_pen": "BATTERY_PEN",
    "battery_fill_inset": "BATTERY_FILL_INSET",
    "battery_min_fill": "BATTERY_MIN_FILL",
    "battery_red_end": "BATTERY_RED_END",
    "battery_orange_end": "BATTERY_ORANGE_END",
    "battery_dash_count": "BATTERY_DASH_COUNT",
    "battery_dash_size": ("BATTERY_DASH_WIDTH", "BATTERY_DASH_HEIGHT"),
    "battery_dash_gap": "BATTERY_DASH_GAP",
    "battery_dash_rise": "BATTERY_DASH_RISE",
    "hr_center": ("HR_CENTER_X", "HR_CENTER_Y"),
    "stress_center": ("STRESS_CENTER_X", "STRESS_CENTER_Y"),
    "bubble_radius": "BUBBLE_RADIUS",
    "bubble_ring_radius": "BUBBLE_RING_RADIUS",
    "bubble_ring_pen": "BUBBLE_RING_PEN",
    "stress_fill_radius": "STRESS_FILL_RADIUS",
    "bubble_icon_rise": "BUBBLE_ICON_RISE",
    "bubble_baseline_drop": "BUBBLE_BASELINE_DROP",
    "heart_half_size": "HEART_HALF_SIZE",
    "heart_lobe": "HEART_LOBE_X1000",
    "heart_tip": "HEART_TIP_X1000",
    "stress_icon_width": "STRESS_ICON_WIDTH",
    "stress_icon_amplitude": "STRESS_ICON_AMPLITUDE",
    "stress_icon_half_cycles": "STRESS_ICON_HALF_CYCLES",
    "stress_icon_segments": "STRESS_ICON_SEGMENTS",
    "bb_center_x": "BB_CENTER_X",
    "bb_baseline_drop": "BB_BASELINE_DROP",
    "bb_size": "BB_SIZE",
    "bb_capsule_height": "BB_CAPSULE_HEIGHT",
    "bb_capsule_padding": "BB_CAPSULE_PADDING",
    "bolt_half_size": "BOLT_HALF_SIZE",
    "bolt_cell": "BOLT_CELL",
    "bolt_gap": "BOLT_GAP",
    "bolt_center_inset": "BOLT_CENTER_INSET",
    "bolt_vertices": "BOLT_VERTICES_X1000",
    "aod_shift_radius": "AOD_SHIFT_RADIUS",
    "aod_ink_luma": "AOD_INK_LUMA_X1000",
    "aod_max_multiplier": "AOD_MAX_MULTIPLIER_X1000",
    "luma_weights": "LUMA_WEIGHTS_X10000",
    "target_padding": "TARGET_PADDING",
    "bb_target": ("BB_TARGET_X", "BB_TARGET_Y"),
    "steps_target": ("STEPS_TARGET_X", "STEPS_TARGET_Y"),
    "im_target": ("IM_TARGET_X", "IM_TARGET_Y"),
}

EXCLUDED_CONSTANTS = {
    # Target overlay artwork.
    "target_pen", "target_backing_pen",
    "target_badge_radius", "target_badge_size", "target_badge_angles",
    "target_legend_height", "target_legend_baselines", "target_legend_size",
    # Store artwork.
    "hero_size", "hero_face_size", "hero_grid_columns", "hero_grid_rows", "hero_grid_gap",
}

ENCODING_FACTORS = {
    "heart_lobe": 1000,
    "heart_tip": 1000,
    "bolt_vertices": 1000,
    "aod_ink_luma": 1000,
    "aod_max_multiplier": 1000,
    "luma_weights": 10000,
}


def encode_fixed_point(value, factor: int):
    if isinstance(value, list):
        return [encode_fixed_point(item, factor) for item in value]
    encoded = value * factor
    # Keep a non-integral result so excess spec precision is reported as a mismatch.
    return int(encoded) if encoded % 1 == 0 else encoded


def compare_constant(size: str, name: str, targets, expected, actual: dict) -> list[str]:
    if isinstance(targets, str):
        pairs = [(targets, expected)]
    elif name in ("size", "center"):
        pairs = [(target, expected) for target in targets]
    elif isinstance(expected, list) and len(expected) == len(targets):
        pairs = zip(targets, expected)
    else:
        return [f"{size}: {name}: expected {len(targets)} spec components, got {expected}"]

    mismatches = []
    for target, value in pairs:
        if target not in actual:
            mismatches.append(f"{size}: {name} -> {target}: missing from Layout.mc")
        elif actual[target] != value:
            mismatches.append(f"{size}: {name} -> {target}: expected {value}, got {actual[target]}")
    return mismatches


def check(root: Path) -> list[str]:
    spec = json.loads((root / SPEC_PATH).read_text(encoding="utf-8"), parse_float=Decimal)
    constants = spec["constants"]
    missing = SPEC_CONSTANTS.keys() - constants.keys()
    unmapped = constants.keys() - SPEC_CONSTANTS.keys() - EXCLUDED_CONSTANTS
    mismatches = [f"missing spec constant: {name}" for name in sorted(missing)]
    mismatches.extend(f"unmapped spec constant: {name}" for name in sorted(unmapped))

    for size in SIZES:
        layout_size = f"{size}x{size}"
        actual = layoutmc.values(layoutmc.load(layoutmc.size_layout(root, layout_size)))
        for name, targets in SPEC_CONSTANTS.items():
            if name in missing:
                continue
            expected = constants[name][size]
            if name in ENCODING_FACTORS:
                expected = encode_fixed_point(expected, ENCODING_FACTORS[name])
            mismatches.extend(compare_constant(layout_size, name, targets, expected, actual))
        mismatches.extend(compare_constant(
            layout_size, "aod_offsets", "AOD_OFFSETS", spec["aod_offsets"], actual,
        ))
    return mismatches


def main() -> int:
    try:
        mismatches = check(ROOT)
    except (KeyError, OSError, ValueError) as error:
        print(f"error: checking Wellface 2 spec: {error}", file=sys.stderr)
        return 2
    if mismatches:
        print("Wellface 2 spec mismatches:", *mismatches, sep="\n", file=sys.stderr)
        return 1
    print("Wellface 2 spec matches the 416x416 and 360x360 layouts")
    return 0


if __name__ == "__main__":
    sys.exit(main())

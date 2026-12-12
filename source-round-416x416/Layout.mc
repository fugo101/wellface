import Toybox.Lang;

// Master geometry for round 416x416 screens (M12). Other sizes are derived
// from this file (M2, M13).
//
// Each literal (integer or array) ends its first line with one scaling tag:
// - @x, @y: position, scaled as an offset from CENTER_X or CENTER_Y;
// - @len: length, scaled by the screen width;
// - @px: device pixels, unchanged;
// - @angle, @count: unchanged.
// A formula has no tag. It uses named constants, parentheses, + - * / and
// 2 as a halving divisor. Integer division truncates toward zero, and
// every input is declared before it is used. String and character literals
// and block comments are disallowed. A line comment starting with @ is
// reserved for scaling tags. tools/layoutgen/layoutmc.py checks these rules.
module Layout {
    // The canvas and its center, the reference point of every @x and @y.
    const SCREEN_WIDTH = 416; // @len
    const SCREEN_HEIGHT = 416; // @len
    const CENTER_X = SCREEN_WIDTH / 2;
    const CENTER_Y = SCREEN_HEIGHT / 2;

    // Wellface 2 geometry (Q56-Q72), checked against design/wellface-2/out/spec.json.
    const DISC_RADIUS = 208; // @len
    const WELL_RADIUS = 184; // @len
    const LIP_RADIUS = 186; // @len
    const LIP_PEN = 3; // @px

    // Time, plain date and awake seconds. The four font sizes are bitmap pixel sizes.
    const TIME_SIZE = 168; // @len
    const TIME_BASELINE_Y = 264; // @y
    const TEXT_SIZE = 24; // @len
    const SMALL_SIZE = 19; // @len
    const DATE_BASELINE_Y = 86; // @y
    const DATE_TRACKING = 2; // @px
    const DATE_GAP = 8; // @len
    const DATE_WIDTH_LIMIT = 200; // @len
    const SECONDS_X = 360; // @x
    const SECONDS_BASELINE_Y = 166; // @y

    // Scale the pool endpoints before interpolating and snapping the level.
    const POOL_FULL_Y = 276; // @y
    const POOL_EMPTY_Y = 388; // @y
    const LEVEL_STEP = 2; // @px
    const WATERLINE_PEN = 3; // @px
    const WATERLINE_GAP = 6; // @px
    const WATERLINE_MIN_PIECE = 24; // @len
    const WATERLINE_BUBBLE_GUARD = 3; // @px
    const PERCENT_MAX = 100; // @count
    const BB_RED_END = 14; // @count
    const BB_ORANGE_END = 24; // @count

    // Goal ticks fill from the first angle toward the second, measured clockwise from twelve.
    const TICK_COUNT = 15; // @count
    const STEPS_ANGLES = [292, 348] as Array<Number>; // @angle
    const IM_ANGLES = [68, 12] as Array<Number>; // @angle
    // [sin, cos] in millionths at 68, 64, ..., 12 degrees, in fill order.
    // The left arc mirrors the horizontal component of the right arc.
    const TICK_DIRECTION_SCALE = 1000000; // @count
    const TICK_DIRECTIONS = [ // @count
        [927184, 374607], [898794, 438371], [866025, 500000], [829038, 559193],
        [788011, 615661], [743145, 669131], [694658, 719340], [642788, 766044],
        [587785, 809017], [529919, 848048], [469472, 882948], [406737, 913545],
        [342020, 939693], [275637, 961262], [207912, 978148]
    ] as Array<Array<Number> >;
    const UNLIT_TICK_INNER_RADIUS = 192; // @len
    const UNLIT_TICK_OUTER_RADIUS = 200; // @len
    const LIT_TICK_INNER_RADIUS = 190; // @len
    const LIT_TICK_OUTER_RADIUS = 202; // @len
    const TICK_PEN = 4; // @px
    const TURN = 360; // @angle
    const GOAL_BASELINE_Y = 126; // @y
    const STEPS_X = 70; // @x
    const IM_X = 346; // @x
    const GOAL_ICON_GAP = 13; // @len
    const GOAL_ICON_Y = 117; // @y
    const FOOT_SEPARATION_X = 8; // @len
    const FOOT_SEPARATION_Y = 5; // @len
    const FOOT_SOLE_WIDTH = 7; // @len
    const FOOT_SOLE_HEIGHT = 11; // @len
    const FOOT_HEEL_RADIUS = 2; // @len
    const FOOT_HEEL_DROP = 8; // @len
    const CHEVRON_OFFSET = 4; // @len
    const CHEVRON_HALF_WIDTH = 6; // @len
    const CHEVRON_HALF_HEIGHT = 3; // @len
    const ICON_PEN = 2; // @px

    // The battery icon and percentage at the top, including the missing-data dashes.
    const BATTERY_Y = 44; // @y
    const BATTERY_TEXT_GAP = 4; // @len
    const BATTERY_BASELINE_Y = 50; // @y
    const BATTERY_WIDTH = 18; // @len
    const BATTERY_HEIGHT = 9; // @len
    const BATTERY_NUB_WIDTH = 2; // @len
    const BATTERY_NUB_HEIGHT = 4; // @len
    const BATTERY_CORNER = 2; // @len
    const BATTERY_PEN = 2; // @px
    const BATTERY_FILL_INSET = 2; // @len
    const BATTERY_MIN_FILL = 1; // @px
    const BATTERY_RED_END = 10; // @count
    const BATTERY_ORANGE_END = 20; // @count
    const BATTERY_DASH_COUNT = 2; // @count
    const BATTERY_DASH_WIDTH = 5; // @len
    const BATTERY_DASH_HEIGHT = 2; // @len
    const BATTERY_DASH_GAP = 1; // @px
    const BATTERY_DASH_RISE = 6; // @len

    // Heart-rate and stress bubbles and their icons.
    const HR_CENTER_X = 118; // @x
    const HR_CENTER_Y = 304; // @y
    const STRESS_CENTER_X = 298; // @x
    const STRESS_CENTER_Y = 304; // @y
    const ZONE_SEGMENTS = 5; // @count
    const BUBBLE_RADIUS = 32; // @len
    const BUBBLE_RING_RADIUS = 28; // @len
    const BUBBLE_RING_PEN = 3; // @px
    const STRESS_FILL_RADIUS = 26; // @len
    const STRESS_FILL_RASTER_INSET = 1; // @px
    const STRESS_THRESHOLDS = [50, 75] as Array<Number>; // @count
    const BUBBLE_ICON_RISE = 10; // @len
    const BUBBLE_BASELINE_DROP = 17; // @len
    const HEART_HALF_SIZE = 6; // @len
    // Lobe [x offset, y offset, radius] and tip [x, y] vertices in thousandths of HEART_HALF_SIZE.
    const HEART_LOBE_X1000 = [480, -180, 520] as Array<Number>; // @count
    const HEART_TIP_X1000 = [ // @count
        [-980, -50], [980, -50], [0, 950]
    ] as Array<Array<Number> >;
    const STRESS_ICON_WIDTH = 20; // @len
    const STRESS_ICON_AMPLITUDE = 2; // @len
    const STRESS_ICON_HALF_CYCLES = 3; // @count
    const STRESS_ICON_SEGMENTS = 12; // @count

    // Body Battery readout, its reserved capsule and the bolt cell.
    const BB_CENTER_X = 208; // @x
    const BB_BASELINE_DROP = 14; // @len
    const BB_SIZE = 40; // @len
    const BB_CAPSULE_HEIGHT = 44; // @len
    const BB_CAPSULE_PADDING = 10; // @len
    const BOLT_HALF_SIZE = 12; // @len
    const BOLT_CELL = 12; // @len
    const BOLT_GAP = 4; // @len
    const BOLT_CENTER_INSET = 5; // @len
    // Bolt [x, y] vertices in thousandths of BOLT_HALF_SIZE.
    const BOLT_VERTICES_X1000 = [ // @count
        [250, -1000], [-700, 120], [-20, 120], [-250, 1000], [700, -150], [20, -150]
    ] as Array<Array<Number> >;

    // Always On ink luma and multiplier in thousandths, RGB luma weights in ten-thousandths.
    const AOD_INK_LUMA_X1000 = 380; // @count
    const AOD_MAX_MULTIPLIER_X1000 = 750; // @count
    const LUMA_WEIGHTS_X10000 = [2126, 7152, 722] as Array<Number>; // @count
    const AOD_SHIFT_RADIUS = 4; // @px
    // One [x, y] pixel offset each minute, indexed by minutes since midnight mod 32.
    const AOD_OFFSETS = [ // @px
        [-4, 0], [-4, 1], [-3, 1], [-3, 2], [-2, 2], [-2, 3], [-1, 3], [-1, 4],
        [0, 4], [0, 3], [1, 3], [1, 2], [2, 2], [2, 1], [3, 1], [3, 0],
        [4, 0], [4, -1], [3, -1], [3, -2], [2, -2], [2, -3], [1, -3], [1, -4],
        [0, -4], [0, -3], [-1, -3], [-1, -2], [-2, -2], [-2, -1], [-3, -1], [-3, 0]
    ] as Array<Array<Number> >;

    // Long-press targets. Heart rate and stress use their bubble centers.
    const TARGET_PADDING = 12; // @px
    const BB_TARGET_X = 208; // @x
    const BB_TARGET_Y = 344; // @y
    const STEPS_TARGET_X = 112; // @x
    const STEPS_TARGET_Y = 118; // @y
    const IM_TARGET_X = 304; // @x
    const IM_TARGET_Y = 118; // @y
}

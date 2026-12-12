import Toybox.Lang;

// Fixed geometry from the final design, on the 416x416 canvas: every
// constant of module Layout for round 416x416 screens (decision M12). The
// types and functions that use them (Field, RoundField, BezelTick,
// roundField, bezelTick, ...) are in source/v1/Layout.mc, which every size
// shares. This file is the master (M2, M13): other sizes are derived from
// it. Which metric each field shows comes from the face config
// (FaceConfigs, FaceModel.resolve).
//
// How the constants are written (decisions M13, M14), so a generator can
// scale the layout to another screen and keep its relations:
// - A literal constant (an integer or an array) ends its first line with
//   exactly one scaling tag comment, and nothing else in that comment:
//   - `@x`, `@y`: a position, scaled as an offset from CENTER_X or CENTER_Y,
//     so mirrored values stay mirrored;
//   - `@len`: a length (radius, box size, inset, gap, text-fit limit, font
//     cell, contour spacing), scaled;
//   - `@px`: kept in pixels (pens, the well and its rim, letter spacing, the
//     Always On offsets, long-press paddings): both screens have the same
//     pixel density;
//   - `@angle`: design degrees, unchanged;
//   - `@count`: unchanged.
// - A formula has no tag: it follows from its inputs. It holds only named
//   constants, parentheses, + - * / and 2 as a halving divisor; any other
//   number gets its own name and tag. `/` truncates toward zero, as Monkey
//   C integer division does. Every input is declared before it is used.
// - Arrays of enum names (FIELDS, ROUND_FIELDS) are in source/v1/Layout.mc,
//   with the enums: this file is read on its own, so it names no enum
//   member.
// - Anywhere in this file and in source/v1/Layout.mc, classes and functions
//   included: no string or character literals and no block comments, and
//   a line comment that starts with @ is reserved for scaling tags.
// - Every numeric constant of module Layout is in this file, formulas
//   included: a const in another file whose initializer reads one
//   through an expression gets a may-not-be-initialized warning.
// tools/layoutgen/layoutmc.py enforces these rules; contourgen and fontgen
// read this file through it.
module Layout {
    // The canvas and its center, the reference point of every @x and @y.
    const SCREEN_WIDTH = 416; // @len
    const SCREEN_HEIGHT = 416; // @len
    const CENTER_X = SCREEN_WIDTH / 2;
    const CENTER_Y = SCREEN_HEIGHT / 2;

    // Width of the black well around an element.
    const WELL = 6; // @px
    // Width of the well rim just outside a well (Q39): around the time band's
    // well, the round fields' wells and the bottom field's pill. The battery
    // bar and the date pill have none.
    const WELL_RIM = 2; // @px

    // Icons are square glyphs in the icon font, ICON_SIZE px; fontgen reads
    // this value to render them.
    const ICON_SIZE = 24; // @len

    // A side field's icon and number, from its center: the icon's box runs
    // from y - SIDE_ICON_RISE to 6 px above the center, above the number;
    // the number's digits are vertically centered on y + SIDE_NUMBER_DROP
    // (font metric: the side numbers' cap heights, 19, 16 and 13 px at 26,
    // 22 and 18 px, so the 26 px caps start at y + 5, 11 px under the icon).
    const SIDE_ICON_RISE = 30; // @len
    const SIDE_NUMBER_DROP = 14; // @len

    // The left field. Its gauge sits on the design's ring centerline, the
    // field radius less half the ring pen; the icon is centered on x.
    const LEFT_FIELD_X = 88; // @x
    const LEFT_FIELD_Y = 252; // @y
    const LEFT_FIELD_RADIUS = 38; // @len
    const LEFT_RING_PEN = 6; // @px
    const LEFT_RING_RADIUS = LEFT_FIELD_RADIUS - LEFT_RING_PEN / 2;
    const LEFT_ICON_X = LEFT_FIELD_X - ICON_SIZE / 2;
    const LEFT_ICON_Y = LEFT_FIELD_Y - SIDE_ICON_RISE;
    const LEFT_NUMBER_Y = LEFT_FIELD_Y + SIDE_NUMBER_DROP;

    // The right field, laid out like the left one. The design gives its own
    // center; it mirrors the left field's.
    const RIGHT_FIELD_X = 328; // @x
    const RIGHT_FIELD_Y = 252; // @y
    const RIGHT_FIELD_RADIUS = 38; // @len
    const RIGHT_RING_PEN = 6; // @px
    const RIGHT_RING_RADIUS = RIGHT_FIELD_RADIUS - RIGHT_RING_PEN / 2;
    const RIGHT_ICON_X = RIGHT_FIELD_X - ICON_SIZE / 2;
    const RIGHT_ICON_Y = RIGHT_FIELD_Y - SIDE_ICON_RISE;
    const RIGHT_NUMBER_Y = RIGHT_FIELD_Y + SIDE_NUMBER_DROP;

    // Zone segments, in design degrees: segment i (zone i + 1) spans
    // i x ZONE_STEP + ZONE_GAP for ZONE_SWEEP degrees (the step less a gap at
    // each end), so 9 to 63 for zone 1: 18 deg between two segments, of
    // which about 8 deg stays visible past the round caps on a pen-6 ring
    // (about 5 deg on the pen-12 center ring).
    const ZONE_SEGMENTS = 5; // @count
    const ZONE_STEP = 72; // @angle
    const ZONE_GAP = 9; // @angle
    const ZONE_SWEEP = ZONE_STEP - ZONE_GAP - ZONE_GAP;

    // The dot at the end of a gauge whose metric has one (Body Battery), on
    // the ring's centerline, sized against the 12 px pen it sits in.
    const GAUGE_DOT_RADIUS = 3; // @px

    // The center field. The gauge's centerline is the field radius less half
    // its pen, as in the design. The icon's box runs from
    // y - CENTER_ICON_RISE to 19 px above the center; the large number's
    // digits are vertically centered on y + CENTER_NUMBER_DROP (font metric:
    // the 48 px number's cap height, 35 px, so its caps start at y - 5,
    // 14 px under the icon).
    const CENTER_FIELD_X = CENTER_X;
    const CENTER_FIELD_Y = 262; // @y
    const CENTER_FIELD_RADIUS = 60; // @len
    const CENTER_RING_PEN = 12; // @px
    const CENTER_RING_RADIUS = CENTER_FIELD_RADIUS - CENTER_RING_PEN / 2;
    const CENTER_ICON_RISE = 43; // @len
    const CENTER_NUMBER_DROP = 12; // @len
    const CENTER_ICON_X = CENTER_FIELD_X - ICON_SIZE / 2;
    const CENTER_ICON_Y = CENTER_FIELD_Y - CENTER_ICON_RISE;
    const CENTER_NUMBER_Y = CENTER_FIELD_Y + CENTER_NUMBER_DROP;

    // The bottom field: a pill, black or (goal reached) the accent, that is
    // its own well, centered on CENTER_X, BOTTOM_WELL_GAP below the center
    // field's well, with half-circle ends.
    const BOTTOM_WELL_GAP = 8; // @len
    const BOTTOM_W = 164; // @len
    const BOTTOM_H = 40; // @len
    const BOTTOM_X = CENTER_X - BOTTOM_W / 2;
    const BOTTOM_Y = CENTER_FIELD_Y + CENTER_FIELD_RADIUS + WELL + BOTTOM_WELL_GAP;
    const BOTTOM_RADIUS = BOTTOM_H / 2;
    // The digits are vertically centered on BOTTOM_NUMBER_Y, the pill's
    // middle (font metric: the 22 and 18 px numbers' cap heights, 16 and
    // 13 px). The goal's are centered on BOTTOM_GOAL_Y, BOTTOM_GOAL_DROP
    // lower (font metric: the 15 px goal's cap height, 11 px, puts its
    // baseline at 362, on the 18 px number's; the 22 px number's is at 364).
    const BOTTOM_NUMBER_Y = BOTTOM_Y + BOTTOM_H / 2;
    const BOTTOM_GOAL_DROP = 1; // @len
    const BOTTOM_GOAL_Y = BOTTOM_NUMBER_Y + BOTTOM_GOAL_DROP;
    // Goal not reached: the icon's top-left (its box centered on
    // BOTTOM_NUMBER_Y), the number right-aligned on BOTTOM_NUMBER_RIGHT and
    // "/ goal" left-aligned on BOTTOM_GOAL_LEFT, BOTTOM_GOAL_GAP after it.
    const BOTTOM_ICON_X = 140; // @x
    const BOTTOM_ICON_Y = BOTTOM_NUMBER_Y - ICON_SIZE / 2;
    const BOTTOM_NUMBER_RIGHT = 228; // @x
    const BOTTOM_GOAL_GAP = 5; // @len
    const BOTTOM_GOAL_LEFT = BOTTOM_NUMBER_RIGHT + BOTTOM_GOAL_GAP;
    // The anchored text fits when the number starts at or after
    // BOTTOM_NUMBER_MIN_LEFT (4 px past the icon's ink; the foot's ends at x 160)
    // and the goal ends at or before BOTTOM_GOAL_MAX_RIGHT (4 px inside the
    // pill's rounded end).
    const BOTTOM_NUMBER_MIN_LEFT = 164; // @x
    const BOTTOM_GOAL_MAX_RIGHT = 286; // @x
    // A centered group (icon hidden, or goal reached) stays within these:
    // BOTTOM_GROUP_WIDTH centered on CENTER_X.
    const BOTTOM_GROUP_WIDTH = 136; // @len
    const BOTTOM_GROUP_LEFT = CENTER_X - BOTTOM_GROUP_WIDTH / 2;
    const BOTTOM_GROUP_RIGHT = CENTER_X + BOTTOM_GROUP_WIDTH / 2;
    // Goal reached: the gap between the icon's ICON_SIZE box and the number.
    const BOTTOM_REACHED_GAP = 4; // @len
    // The bottom field's long-press target (Q45): the pill padded
    // BOTTOM_HOLD_PAD_X left and right, BOTTOM_HOLD_PAD_BOTTOM below and
    // BOTTOM_HOLD_PAD_TOP above (still BOTTOM_WELL_GAP - BOTTOM_HOLD_PAD_TOP,
    // 4 px, clear of the center field's target), a rounded rect with
    // half-circle ends.
    const BOTTOM_HOLD_PAD_X = 10; // @px
    const BOTTOM_HOLD_PAD_TOP = 4; // @px
    const BOTTOM_HOLD_PAD_BOTTOM = 10; // @px
    const BOTTOM_HOLD_X = BOTTOM_X - BOTTOM_HOLD_PAD_X;
    const BOTTOM_HOLD_Y = BOTTOM_Y - BOTTOM_HOLD_PAD_TOP;
    const BOTTOM_HOLD_W = BOTTOM_W + BOTTOM_HOLD_PAD_X + BOTTOM_HOLD_PAD_X;
    const BOTTOM_HOLD_H = BOTTOM_H + BOTTOM_HOLD_PAD_TOP + BOTTOM_HOLD_PAD_BOTTOM;
    const BOTTOM_HOLD_RADIUS = BOTTOM_HOLD_H / 2;

    // The bezel ring: 60 bezel ticks, tick i at i x BEZEL_TICK_STEP design
    // degrees (0 = 12 o'clock, clockwise), each a flat-ended line from its
    // inner radius out to BEZEL_OUTER, the screen's edge, in three tiers
    // like a watch's minute track: ordinary, every 5th, and at 12/3/6/9
    // o'clock (0/25/50/75% of the goal). The lead tick reaches in to
    // BEZEL_LEAD_INNER, with a pen of at least BEZEL_LEAD_MIN_PEN.
    const BEZEL_TICKS = 60; // @count
    const BEZEL_TICK_STEP = 6; // @angle
    const BEZEL_OUTER = CENTER_X;
    const BEZEL_INNER = 201; // @len
    const BEZEL_PEN = 3; // @px
    const BEZEL_FIFTH_INNER = 198; // @len
    const BEZEL_FIFTH_PEN = 4; // @px
    const BEZEL_QUARTER_INNER = 196; // @len
    const BEZEL_QUARTER_PEN = 5; // @px
    const BEZEL_LEAD_INNER = 195; // @len
    const BEZEL_LEAD_MIN_PEN = 4; // @px

    // The background disc, V1_DISC_INSET inside the screen's edge.
    const V1_DISC_INSET = 14; // @len
    const V1_DISC_RADIUS = CENTER_X - V1_DISC_INSET;

    // The edge mask: a black ring over the band from V1_DISC_RADIUS to
    // BEZEL_OUTER, drawn after the background and before the bezel ticks, so
    // nothing on the background (the contour texture) runs under the ticks.
    // It covers the band exactly while V1_DISC_INSET is even.
    const EDGE_MASK_RADIUS = (V1_DISC_RADIUS + BEZEL_OUTER) / 2;
    const EDGE_MASK_PEN = BEZEL_OUTER - V1_DISC_RADIUS;

    // The time band: a rounded rect filled with the accent, centered on
    // CENTER_X.
    const BAND_W = 288; // @len
    const BAND_X = CENTER_X - BAND_W / 2;
    const BAND_Y = 78; // @y
    const BAND_H = 88; // @len
    const BAND_RADIUS = 24; // @len

    // The date pill, overlapping the bottom edge of the time band: centered
    // on CENTER_X, the text's width plus DATE_PILL_PAD on each side, from
    // DATE_PILL_MIN_WIDTH up to DATE_PILL_MAX_WIDTH (Q23, Q33: the design's
    // Math.min(272, ...), its own value, narrower than the band), with
    // half-circle ends. The date's capitals are vertically centered on
    // DATE_CENTER_Y, the pill's middle (font metric: the 17 px date font's
    // cap height, 12 px, leaves 8 px above and below in the pill's
    // DATE_PILL_HEIGHT).
    const DATE_PILL_Y = 162; // @y
    const DATE_PILL_HEIGHT = 28; // @len
    const DATE_PILL_RADIUS = DATE_PILL_HEIGHT / 2;
    const DATE_PILL_PAD = 14; // @len
    const DATE_PILL_MIN_WIDTH = 96; // @len
    const DATE_PILL_MAX_WIDTH = 272; // @len
    const DATE_CENTER_Y = DATE_PILL_Y + DATE_PILL_HEIGHT / 2;

    // Always On: the width of the date pill's outline (Q12), inside the
    // normal pill's edge. The time is filled.
    const AOD_PILL_OUTLINE = 3; // @px
    // The burn-in shift (Q28): the AOD time and date move by one [x, y]
    // offset (px) per minute, offset (minute of the hour mod 12). 12 divides
    // 60, so minute 59 steps to minute 0 like any other minute. Each step
    // moves at least 3 px on both axes, and no 3 consecutive offsets repeat
    // or lie on one line; the 12 offsets spread over the +-4 px square.
    const V1_AOD_OFFSETS = [ // @px
        [-4, -4], [1, -1], [4, 4], [-4, -1], [-1, 2], [4, -3],
        [-2, 0], [1, 3], [4, 0], [-4, 3], [-1, -4], [3, 2]
    ] as Array<Array<Number> >;

    // The time: centered on this x, with its baseline on this y: the
    // design's round((BAND_Y + DATE_PILL_Y) / 2 + V1_TIME_DIGIT_HEIGHT / 2),
    // the digits centered between the band's top and the date pill's top.
    // Font metric: V1_TIME_DIGIT_HEIGHT, the height of the time font's "0"
    // above its baseline, which fontgen checks against the rendered font.
    const V1_TIME_CENTER_X = CENTER_X;
    const V1_TIME_BASELINE_Y = 155; // @y
    const V1_TIME_DIGIT_HEIGHT = 69; // @len
    // The time font's cells (font metric), which fontgen reads: every digit
    // is V1_TIME_DIGIT_ADVANCE wide and the colon V1_TIME_COLON_ADVANCE, so
    // "08:42" is V1_TIME_WIDTH wide.
    const V1_TIME_DIGITS = 4; // @count
    const V1_TIME_DIGIT_ADVANCE = 42; // @len
    const V1_TIME_COLON_ADVANCE = 21; // @len
    const V1_TIME_WIDTH = V1_TIME_DIGITS * V1_TIME_DIGIT_ADVANCE + V1_TIME_COLON_ADVANCE;
    // The seconds: left-aligned at this x on the time's baseline,
    // SECONDS_GAP after the minutes, a fixed place, so the time stays
    // centered whatever the seconds' width. The terms keep FaceModel's
    // rounding of the time's left edge (V1_TIME_CENTER_X - width / 2).
    const SECONDS_GAP = 6; // @len
    const V1_SECONDS_X = V1_TIME_CENTER_X - V1_TIME_WIDTH / 2 + V1_TIME_WIDTH + SECONDS_GAP;

    // The battery bar, in design degrees (0 = 12 o'clock, clockwise), on a
    // circle BATTERY_INSET inside the screen's edge. Segment i spans
    // BATTERY_FIRST + i * BATTERY_STEP for BATTERY_SEGMENT degrees: the
    // design's 5.36 deg segments and 1.6 deg gaps, rounded to whole degrees
    // on purpose.
    const BATTERY_INSET = 28; // @len
    const BATTERY_RADIUS = CENTER_X - BATTERY_INSET;
    const V1_BATTERY_PEN = 4; // @px
    const BATTERY_SEGMENTS = 10; // @count
    const BATTERY_FIRST = -34; // @angle
    const BATTERY_STEP = 7; // @angle
    const BATTERY_SEGMENT = 5; // @angle
    // The battery well: an arc from -BATTERY_WELL_HALF to +BATTERY_WELL_HALF
    // with a round cap (radius pen / 2) at each end. The design's BA + 2,
    // with BA = -BATTERY_FIRST; both are angles, which never scale, so it
    // stays a literal.
    const BATTERY_WELL_HALF = 36; // @angle
    const BATTERY_WELL_PEN = 12; // @px

    // The contour texture (Q43), read by tools/contourgen, not by the face
    // (tests/v1/ContourTest.mc checks the table's pens against them): the
    // design's closed wavy lines around (CONTOUR_PEAK_X, CONTOUR_PEAK_Y),
    // line l at radius CONTOUR_SPACING x l, with pen CONTOUR_PEN and every
    // 5th line CONTOUR_MAJOR_PEN. Run scripts/gen-contours.sh after a change.
    const CONTOUR_PEAK_X = 132; // @x
    const CONTOUR_PEAK_Y = 318; // @y
    const CONTOUR_SPACING = 13; // @len
    const CONTOUR_PEN = 2; // @px
    const CONTOUR_MAJOR_PEN = 3; // @px

    // Wellface 2 geometry (Q56-Q72), checked against design/wellface-2/out/spec.json.
    // The screen dimensions and center are shared with V1 above.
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

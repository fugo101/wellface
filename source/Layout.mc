import Toybox.Lang;
import Toybox.Math;

// The fields, named by position (Q29). The bezel ring counts as a field: it
// shows a goal metric.
enum Field {
    FIELD_LEFT,
    FIELD_CENTER,
    FIELD_RIGHT,
    FIELD_BOTTOM,
    FIELD_BEZEL_RING
}

// The shape of a field, which decides the drawing styles it accepts (Q40).
enum FieldKind {
    // The left, center and right fields.
    FIELD_KIND_ROUND,
    // The bottom field's pill.
    FIELD_KIND_BOTTOM,
    FIELD_KIND_BEZEL_RING
}

// The field kinds and the drawing styles each accepts (Q40). With the
// metric module, the only place that answers "can this metric go here".
module FieldKinds {
    function kindOf(field as Field) as FieldKind {
        switch (field) {
            case FIELD_BOTTOM:
                return FIELD_KIND_BOTTOM;
            case FIELD_BEZEL_RING:
                return FIELD_KIND_BEZEL_RING;
        }
        return FIELD_KIND_ROUND;
    }

    // A round field draws a gauge or zone segments; the bottom field and the
    // bezel ring draw a goal metric's progress.
    function accepts(kind as FieldKind, style as DrawingStyle) as Boolean {
        if (kind == FIELD_KIND_ROUND) {
            return style == STYLE_GAUGE || style == STYLE_ZONE_SEGMENTS;
        }
        return style == STYLE_GOAL_PROGRESS;
    }
}

// The geometry of a round field: its circle, the ring inside it, and
// where its icon and number go. A field is only a place; the metric shown in
// it decides what is drawn there (Q29).
class RoundField {
    // The field's circle; its well is a circle of radius + Layout.WELL.
    public var x as Number;
    public var y as Number;
    public var radius as Number;
    // The ring inside the field (a gauge or zone segments): its centerline
    // radius and pen.
    public var ringRadius as Number;
    public var ringPen as Number;
    // The icon's top-left corner (icons are Layout.ICON_SIZE px square).
    public var iconX as Number;
    public var iconY as Number;
    // The number is centered on x, its digits vertically centered on this y.
    public var numberY as Number;
    // The center field's large number (always 48 px), rather than one that
    // shrinks with more characters (FaceModel.numberFontFor). The size stays
    // with the field whatever metric it shows.
    public var largeNumber as Boolean;

    function initialize(x as Number, y as Number, radius as Number, ringRadius as Number,
            ringPen as Number, iconX as Number, iconY as Number, numberY as Number,
            largeNumber as Boolean) {
        self.x = x;
        self.y = y;
        self.radius = radius;
        self.ringRadius = ringRadius;
        self.ringPen = ringPen;
        self.iconX = iconX;
        self.iconY = iconY;
        self.numberY = numberY;
        self.largeNumber = largeNumber;
    }
}

// The three tiers of bezel ticks, each with its own length, pen and unlit
// color.
enum TickTier {
    TICK_ORDINARY,
    // Every 5th tick.
    TICK_FIFTH,
    // The ticks at 12, 3, 6 and 9 o'clock.
    TICK_QUARTER
}

// One bezel tick's fixed geometry, in whole pixels: the line from its inner
// end (x1, y1) to its outer end (x2, y2) on the screen's edge, the inner end
// it has as the lead tick, its pen and its tier.
class BezelTick {
    public var x1 as Number;
    public var y1 as Number;
    public var x2 as Number;
    public var y2 as Number;
    public var leadX as Number;
    public var leadY as Number;
    public var pen as Number;
    public var tier as TickTier;

    function initialize(x1 as Number, y1 as Number, x2 as Number, y2 as Number,
            leadX as Number, leadY as Number, pen as Number, tier as TickTier) {
        self.x1 = x1;
        self.y1 = y1;
        self.x2 = x2;
        self.y2 = y2;
        self.leadX = leadX;
        self.leadY = leadY;
        self.pen = pen;
        self.tier = tier;
    }

    // The tick as a line in `color`, as drawn unlit or lit (not as the lead
    // tick).
    function line(color as Number) as Line {
        return new Line(x1, y1, x2, y2, pen, color);
    }
}

// Fixed geometry from the final design, on the 416x416 canvas. Which metric
// each field shows comes from the face config (FaceConfigs, FaceModel.resolve).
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
// - An array of enum names counts as a formula.
// - Anywhere in this file, classes and functions included: no string or
//   character literals and no block comments, and a line comment that
//   starts with @ is reserved for scaling tags.
// tools/layoutgen/layoutmc.py enforces these rules; contourgen and fontgen
// read this file through it.
module Layout {
    // Every field, in enum order (so a field is its own index).
    const FIELDS = [FIELD_LEFT, FIELD_CENTER, FIELD_RIGHT, FIELD_BOTTOM, FIELD_BEZEL_RING]
        as Array<Field>;

    // The round fields, left to right.
    const ROUND_FIELDS = [FIELD_LEFT, FIELD_CENTER, FIELD_RIGHT] as Array<Field>;

    // The round fields' geometry, indexed by field; built on first use, then
    // kept, so a frame never rebuilds it.
    var _roundFields as Array<RoundField>? = null;

    // The geometry of a round field: left, center, or right for any other
    // field (only round fields have one). Shared: never change it.
    function roundField(field as Field) as RoundField {
        var all = _roundFields;
        if (all == null) {
            all = [leftField(), centerField(), rightField()] as Array<RoundField>;
            _roundFields = all;
        }
        return all[field == FIELD_LEFT || field == FIELD_CENTER ? field : FIELD_RIGHT];
    }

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

    function leftField() as RoundField {
        return new RoundField(LEFT_FIELD_X, LEFT_FIELD_Y, LEFT_FIELD_RADIUS, LEFT_RING_RADIUS,
            LEFT_RING_PEN, LEFT_ICON_X, LEFT_ICON_Y, LEFT_NUMBER_Y, false);
    }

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

    function rightField() as RoundField {
        return new RoundField(RIGHT_FIELD_X, RIGHT_FIELD_Y, RIGHT_FIELD_RADIUS,
            RIGHT_RING_RADIUS, RIGHT_RING_PEN, RIGHT_ICON_X, RIGHT_ICON_Y, RIGHT_NUMBER_Y, false);
    }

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

    function centerField() as RoundField {
        return new RoundField(CENTER_FIELD_X, CENTER_FIELD_Y, CENTER_FIELD_RADIUS,
            CENTER_RING_RADIUS, CENTER_RING_PEN, CENTER_ICON_X, CENTER_ICON_Y,
            CENTER_NUMBER_Y, true);
    }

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

    // The background disc, DISC_INSET inside the screen's edge.
    const DISC_INSET = 14; // @len
    const DISC_RADIUS = CENTER_X - DISC_INSET;

    // The edge mask: a black ring over the band from DISC_RADIUS to
    // BEZEL_OUTER, drawn after the background and before the bezel ticks, so
    // nothing on the background (the contour texture) runs under the ticks.
    // It covers the band exactly while DISC_INSET is even.
    const EDGE_MASK_RADIUS = (DISC_RADIUS + BEZEL_OUTER) / 2;
    const EDGE_MASK_PEN = BEZEL_OUTER - DISC_RADIUS;

    // The bezel tick table, built on first use, then kept.
    var _bezelTicks as Array<BezelTick>? = null;

    // The 60 bezel ticks, tick i at index i. Shared: never change them.
    function bezelTicks() as Array<BezelTick> {
        var ticks = _bezelTicks;
        if (ticks == null) {
            ticks = new Array<BezelTick>[BEZEL_TICKS];
            for (var i = 0; i < BEZEL_TICKS; i++) {
                ticks[i] = bezelTick(i);
            }
            _bezelTicks = ticks;
        }
        return ticks;
    }

    // Tick i of the bezel ring.
    function bezelTick(i as Number) as BezelTick {
        var tier = i % 15 == 0 ? TICK_QUARTER : (i % 5 == 0 ? TICK_FIFTH : TICK_ORDINARY);
        var inner = tier == TICK_QUARTER ? BEZEL_QUARTER_INNER
            : (tier == TICK_FIFTH ? BEZEL_FIFTH_INNER : BEZEL_INNER);
        var pen = tier == TICK_QUARTER ? BEZEL_QUARTER_PEN
            : (tier == TICK_FIFTH ? BEZEL_FIFTH_PEN : BEZEL_PEN);
        // Double precision, so the exact halves of the design's geometry
        // (305.5 at r 195 and 30 deg, for one) stay halves.
        var angle = Math.toRadians((i * BEZEL_TICK_STEP).toDouble());
        var sin = Math.sin(angle);
        var cos = Math.cos(angle);
        return new BezelTick(
            wholePixel(CENTER_X + inner * sin), wholePixel(CENTER_Y - inner * cos),
            wholePixel(CENTER_X + BEZEL_OUTER * sin), wholePixel(CENTER_Y - BEZEL_OUTER * cos),
            wholePixel(CENTER_X + BEZEL_LEAD_INNER * sin),
            wholePixel(CENTER_Y - BEZEL_LEAD_INNER * cos),
            pen, tier);
    }

    // A coordinate rounded half up to a whole pixel. drawLine drops the
    // fraction of its endpoints (checked in the simulator, SDK 9.3.0), so
    // the face rounds them itself. The 1e-6 keeps an exact half that double
    // precision puts just below it (110.49999999999997 for 110.5) a half.
    function wholePixel(value as Decimal) as Number {
        return Math.floor(value + 0.5d + 1e-6d).toNumber();
    }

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
    const AOD_OFFSETS = [ // @px
        [-4, -4], [1, -1], [4, 4], [-4, -1], [-1, 2], [4, -3],
        [-2, 0], [1, 3], [4, 0], [-4, 3], [-1, -4], [3, 2]
    ] as Array<Array<Number> >;

    // The time: centered on this x, with its baseline on this y: the
    // design's round((BAND_Y + DATE_PILL_Y) / 2 + TIME_DIGIT_HEIGHT / 2),
    // the digits centered between the band's top and the date pill's top.
    // Font metric: TIME_DIGIT_HEIGHT, the height of the time font's "0"
    // above its baseline, which fontgen checks against the rendered font.
    const TIME_CENTER_X = CENTER_X;
    const TIME_BASELINE_Y = 155; // @y
    const TIME_DIGIT_HEIGHT = 69; // @len
    // The time font's cells (font metric), which fontgen reads: every digit
    // is TIME_DIGIT_ADVANCE wide and the colon TIME_COLON_ADVANCE, so
    // "08:42" is TIME_WIDTH wide.
    const TIME_DIGITS = 4; // @count
    const TIME_DIGIT_ADVANCE = 42; // @len
    const TIME_COLON_ADVANCE = 21; // @len
    const TIME_WIDTH = TIME_DIGITS * TIME_DIGIT_ADVANCE + TIME_COLON_ADVANCE;
    // The seconds: left-aligned at this x on the time's baseline,
    // SECONDS_GAP after the minutes, a fixed place, so the time stays
    // centered whatever the seconds' width. The terms keep FaceModel's
    // rounding of the time's left edge (TIME_CENTER_X - width / 2).
    const SECONDS_GAP = 6; // @len
    const SECONDS_X = TIME_CENTER_X - TIME_WIDTH / 2 + TIME_WIDTH + SECONDS_GAP;

    // The battery bar, in design degrees (0 = 12 o'clock, clockwise), on a
    // circle BATTERY_INSET inside the screen's edge. Segment i spans
    // BATTERY_FIRST + i * BATTERY_STEP for BATTERY_SEGMENT degrees: the
    // design's 5.36 deg segments and 1.6 deg gaps, rounded to whole degrees
    // on purpose.
    const BATTERY_INSET = 28; // @len
    const BATTERY_RADIUS = CENTER_X - BATTERY_INSET;
    const BATTERY_PEN = 4; // @px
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

    // The contour texture (Q43), read by tools/contourgen, not by the face:
    // the design's closed wavy lines around (CONTOUR_PEAK_X, CONTOUR_PEAK_Y),
    // line l at radius CONTOUR_SPACING x l, with pen CONTOUR_PEN and every
    // 5th line CONTOUR_MAJOR_PEN. Run scripts/gen-contours.sh after a change.
    const CONTOUR_PEAK_X = 132; // @x
    const CONTOUR_PEAK_Y = 318; // @y
    const CONTOUR_SPACING = 13; // @len
    const CONTOUR_PEN = 2; // @px
    const CONTOUR_MAJOR_PEN = 3; // @px
}

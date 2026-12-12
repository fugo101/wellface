import Toybox.Lang;
import Toybox.Math;

(:v1)
module V1 {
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
    // The field's circle; its well is a circle of radius + $.Layout.WELL.
    public var x as Number;
    public var y as Number;
    public var radius as Number;
    // The ring inside the field (a gauge or zone segments): its centerline
    // radius and pen.
    public var ringRadius as Number;
    public var ringPen as Number;
    // The icon's top-left corner (icons are $.Layout.ICON_SIZE px square).
    public var iconX as Number;
    public var iconY as Number;
    // The number is centered on x, its digits vertically centered on this y.
    public var numberY as Number;
    // The center field's large number font, rather than one that shrinks
    // with more characters (FaceModel.numberFontFor). The size stays with
    // the field whatever metric it shows.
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

// The V1 layout: the fields' and bezel ticks' types and the functions
// that build them. The root Layout module holds the numeric constants (positions,
// sizes, pens, angles, counts) is in source-round-<W>x<H>/Layout.mc, one
// per screen size (decision M12), with the convention for writing them at
// its top (M13, M14); a device whose size has no such folder fails to
// compile here. The only constants here are arrays of enum names, which
// count as formulas. The same lexical rules hold in this file:
// no string or character literals, no block comments, and no line comment
// that starts with @. tools/layoutgen/layoutmc.py checks this file too.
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

    // The left field's geometry, from its LEFT_* constants.
    function leftField() as RoundField {
        return new RoundField($.Layout.LEFT_FIELD_X, $.Layout.LEFT_FIELD_Y,
            $.Layout.LEFT_FIELD_RADIUS, $.Layout.LEFT_RING_RADIUS, $.Layout.LEFT_RING_PEN,
            $.Layout.LEFT_ICON_X, $.Layout.LEFT_ICON_Y, $.Layout.LEFT_NUMBER_Y, false);
    }

    // The right field's geometry, from its RIGHT_* constants.
    function rightField() as RoundField {
        return new RoundField($.Layout.RIGHT_FIELD_X, $.Layout.RIGHT_FIELD_Y,
            $.Layout.RIGHT_FIELD_RADIUS, $.Layout.RIGHT_RING_RADIUS, $.Layout.RIGHT_RING_PEN,
            $.Layout.RIGHT_ICON_X, $.Layout.RIGHT_ICON_Y, $.Layout.RIGHT_NUMBER_Y, false);
    }

    // The center field's geometry, from its CENTER_* constants.
    function centerField() as RoundField {
        return new RoundField($.Layout.CENTER_FIELD_X, $.Layout.CENTER_FIELD_Y,
            $.Layout.CENTER_FIELD_RADIUS, $.Layout.CENTER_RING_RADIUS, $.Layout.CENTER_RING_PEN,
            $.Layout.CENTER_ICON_X, $.Layout.CENTER_ICON_Y, $.Layout.CENTER_NUMBER_Y, true);
    }

    // The bezel tick table, built on first use, then kept.
    var _bezelTicks as Array<BezelTick>? = null;

    // The 60 bezel ticks, tick i at index i. Shared: never change them.
    function bezelTicks() as Array<BezelTick> {
        var ticks = _bezelTicks;
        if (ticks == null) {
            ticks = new Array<BezelTick>[$.Layout.BEZEL_TICKS];
            for (var i = 0; i < $.Layout.BEZEL_TICKS; i++) {
                ticks[i] = bezelTick(i);
            }
            _bezelTicks = ticks;
        }
        return ticks;
    }

    // Tick i of the bezel ring.
    function bezelTick(i as Number) as BezelTick {
        var tier = i % 15 == 0 ? TICK_QUARTER : (i % 5 == 0 ? TICK_FIFTH : TICK_ORDINARY);
        var inner = tier == TICK_QUARTER ? $.Layout.BEZEL_QUARTER_INNER
            : (tier == TICK_FIFTH ? $.Layout.BEZEL_FIFTH_INNER : $.Layout.BEZEL_INNER);
        var pen = tier == TICK_QUARTER ? $.Layout.BEZEL_QUARTER_PEN
            : (tier == TICK_FIFTH ? $.Layout.BEZEL_FIFTH_PEN : $.Layout.BEZEL_PEN);
        // Double precision, so the exact halves of the design's geometry
        // (305.5 at r 195 and 30 deg at 416x416, for one) stay halves.
        var angle = Math.toRadians((i * $.Layout.BEZEL_TICK_STEP).toDouble());
        var sin = Math.sin(angle);
        var cos = Math.cos(angle);
        return new BezelTick(
            wholePixel($.Layout.CENTER_X + inner * sin), wholePixel($.Layout.CENTER_Y - inner * cos),
            wholePixel($.Layout.CENTER_X + $.Layout.BEZEL_OUTER * sin),
            wholePixel($.Layout.CENTER_Y - $.Layout.BEZEL_OUTER * cos),
            wholePixel($.Layout.CENTER_X + $.Layout.BEZEL_LEAD_INNER * sin),
            wholePixel($.Layout.CENTER_Y - $.Layout.BEZEL_LEAD_INNER * cos),
            pen, tier);
    }

    // A coordinate rounded half up to a whole pixel. drawLine drops the
    // fraction of its endpoints (checked in the simulator, SDK 9.3.0), so
    // the face rounds them itself. The 1e-6 keeps an exact half that double
    // precision puts just below it (110.49999999999997 for 110.5) a half.
    function wholePixel(value as Decimal) as Number {
        return Math.floor(value + 0.5d + 1e-6d).toNumber();
    }
}
}

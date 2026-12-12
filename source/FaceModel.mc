import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;

// The data a frame is computed from. Built by the data reader from the
// watch's clock and sensors; FaceModel never reads them itself.
(:wellface2)
class Snapshot {
    // The clock, read on every update. 0-23, whatever the watch's 12/24 h
    // setting is.
    public var hour as Number;
    public var minute as Number;
    // 0-59 while the face gets per-second updates; null while it is asleep
    // with the screen still lit, and in Always On (no seconds then).
    public var second as Number? = null;
    // Day of month, 1-31, and month, 1-12.
    public var day as Number = 1;
    public var month as Number = 1;
    // The weekday number: 1 = Sunday ... 7 = Saturday.
    public var weekday as Number = 1;
    // The localized weekday name as the watch returns it, or null.
    public var weekdayName as String? = null;

    // The sensors, read while the screen is awake. Null means missing.
    // Watch battery in percent, 0-100.
    public var battery as Number? = null;
    // Body Battery and stress, 0-100.
    public var bb as Number? = null;
    public var stress as Number? = null;
    // Heart rate in bpm, and the lower bounds of heart-rate zones 1-5.
    public var hr as Number? = null;
    public var hrZones as Array<Number>? = null;
    // Steps today and the watch's step goal (its own auto goal, never
    // entered by hand); intensity minutes this week and their weekly goal.
    public var steps as Number? = null;
    public var stepsGoal as Number? = null;
    public var im as Number? = null;
    public var imGoal as Number? = null;

    function initialize(hour as Number, minute as Number) {
        self.hour = hour;
        self.minute = minute;
    }
}

// One drawText: the string, its anchor (x, and y as the line top, never the
// baseline: FaceModel.lineTop), the side it is justified to, the font, the
// tracking (px added between glyphs, not after the last one) and the color.
// An empty string is not drawn.
(:wellface2)
class TextPart {
    public var text as String = "";
    public var x as Number = 0;
    public var y as Number = 0;
    public var justify as Graphics.TextJustification;
    public var font as FontId;
    public var tracking as Number;
    public var color as Number = 0;

    function initialize(font as FontId, justify as Graphics.TextJustification,
            tracking as Number) {
        self.font = font;
        self.justify = justify;
        self.tracking = tracking;
    }
}

// A filled circle (pen 0) or a circle outline.
(:wellface2)
class CirclePart {
    public var x as Number = Layout.CENTER_X;
    public var y as Number = Layout.CENTER_Y;
    public var radius as Number;
    public var pen as Number;
    public var color as Number;

    function initialize(radius as Number, pen as Number, color as Number) {
        self.radius = radius;
        self.pen = pen;
        self.color = color;
    }
}

(:wellface2)
class RectBounds {
    public var x as Number;
    public var y as Number;
    public var width as Number;
    public var height as Number;

    function initialize(x as Number, y as Number, width as Number, height as Number) {
        self.x = x;
        self.y = y;
        self.width = width;
        self.height = height;
    }
}

// A filled rectangle (pen 0) or an outline, with square or rounded corners.
(:wellface2)
class RectPart extends RectBounds {
    public var corner as Number;
    public var pen as Number;
    public var color as Number;

    function initialize(x as Number, y as Number, width as Number, height as Number,
            corner as Number, pen as Number, color as Number) {
        RectBounds.initialize(x, y, width, height);
        self.corner = corner;
        self.pen = pen;
        self.color = color;
    }
}

// The well circle filled through a clip from the snapped level down.
(:wellface2)
class PoolPart {
    public var circle as CirclePart;
    public var clip as RectBounds;

    function initialize(level as Number, color as Number) {
        circle = new CirclePart(Layout.WELL_RADIUS, 0, color);
        clip = new RectBounds(0, level, Layout.SCREEN_WIDTH, Layout.SCREEN_HEIGHT - level);
    }
}

(:wellface2)
class LinePart {
    public var x1 as Number;
    public var y1 as Number;
    public var x2 as Number;
    public var y2 as Number;
    public var pen as Number;
    public var color as Number;

    function initialize(x1 as Number, y1 as Number, x2 as Number, y2 as Number,
            pen as Number, color as Number) {
        self.x1 = x1;
        self.y1 = y1;
        self.x2 = x2;
        self.y2 = y2;
        self.pen = pen;
        self.color = color;
    }
}

// The theme-dependent disc, well, lip and unlit goal ticks. Tick arrays
// run from the foot of each arc toward twelve.
(:wellface2)
class StaticLayer {
    public var background as CirclePart;
    public var well as CirclePart;
    public var lip as CirclePart;
    public var leftTicks as Array<LinePart>;
    public var rightTicks as Array<LinePart>;
    public var leftLit as Array<LinePart>;
    public var rightLit as Array<LinePart>;

    function initialize(theme as Theme) {
        background = new CirclePart(Layout.DISC_RADIUS, 0, theme.background);
        well = new CirclePart(Layout.WELL_RADIUS, 0, theme.well);
        lip = new CirclePart(Layout.LIP_RADIUS, Layout.LIP_PEN, theme.lip);
        leftTicks = FaceModel.goalTicks(-1, theme.track, Layout.UNLIT_TICK_INNER_RADIUS,
            Layout.UNLIT_TICK_OUTER_RADIUS);
        rightTicks = FaceModel.goalTicks(1, theme.track, Layout.UNLIT_TICK_INNER_RADIUS,
            Layout.UNLIT_TICK_OUTER_RADIUS);
        leftLit = FaceModel.goalTicks(-1, theme.accent, Layout.LIT_TICK_INNER_RADIUS,
            Layout.LIT_TICK_OUTER_RADIUS);
        rightLit = FaceModel.goalTicks(1, theme.accent, Layout.LIT_TICK_INNER_RADIUS,
            Layout.LIT_TICK_OUTER_RADIUS);
    }
}

// One glyph, positioned at the anchor the design draws its icon around.
(:wellface2)
class IconPart {
    public var kind as IconKind;
    public var x as Number = 0;
    public var y as Number;
    public var color as Number = 0;

    function initialize(kind as IconKind, y as Number) {
        self.kind = kind;
        self.y = y;
    }
}

(:wellface2)
class BbReadoutPart {
    public var number as TextPart = new TextPart(FONT_BODY_BATTERY, Graphics.TEXT_JUSTIFY_LEFT, 0);
    public var bolt as IconPart;
    // The waterline reserves these bounds even when neither capsule piece draws.
    public var capsuleBounds as RectBounds;
    public var capsuleFill as RectPart? = null;
    public var capsuleOutline as RectPart? = null;

    function initialize(bounds as RectBounds, boltY as Number) {
        capsuleBounds = bounds;
        bolt = new IconPart(ICON_BOLT, boltY);
    }
}

(:wellface2)
class GoalArcPart {
    public var number as TextPart = new TextPart(FONT_TEXT, Graphics.TEXT_JUSTIFY_LEFT, 0);
    public var anchorX as Number;
    public var endAligned as Boolean;
    // A missing or nonpositive goal leaves the number alone.
    public var icon as IconPart? = null;

    function initialize(anchorX as Number, endAligned as Boolean) {
        self.anchorX = anchorX;
        self.endAligned = endAligned;
    }
}

// How many ticks to light from the foot of each arc. Kept apart from both
// the unlit ticks and the goal numbers and icons because only a count
// change needs to rebuild the static buffer (Q74).
(:wellface2)
class LitTicksPart {
    public var left as Number;
    public var right as Number;

    function initialize(left as Number, right as Number) {
        self.left = left;
        self.right = right;
    }
}

// The high-power frame: what to draw. FaceModel fills in every member and
// updates a frame and its existing parts in place.
(:wellface2)
class Frame {
    public var staticLayer as StaticLayer;
    public var leftArc as GoalArcPart = new GoalArcPart(Layout.STEPS_X, false);
    public var rightArc as GoalArcPart = new GoalArcPart(Layout.IM_X, true);
    public var litTicks as LitTicksPart = new LitTicksPart(0, 0);
    public var pool as PoolPart? = null;
    public var waterline as Array<RectPart> = [] as Array<RectPart>;
    public var bbReadout as BbReadoutPart;
    public var leftBubble as BubblePart;
    public var rightBubble as BubblePart;
    public var secondBubbleParts as Number;
    public var topReadout as BatteryPart = new BatteryPart();
    // HH:MM as one string in the Time font, centered on the face: the
    // font's fixed digit and colon cells place each glyph.
    public var time as TextPart = new TextPart(FONT_TIME, Graphics.TEXT_JUSTIFY_CENTER, 0);
    // The two-digit seconds beside the minutes, or none ("") without a
    // second. Drawn on their own, so the time never moves.
    public var seconds as TextPart = new TextPart(FONT_SMALL, Graphics.TEXT_JUSTIFY_LEFT, 0);
    // The weekday and the dd/mm after it, one group centered on the face.
    public var weekday as TextPart =
        new TextPart(FONT_TEXT, Graphics.TEXT_JUSTIFY_LEFT, Layout.DATE_TRACKING);
    public var date as TextPart =
        new TextPart(FONT_TEXT, Graphics.TEXT_JUSTIFY_LEFT, Layout.DATE_TRACKING);

    function initialize(staticLayer as StaticLayer, bbReadout as BbReadoutPart,
            config as ResolvedFaceConfig) {
        self.staticLayer = staticLayer;
        self.bbReadout = bbReadout;
        var theme = config.theme;
        var leftIcon = Metrics.bubbleIcon(FaceConfigs.DEFAULT_METRICS[FIELD_LEFT_BUBBLE]) as IconKind;
        var rightIcon = Metrics.bubbleIcon(FaceConfigs.DEFAULT_METRICS[FIELD_RIGHT_BUBBLE]) as IconKind;
        leftBubble = new BubblePart(Layout.HR_CENTER_X, Layout.HR_CENTER_Y, leftIcon, theme);
        rightBubble = new BubblePart(Layout.STRESS_CENTER_X, Layout.STRESS_CENTER_Y, rightIcon, theme);
        secondBubbleParts = RefreshPlan.secondBubbleParts(config);
    }
}

// The Always On frame (Q67, Q68): the time and the date only, on black, in
// the AOD ink, all moved by the burn-in shift of the current minute.
(:wellface2)
class AodFrame {
    public var time as TextPart = new TextPart(FONT_TIME, Graphics.TEXT_JUSTIFY_CENTER, 0);
    public var weekday as TextPart =
        new TextPart(FONT_TEXT, Graphics.TEXT_JUSTIFY_LEFT, Layout.DATE_TRACKING);
    public var date as TextPart =
        new TextPart(FONT_TEXT, Graphics.TEXT_JUSTIFY_LEFT, Layout.DATE_TRACKING);
    // The burn-in shift already applied to the parts above, in px.
    public var offsetX as Number = 0;
    public var offsetY as Number = 0;

    function initialize() {
    }
}

// One field's circular long-press area and the Garmin page it opens (Q71).
(:wellface2)
class LongPressTarget {
    public var field as Field;
    public var x as Number;
    public var y as Number;
    public var radius as Number;
    public var complication as Complications.Type;

    function initialize(field as Field, x as Number, y as Number, radius as Number,
            complication as Complications.Type) {
        self.field = field;
        self.x = x;
        self.y = y;
        self.radius = radius;
        self.complication = complication;
    }
}

// Pure logic: everything the face shows is decided here, from a snapshot
// and a resolved face config, with integer math only. This is the face's
// only test seam.
(:wellface2)
module FaceModel {
    const AOD_BLACK = Graphics.COLOR_BLACK;
    // Indexed by the weekday number - 1 (1 = Sunday).
    const ENGLISH_WEEKDAYS = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"] as Array<String>;
    const MINUTES_PER_HOUR = 60;
    const CAPSULE_TOP = Layout.HR_CENTER_Y + Layout.BUBBLE_RADIUS;
    const CAPSULE_BOTTOM = CAPSULE_TOP + Layout.BB_CAPSULE_HEIGHT;

    // Indexed by Field. The geometry stays with the field when its metric changes.
    const TARGET_CENTERS = [
        [Layout.STEPS_TARGET_X, Layout.STEPS_TARGET_Y],
        [Layout.IM_TARGET_X, Layout.IM_TARGET_Y],
        [Layout.HR_CENTER_X, Layout.HR_CENTER_Y],
        [Layout.STRESS_CENTER_X, Layout.STRESS_CENTER_Y],
        [Layout.BB_TARGET_X, Layout.BB_TARGET_Y]
    ] as Array<Array<Number> >;

    // Base letters for U+00C0-U+00FF and U+0100-U+017F, one per code point;
    // "?" means no base letter in A-Z (for example AE, the multiplication
    // sign, thorn, sharp s, IJ, OE). Letters with a stroke fold to their
    // base letter too (D for the Vietnamese D with stroke).
    const LATIN_1_BASE = "AAAAAA?CEEEEIIIIDNOOOOO?OUUUUY??AAAAAA?CEEEEIIIIDNOOOOO?OUUUUY?Y";
    const LATIN_EXTENDED_A_BASE =
        "AAAAAACCCCCCCCDDDDEEEEEEEEEEGGGGGGGGHHHHIIIIIIIIII??JJKK?LLLLLLLLLL" +
        "NNNNNN?NNOOOOOO??RRRRRRSSSSSSSSTTTTTTUUUUUUUUUUUUWWYYYZZZZZZS";

    // The seconds' text for each second, made once, so a per-second update
    // never allocates one.
    const SECONDS = [
        "00", "01", "02", "03", "04", "05", "06", "07", "08", "09",
        "10", "11", "12", "13", "14", "15", "16", "17", "18", "19",
        "20", "21", "22", "23", "24", "25", "26", "27", "28", "29",
        "30", "31", "32", "33", "34", "35", "36", "37", "38", "39",
        "40", "41", "42", "43", "44", "45", "46", "47", "48", "49",
        "50", "51", "52", "53", "54", "55", "56", "57", "58", "59"
    ] as Array<String>;

    // The face config to draw: the named theme (the default theme for an
    // unknown name, Themes.named) and the metric of every field.
    function resolve(config as FaceConfig) as ResolvedFaceConfig {
        var count = FaceConfigs.DEFAULT_METRICS.size();
        var metrics = new Array<Metric>[count];
        for (var field = 0; field < count; field++) {
            metrics[field] = config.metricOf(field as Field);
        }
        return new ResolvedFaceConfig(Themes.named(config.themeName), metrics);
    }

    function readPlan(config as ResolvedFaceConfig, inAod as Boolean) as ReadPlan {
        var plan = new ReadPlan(inAod);
        if (!inAod) {
            plan.readBattery = Metrics.isWatchBattery(config.metricOf(FIELD_TOP_READOUT));
            for (var field = 0; field < FaceConfigs.DEFAULT_METRICS.size(); field++) {
                var metric = config.metricOf(field as Field);
                if (field == FIELD_TOP_READOUT || Metrics.isWatchBattery(metric)) {
                    continue;
                }
                if ((field == FIELD_LEFT_BUBBLE || field == FIELD_RIGHT_BUBBLE)
                        && Metrics.bubbleIcon(metric) == null) {
                    continue;
                }
                var reads = Metrics.readsEverySecond(metric) ? plan.everySecond : plan.everyMinute;
                if (reads.indexOf(metric) < 0) {
                    reads.add(metric);
                }
            }
        }
        return plan;
    }

    function longPressTargets(config as ResolvedFaceConfig) as Array<LongPressTarget> {
        var targets = new Array<LongPressTarget>[TARGET_CENTERS.size()];
        var radius = Layout.BUBBLE_RADIUS + Layout.TARGET_PADDING;
        for (var i = 0; i < targets.size(); i++) {
            var field = i as Field;
            var center = TARGET_CENTERS[i];
            targets[i] = new LongPressTarget(field, center[0], center[1], radius,
                Metrics.complication(config.metricOf(field)));
        }
        return targets;
    }

    // The target at a touch point, including its edge, or null on a miss.
    function longPressTarget(x as Number, y as Number, config as ResolvedFaceConfig)
            as LongPressTarget? {
        var targets = longPressTargets(config);
        for (var i = 0; i < targets.size(); i++) {
            var target = targets[i];
            var dx = x - target.x;
            var dy = y - target.y;
            if (dx * dx + dy * dy <= target.radius * target.radius) {
                return target;
            }
        }
        return null;
    }

    // The high-power frame for a snapshot and a resolved face config, all of
    // it computed.
    function compute(snapshot as Snapshot, config as ResolvedFaceConfig) as Frame {
        return update(null, snapshot, config, CHANGE_ALL);
    }

    (:wellface2)
    function drawBudget(frame as Frame or AodFrame) as DrawBudget {
        // One text call for time and one for each of the two tracked date parts.
        var clock = textCalls(frame.time) + textCalls(frame.weekday) + textCalls(frame.date);
        if (frame instanceof AodFrame) {
            return new DrawBudget(1, clock, 0);
        }
        var layer = frame.staticLayer;
        // Clear and three circles, then every unlit tick and the currently lit ticks.
        var staticCalls = 4 + layer.leftTicks.size() + layer.rightTicks.size()
            + frame.litTicks.left + frame.litTicks.right;
        var minuteCalls = clock + textCalls(frame.leftArc.number) + textCalls(frame.rightArc.number)
            + iconCalls(frame.leftArc.icon) + iconCalls(frame.rightArc.icon)
            + textCalls(frame.bbReadout.number) + iconCalls(frame.bbReadout.bolt)
            + rectCalls(frame.bbReadout.capsuleFill) + rectCalls(frame.bbReadout.capsuleOutline)
            + frame.waterline.size();
        if (frame.pool != null) {
            minuteCalls += 3; // Set clip, fill the circle, restore clip.
        }
        var battery = frame.topReadout;
        minuteCalls += iconCalls(battery.icon) + textCalls(battery.number)
            + rectCalls(battery.fill) + battery.dashes.size();

        var left = bubbleCalls(frame.leftBubble);
        var right = bubbleCalls(frame.rightBubble);
        var secondBubbles = frame.secondBubbleParts;
        var secondCalls = textCalls(frame.seconds);
        if ((secondBubbles & PART_HR) != 0) {
            secondCalls += left;
        } else {
            minuteCalls += left;
        }
        if ((secondBubbles & PART_STRESS) != 0) {
            secondCalls += right;
        } else {
            minuteCalls += right;
        }
        return new DrawBudget(staticCalls, minuteCalls, secondCalls);
    }

    (:wellface2)
    function textCalls(part as TextPart) as Number {
        return part.text.length() > 0 ? 1 : 0;
    }

    (:wellface2)
    function iconCalls(part as IconPart?) as Number {
        return part == null ? 0 : 1;
    }

    (:wellface2)
    function rectCalls(part as RectPart?) as Number {
        return part == null ? 0 : 1;
    }

    (:wellface2)
    function bubbleCalls(bubble as BubblePart) as Number {
        // The moat, optional circles and progress, and the glyph and number.
        return 1 + (bubble.track == null ? 0 : 1) + (bubble.fill == null ? 0 : 1)
            + (bubble.sweep > 0 ? 1 : 0) + iconCalls(bubble.icon) + textCalls(bubble.number);
    }

    // The high-power frame for a snapshot and a resolved face config,
    // recomputing only what `changes` (ChangeKind bits) can change: the
    // clock sets the time and the date, the second sets the seconds, and
    // minute data sets the goals, pool, waterline and battery. The bubbles
    // follow the cadence of their mapped metrics.
    // `previous` is updated in place and returned; without one, a new frame
    // is computed in full. The result equals compute(snapshot, config)
    // provided `changes` covers every change since `previous` was computed
    // for the same face config (a new face config needs a null previous).
    // A change of the second alone sets the seconds' text and touches
    // nothing else (Q41, Q44).
    function update(previous as Frame?, snapshot as Snapshot, config as ResolvedFaceConfig,
            changes as Number) as Frame {
        if (previous != null && changes == CHANGE_SECOND) {
            previous.seconds.text = secondsText(snapshot.second);
            return previous;
        }
        var frame = previous;
        if (frame == null) {
            frame = newFrame(config);
            changes = CHANGE_ALL;
        }
        var parts = RefreshPlan.invalidatedForBubbles(changes, frame.secondBubbleParts);
        if ((parts & PART_TIME) != 0) {
            frame.time.text = timeText(snapshot);
        }
        if ((parts & PART_DATE) != 0) {
            setDate(frame.weekday, frame.date, snapshot, 0);
        }
        if ((parts & PART_SECONDS) != 0) {
            frame.seconds.text = secondsText(snapshot.second);
        }
        // Each goal readout and its static tick count are invalidated together.
        if ((parts & PART_LEFT_ARC) != 0) {
            frame.litTicks.left = setGoalArc(frame.leftArc, snapshot,
                config.metricOf(FIELD_LEFT_ARC), config.theme);
        }
        if ((parts & PART_RIGHT_ARC) != 0) {
            frame.litTicks.right = setGoalArc(frame.rightArc, snapshot,
                config.metricOf(FIELD_RIGHT_ARC), config.theme);
        }
        // All three parts share the mapped reading and the reserved capsule box.
        if ((parts & (PART_POOL | PART_WATERLINE | PART_BB_READOUT)) != 0) {
            var value = Metrics.poolValue(config.metricOf(FIELD_POOL), snapshot);
            setPoolParts(frame, value, config.theme);
        }
        if ((parts & PART_HR) != 0) {
            setBubble(frame.leftBubble, config.metricOf(FIELD_LEFT_BUBBLE), snapshot, config.theme);
        }
        if ((parts & PART_STRESS) != 0) {
            setBubble(frame.rightBubble, config.metricOf(FIELD_RIGHT_BUBBLE), snapshot, config.theme);
        }
        if ((parts & PART_BATTERY) != 0) {
            var battery = Metrics.batteryValue(config.metricOf(FIELD_TOP_READOUT), snapshot);
            setBattery(frame.topReadout, battery, config.theme);
        }
        return frame;
    }

    (:wellface2)
    function setBattery(part as BatteryPart, value as Number?, theme as Theme) as Void {
        var color = theme.gray;
        if (value != null && value <= Layout.BATTERY_RED_END) {
            color = theme.red;
        } else if (value != null && value <= Layout.BATTERY_ORANGE_END) {
            color = theme.orange;
        }
        var number = part.number;
        number.text = value == null ? "" : value.format("%d") + "%";
        number.color = color;
        var textOffset = Layout.BATTERY_WIDTH + Layout.BATTERY_NUB_WIDTH + Layout.BATTERY_TEXT_GAP;
        var dashStep = Layout.BATTERY_DASH_WIDTH + Layout.BATTERY_DASH_GAP;
        var inkRight = Layout.BATTERY_DASH_COUNT * dashStep - Layout.BATTERY_DASH_GAP;
        if (value != null) {
            var percentAdvance = FontCatalog.entry(FONT_SMALL).widths['%'] as Number;
            inkRight = trackedWidth(number.text, FONT_SMALL, 0) - percentAdvance
                + Wellface2Fonts.SMALL_PERCENT_INK_RIGHT;
        }
        // Center from the outside edge of the outline pen to the last pixel
        // of the label, keeping the quarter-pixel term until the final round.
        var x = (4 * Layout.CENTER_X - 2 * (textOffset + inkRight) + Layout.BATTERY_PEN + 2) / 4;
        part.icon.x = x + Layout.BATTERY_WIDTH / 2;
        part.icon.color = color;
        number.x = x + textOffset;
        part.dashes = [] as Array<RectPart>;
        part.fill = null;
        if (value == null) {
            for (var i = 0; i < Layout.BATTERY_DASH_COUNT; i++) {
                part.dashes.add(new RectPart(number.x + i * dashStep,
                    Layout.BATTERY_BASELINE_Y - Layout.BATTERY_DASH_RISE,
                    Layout.BATTERY_DASH_WIDTH, Layout.BATTERY_DASH_HEIGHT, 0, 0, color));
            }
        } else {
            var inset = Layout.BATTERY_FILL_INSET;
            var percent = Layout.PERCENT_MAX;
            var fillWidth = ((Layout.BATTERY_WIDTH - 2 * inset) * value + percent / 2) / percent;
            if (fillWidth < Layout.BATTERY_MIN_FILL) {
                fillWidth = Layout.BATTERY_MIN_FILL;
            }
            part.fill = new RectPart(x + inset, Layout.BATTERY_Y - Layout.BATTERY_HEIGHT / 2 + inset,
                fillWidth, Layout.BATTERY_HEIGHT - 2 * inset, 0, 0, color);
        }
    }

    (:wellface2)
    function setBubble(bubble as BubblePart, metric as Metric, snapshot as Snapshot,
            theme as Theme) as Void {
        var kind = Metrics.bubbleIcon(metric);
        var value = Metrics.bubbleValue(metric, snapshot);
        bubble.icon.kind = kind == null ? bubble.defaultIcon : kind;
        bubble.number.text = formatGoalValue(value);
        if (bubble.icon.kind == ICON_HEART) {
            setHeartRate(bubble, value, snapshot.hrZones, theme);
        } else {
            setStress(bubble, value, theme);
        }
    }

    (:wellface2)
    function setHeartRate(bubble as BubblePart, value as Number?, bounds as Array<Number>?,
            theme as Theme) as Void {
        var zone = 0;
        if (value != null && bounds != null) {
            while (zone < bounds.size() && zone < theme.zones.size() && value >= bounds[zone]) {
                zone++;
            }
        }
        var color = zone == 0 ? theme.gray : theme.zones[zone - 1];
        bubble.sweep = Layout.TURN * 10 * zone / theme.zones.size();
        bubble.progressColor = color;
        bubble.icon.color = color;
    }

    (:wellface2)
    function setStress(bubble as BubblePart, value as Number?, theme as Theme) as Void {
        var critical = value != null && value > Layout.STRESS_THRESHOLDS[1];
        var color = theme.accent;
        if (value == null) {
            bubble.icon.kind = ICON_STRESS_FLAT;
            color = theme.gray;
        } else if (value > Layout.STRESS_THRESHOLDS[0]) {
            color = theme.orange;
        }
        if (critical) {
            bubble.track = null;
            // The red disc's measured fillCircle edge extends about 1 px
            // beyond the requested radius on both Wellface 2 devices.
            bubble.fill = bubble.centeredCircle(
                Layout.STRESS_FILL_RADIUS - Layout.STRESS_FILL_RASTER_INSET, 0, theme.red);
        } else {
            bubble.fill = null;
            if (bubble.track == null) {
                bubble.track = bubble.centeredCircle(Layout.BUBBLE_RING_RADIUS,
                    Layout.BUBBLE_RING_PEN, theme.track);
            }
        }
        bubble.sweep = value == null || critical ? 0 : Layout.TURN * 10 * value / Layout.PERCENT_MAX;
        bubble.progressColor = color;
        bubble.icon.color = critical ? theme.ink : color;
        bubble.number.color = critical ? theme.ink : theme.white;
    }

    function setPoolParts(frame as Frame, value as Number?, theme as Theme) as Void {
        var level = value == null ? null : poolLevel(value);
        var critical = value != null && value <= Layout.BB_RED_END;
        var low = value != null && value <= Layout.BB_ORANGE_END;
        var readiness = critical ? theme.red : (low ? theme.orange : theme.accent);
        frame.pool = level == null ? null : new PoolPart(level, theme.pool);
        var readout = frame.bbReadout;
        frame.waterline = level == null || critical ? [] as Array<RectPart>
            : waterlinePieces(level, readout.capsuleBounds, readiness);

        var number = readout.number;
        number.text = value == null ? "--" : value.format("%d");
        var boltSpace = Layout.BOLT_CELL + Layout.BOLT_GAP;
        var group = trackedWidth(number.text, number.font, number.tracking) + boltSpace;
        // Half up on the group's start, which is a whole or half pixel.
        var start = (2 * Layout.BB_CENTER_X - group + 1) / 2;
        number.x = start + boltSpace;
        readout.bolt.x = start + Layout.BOLT_CENTER_INSET;
        number.color = value == null ? theme.white : (critical ? theme.ink : readiness);
        readout.bolt.color = value == null ? theme.gray : number.color;

        var box = readout.capsuleBounds;
        var corner = box.height / 2;
        readout.capsuleFill = low ? new RectPart(box.x, box.y, box.width, box.height,
            corner, 0, critical ? theme.red : theme.well) : null;
        // Center the 2 px outline 1 px in so it stays inside the reserved box.
        readout.capsuleOutline = low && !critical
            ? new RectPart(box.x + 1, box.y + 1, box.width - 2, box.height - 2,
                corner - 1, 2, theme.orange) : null;
    }

    function poolLevel(value as Number) as Number {
        var percent = Layout.PERCENT_MAX;
        var step = Layout.LEVEL_STEP;
        var raw = Layout.POOL_EMPTY_Y * percent
            - value * (Layout.POOL_EMPTY_Y - Layout.POOL_FULL_Y);
        var units = percent * step;
        var rounded = step * ((raw + units / 2) / units);

        // In doubled pixels, the 3 px band has an exact half-width.
        var clearance = Layout.WATERLINE_PEN + 2 * Layout.WATERLINE_BUBBLE_GUARD;
        if (2 * (rounded - CAPSULE_TOP).abs() < clearance) {
            return snapAway(raw, CAPSULE_TOP, clearance);
        }
        if (2 * (rounded - CAPSULE_BOTTOM).abs() < clearance) {
            return snapAway(raw, CAPSULE_BOTTOM, clearance);
        }
        return rounded;
    }

    function snapAway(raw as Number, edge as Number, clearance as Number) as Number {
        var step = Layout.LEVEL_STEP;
        var grid = 2 * step;
        if (raw < edge * Layout.PERCENT_MAX) {
            return step * ((2 * edge - clearance) / grid);
        }
        return step * ((2 * edge + clearance + grid - 1) / grid);
    }

    function waterlinePieces(level as Number, box as RectBounds, color as Number)
            as Array<RectPart> {
        var pen = Layout.WATERLINE_PEN;
        var top = level - pen / 2;
        var bottom = top + pen;
        var radius = Layout.WELL_RADIUS;
        // The nominal chord is at level + pen / 2, inset 1 px. Also limit
        // the span to the chord at the rectangle's actual bottom corners.
        var nominalDy = 2 * (level - Layout.CENTER_Y) + pen;
        var nominalHalf = (floorRoot(4 * radius * radius - nominalDy * nominalDy, 2 * radius) - 2) / 2;
        var bottomDy = bottom - Layout.CENTER_Y;
        var bottomHalf = floorRoot(radius * radius - bottomDy * bottomDy, radius);
        var half = nominalHalf < bottomHalf ? nominalHalf : bottomHalf;
        var start = Layout.CENTER_X - half;
        var right = Layout.CENTER_X + half;

        // The gaps are ordered from the left bubble to the capsule to the
        // right bubble. Carry the first available pixel through each gap.
        var pieces = [] as Array<RectPart>;
        start = breakAtBubble(pieces, start, right, top, Layout.HR_CENTER_X, Layout.HR_CENTER_Y, color);
        if (bottom >= box.y && top <= box.y + box.height) {
            addWaterlinePiece(pieces, start, right, box.x - Layout.WATERLINE_GAP, top, color);
            var gapEnd = box.x + box.width + Layout.WATERLINE_GAP;
            start = start > gapEnd ? start : gapEnd;
        }
        start = breakAtBubble(pieces, start, right, top, Layout.STRESS_CENTER_X,
            Layout.STRESS_CENTER_Y, color);
        addWaterlinePiece(pieces, start, right, right, top, color);
        return pieces;
    }

    function breakAtBubble(pieces as Array<RectPart>, start as Number, right as Number,
            top as Number, x as Number, y as Number, color as Number) as Number {
        var bottom = top + Layout.WATERLINE_PEN;
        var distance = top > y ? top - y : (bottom < y ? y - bottom : 0);
        if (distance > Layout.BUBBLE_RADIUS + Layout.WATERLINE_BUBBLE_GUARD) {
            return start;
        }
        var radius = Layout.BUBBLE_RADIUS + Layout.WATERLINE_GAP;
        var square = radius * radius - distance * distance;
        var half = floorRoot(square, radius);
        // Round the gap outward on both ends to preserve the clearance.
        if (half * half < square) {
            half++;
        }
        addWaterlinePiece(pieces, start, right, x - half, top, color);
        return start > x + half ? start : x + half;
    }

    function addWaterlinePiece(pieces as Array<RectPart>, start as Number, right as Number,
            end as Number, top as Number, color as Number) as Void {
        var width = (end < right ? end : right) - start;
        if (width >= Layout.WATERLINE_MIN_PIECE) {
            pieces.add(new RectPart(start, top, width, Layout.WATERLINE_PEN, 0, 0, color));
        }
    }

    // Floor of the square root, with an inclusive upper bound.
    function floorRoot(square as Number, bound as Number) as Number {
        var low = 0;
        var high = bound + 1;
        while (high - low > 1) {
            var middle = (low + high) / 2;
            if (middle * middle <= square) {
                low = middle;
            } else {
                high = middle;
            }
        }
        return low;
    }

    function newBbReadout() as BbReadoutPart {
        var widths = FontCatalog.entry(FONT_BODY_BATTERY).widths;
        var widest = 0;
        for (var digit = '0'.toNumber(); digit <= '9'.toNumber(); digit++) {
            var width = widths[digit.toChar()];
            if (width != null && width > widest) {
                widest = width;
            }
        }
        // Two of the widest digit plus the bolt and padding, rounded out
        // from the center to reserve a symmetric integer box at every value.
        var half = widest + (Layout.BOLT_CELL + Layout.BOLT_GAP + 1) / 2 + Layout.BB_CAPSULE_PADDING;
        var bounds = new RectBounds(Layout.BB_CENTER_X - half, CAPSULE_TOP, 2 * half,
            Layout.BB_CAPSULE_HEIGHT);
        var centerY = CAPSULE_TOP + Layout.BB_CAPSULE_HEIGHT / 2;
        var readout = new BbReadoutPart(bounds, centerY);
        readout.number.y = lineTop(centerY + Layout.BB_BASELINE_DROP, FONT_BODY_BATTERY);
        return readout;
    }

    // A new frame with everything set that only the face config decides:
    // the static layer and where the time, seconds and date are anchored,
    // and their colors.
    function newFrame(config as ResolvedFaceConfig) as Frame {
        var theme = config.theme;
        var frame = new Frame(new StaticLayer(theme), newBbReadout(), config);
        frame.time.x = Layout.CENTER_X;
        frame.time.y = lineTop(Layout.TIME_BASELINE_Y, FONT_TIME);
        frame.time.color = theme.accent;
        frame.seconds.x = Layout.SECONDS_X;
        frame.seconds.y = lineTop(Layout.SECONDS_BASELINE_Y, FONT_SMALL);
        frame.seconds.color = theme.seconds;
        frame.weekday.y = lineTop(Layout.DATE_BASELINE_Y, FONT_TEXT);
        frame.weekday.color = theme.accent;
        frame.date.y = frame.weekday.y;
        frame.date.color = theme.white;
        frame.leftArc.number.y = lineTop(Layout.GOAL_BASELINE_Y, FONT_TEXT);
        frame.rightArc.number.y = frame.leftArc.number.y;
        frame.leftArc.number.color = theme.white;
        frame.rightArc.number.color = theme.white;
        return frame;
    }

    function goalTicks(side as Number, color as Number, inner as Number, outer as Number)
            as Array<LinePart> {
        // drawLine adds a round cap past each endpoint. Inset the
        // centerline so the painted span matches the design's butt caps.
        var cap = Layout.TICK_PEN / 2;
        var ticks = new Array<LinePart>[Layout.TICK_COUNT];
        for (var i = 0; i < ticks.size(); i++) {
            var direction = Layout.TICK_DIRECTIONS[i];
            var dx = side * direction[0];
            var dy = -direction[1];
            ticks[i] = new LinePart(
                tickCoordinate(Layout.CENTER_X, inner + cap, dx),
                tickCoordinate(Layout.CENTER_Y, inner + cap, dy),
                tickCoordinate(Layout.CENTER_X, outer - cap, dx),
                tickCoordinate(Layout.CENTER_Y, outer - cap, dy),
                Layout.TICK_PEN, color);
        }
        return ticks;
    }

    // Round the absolute position half up, with the same rule on both arcs.
    function tickCoordinate(center as Number, radius as Number, direction as Number) as Number {
        var scale = Layout.TICK_DIRECTION_SCALE;
        return (center * scale + radius * direction + scale / 2) / scale;
    }

    // Updates the readout and returns the count for its arc in the static buffer.
    function setGoalArc(arc as GoalArcPart, snapshot as Snapshot, metric as Metric,
            theme as Theme) as Number {
        var value = Metrics.goalValue(metric, snapshot);
        var goal = Metrics.goal(metric, snapshot);
        var number = arc.number;
        number.text = formatGoalValue(value);
        var width = trackedWidth(number.text, number.font, number.tracking);
        // Compute the leading position explicitly. On the simulator
        // right justification shifts the same bitmap glyphs 1 px right.
        number.x = arc.endAligned ? arc.anchorX - width : arc.anchorX;
        if (goal == null || goal <= 0) {
            arc.icon = null;
            return 0;
        }

        var lit = goalTickCount(value, goal);
        var icon = arc.icon;
        if (icon == null) {
            var kind = Metrics.goalIcon(metric);
            if (kind == null) {
                return lit;
            }
            icon = new IconPart(kind, Layout.GOAL_ICON_Y);
            arc.icon = icon;
        }
        icon.x = arc.endAligned ? number.x - Layout.GOAL_ICON_GAP
            : number.x + width + Layout.GOAL_ICON_GAP;
        icon.color = lit == Layout.TICK_COUNT ? theme.accent : theme.gray;
        return lit;
    }

    // A positive goal lights one tick per completed fifteenth (Q61/Q66).
    function goalTickCount(value as Number?, goal as Number) as Number {
        if (value == null || value <= 0) {
            return 0;
        }
        if (value >= goal) {
            return Layout.TICK_COUNT;
        }
        return (value.toLong() * Layout.TICK_COUNT / goal).toNumber();
    }

    function formatGoalValue(value as Number?) as String {
        if (value == null) {
            return "--";
        }
        var digits = value.format("%d");
        var firstDigit = value < 0 ? 1 : 0;
        var end = digits.length();
        var groups = "";
        while (end - firstDigit > 3) {
            groups = "." + digits.substring(end - 3, end) + groups;
            end -= 3;
        }
        return digits.substring(0, end) + groups;
    }

    // The Always On frame for a snapshot and a resolved face config:
    // `previous` itself unless `changes` (ChangeKind bits) hold a clock
    // change, the only one that touches it, else a new one. A new face
    // config needs a null previous.
    function updateAod(previous as AodFrame?, snapshot as Snapshot,
            config as ResolvedFaceConfig, changes as Number) as AodFrame {
        if (previous != null && (changes & CHANGE_CLOCK) == 0) {
            return previous;
        }
        return computeAod(snapshot, config);
    }

    // The Always On frame for the snapshot's clock: the awake time and date
    // at their awake places, in the AOD ink, moved by the burn-in shift of
    // the minute, path[(hours x 60 + minutes) mod 32] (Q68). No sensor value
    // and, of the face config, only the theme is used.
    function computeAod(snapshot as Snapshot, config as ResolvedFaceConfig) as AodFrame {
        var frame = new AodFrame();
        var offset = aodOffset(snapshot.hour, snapshot.minute);
        frame.offsetX = offset[0];
        frame.offsetY = offset[1];
        var ink = config.theme.aod;
        frame.time.text = timeText(snapshot);
        frame.time.x = Layout.CENTER_X + frame.offsetX;
        frame.time.y = lineTop(Layout.TIME_BASELINE_Y, FONT_TIME) + frame.offsetY;
        frame.time.color = ink;
        frame.weekday.y = lineTop(Layout.DATE_BASELINE_Y, FONT_TEXT) + frame.offsetY;
        frame.weekday.color = ink;
        frame.date.y = frame.weekday.y;
        frame.date.color = ink;
        setDate(frame.weekday, frame.date, snapshot, frame.offsetX);
        return frame;
    }

    // The burn-in shift [x, y] in px for a time of day: one step of the
    // 32-step staircase loop each minute (Layout.AOD_OFFSETS).
    function aodOffset(hour as Number, minute as Number) as Array<Number> {
        var path = Layout.AOD_OFFSETS;
        return path[(hour * MINUTES_PER_HOUR + minute) % path.size()];
    }

    // The line top that puts a font's baseline at `baseline`: drawText
    // takes the line top, the design places text on its baseline, and the
    // two are the font's base apart. The one baseline-to-top conversion of
    // the model.
    function lineTop(baseline as Number, font as FontId) as Number {
        return baseline - FontCatalog.entry(font).base;
    }

    // Always 24 h with a leading zero, for example "08:42" (Q58).
    function timeText(snapshot as Snapshot) as String {
        return snapshot.hour.format("%02d") + ":" + snapshot.minute.format("%02d");
    }

    // The seconds as two digits, from the fixed table; a second outside
    // 0-59 is clamped to it. None ("") without a second (Q58).
    function secondsText(second as Number?) as String {
        if (second == null) {
            return "";
        }
        return SECONDS[clamp(second, 0, SECONDS.size() - 1)];
    }

    // Sets the weekday's and the dd/mm's texts (dateParts) and places them
    // as one group: the weekday, the date gap, then the dd/mm, centered on
    // the face's center moved by `dx`, its left end rounded half up as in
    // the design.
    function setDate(weekday as TextPart, date as TextPart, snapshot as Snapshot, dx as Number)
            as Void {
        var parts = dateParts(snapshot);
        weekday.text = parts[0];
        date.text = parts[1];
        var weekdayWidth = trackedWidth(weekday.text, FONT_TEXT, Layout.DATE_TRACKING);
        var group = weekdayWidth + Layout.DATE_GAP
            + trackedWidth(date.text, FONT_TEXT, Layout.DATE_TRACKING);
        // half_up(center + dx - group / 2) = floor((2 (center + dx) - group + 1) / 2),
        // and the numerator is positive.
        weekday.x = (2 * (Layout.CENTER_X + dx) - group + 1) / 2;
        date.x = weekday.x + weekdayWidth + Layout.DATE_GAP;
    }

    // The date's two texts: the weekday and the date as dd/mm (each with a
    // leading zero, whatever the watch's date format). The weekday is the
    // watch's name folded to A-Z (foldWeekday) in its usual short form
    // (shortenVietnamese); a name that is missing or empty, that cannot be
    // folded, that the Text font cannot draw, or that would make the group
    // wider than its limit (Q58) falls back to the English abbreviation of
    // the weekday number.
    function dateParts(snapshot as Snapshot) as Array<String> {
        var dayMonth = snapshot.day.format("%02d") + "/" + snapshot.month.format("%02d");
        var name = foldWeekday(snapshot.weekdayName);
        if (name != null) {
            name = shortenVietnamese(name);
            if (name.length() > 0 && drawable(name, FONT_TEXT)
                    && trackedWidth(name, FONT_TEXT, Layout.DATE_TRACKING) + Layout.DATE_GAP
                        + trackedWidth(dayMonth, FONT_TEXT, Layout.DATE_TRACKING)
                        <= Layout.DATE_WIDTH_LIMIT) {
                return [name, dayMonth] as Array<String>;
            }
        }
        var english = ENGLISH_WEEKDAYS[clamp(snapshot.weekday, 1, ENGLISH_WEEKDAYS.size()) - 1];
        return [english, dayMonth] as Array<String>;
    }

    // Vietnamese weekdays in their usual short form (Q21): "THU 2" ... "THU 7"
    // (folded from "Thứ 2" ... "Thứ 7") become "T2" ... "T7", and "CHU NHAT"
    // (Sunday) becomes "CN". Every other name is returned as it is.
    function shortenVietnamese(name as String) as String {
        if (name.equals("CHU NHAT")) {
            return "CN";
        }
        if (name.length() == 5 && "THU ".equals(name.substring(0, 4))) {
            var digit = name.toCharArray()[4];
            if (digit >= '2' && digit <= '7') {
                return "T" + digit;
            }
        }
        return name;
    }

    // The weekday folded code point by code point to A-Z, keeping spaces and
    // the digits 0-9 and dropping combining marks. Null if any other
    // character remains.
    function foldWeekday(name as String?) as String? {
        if (name == null) {
            return null;
        }
        var folded = "";
        var chars = name.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var code = chars[i].toNumber();
            if (isCombiningMark(code)) {
                continue; // its base letter came before it
            }
            var c = foldChar(code);
            if (c == null) {
                return null;
            }
            folded += c;
        }
        return folded;
    }

    // The combining diacritical mark blocks: the main one, its extended and
    // supplement blocks, and the marks for symbols.
    function isCombiningMark(c as Number) as Boolean {
        return (c >= 0x0300 && c <= 0x036F) || (c >= 0x1AB0 && c <= 0x1AFF)
            || (c >= 0x1DC0 && c <= 0x1DFF) || (c >= 0x20D0 && c <= 0x20FF);
    }

    // One code point folded: its base letter in A-Z, itself for a space or
    // digit, or null if it has none.
    function foldChar(c as Number) as Char? {
        if ((c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == ' ') {
            return c.toChar();
        }
        if (c >= 'a' && c <= 'z') {
            return (c - 32).toChar();
        }
        if (c >= 0x00C0 && c <= 0x00FF) {
            return baseFromTable(LATIN_1_BASE, c - 0x00C0);
        }
        if (c >= 0x0100 && c <= 0x017F) {
            return baseFromTable(LATIN_EXTENDED_A_BASE, c - 0x0100);
        }
        if (c == 0x01A0 || c == 0x01A1) {
            return 'O'; // Vietnamese O with horn
        }
        if (c == 0x01AF || c == 0x01B0) {
            return 'U'; // Vietnamese U with horn
        }
        if (c >= 0x0218 && c <= 0x021B) {
            return c < 0x021A ? 'S' : 'T'; // Romanian S and T with comma below
        }
        if (c >= 0x1EA0 && c <= 0x1EF9) {
            return vietnameseBase(c - 0x1EA0);
        }
        return null;
    }

    // The base letter at `offset` in a fold table, null for "?".
    function baseFromTable(table as String, offset as Number) as Char? {
        var c = table.toCharArray()[offset];
        return c == '?' ? null : c;
    }

    // Latin Extended Additional U+1EA0-U+1EF9, the Vietnamese letters with
    // tone marks, upper and lower case alternating: 24 A, 16 E, 4 I, 24 O,
    // 14 U and 8 Y.
    function vietnameseBase(offset as Number) as Char {
        if (offset < 24) {
            return 'A';
        }
        if (offset < 40) {
            return 'E';
        }
        if (offset < 44) {
            return 'I';
        }
        if (offset < 68) {
            return 'O';
        }
        return offset < 82 ? 'U' : 'Y';
    }

    // Whether the font has a glyph for every character of the text.
    function drawable(text as String, font as FontId) as Boolean {
        var widths = FontCatalog.entry(font).widths;
        var chars = text.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            if (!widths.hasKey(chars[i])) {
                return false;
            }
        }
        return true;
    }

    // Width of text drawn in a generated font with `tracking` px between
    // glyphs (not after the last one): the sum of its glyphs' advances plus
    // the tracking. A glyph missing from the font counts as 0 (dateParts and
    // the glyph-coverage test make sure none is).
    function trackedWidth(text as String, font as FontId, tracking as Number) as Number {
        var widths = FontCatalog.entry(font).widths;
        var chars = text.toCharArray();
        var total = 0;
        for (var i = 0; i < chars.size(); i++) {
            var w = widths[chars[i]];
            if (w != null) {
                total += w;
            }
        }
        return chars.size() > 1 ? total + tracking * (chars.size() - 1) : total;
    }

    function clamp(value as Number, low as Number, high as Number) as Number {
        return value < low ? low : (value > high ? high : value);
    }
}

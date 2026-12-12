import Toybox.Graphics;
import Toybox.Lang;

// Test-only descriptions of FaceModel's output in the golden description
// grammar (tools/goldengen/README.md), so a golden test compares strings,
// part by part, with tools/goldengen's GoldenValues. Two frames are equal
// when their descriptions are. A frame part added to the model adds its
// records to its section here.
(:test)
module FrameEquality {
    // Indexed by Field, in the order of the face config.
    const TARGET_FIELDS = ["left-arc", "right-arc", "left-bubble", "right-bubble", "pool"]
        as Array<String>;

    function longPressSection(targets as Array<LongPressTarget>) as Dictionary<String, String> {
        var parts = {} as Dictionary<String, String>;
        for (var i = 0; i < targets.size(); i++) {
            var target = targets[i];
            parts[TARGET_FIELDS[target.field]] = "H(" + target.x + "," + target.y + ","
                + target.radius + "," + target.complication + ")";
        }
        return parts;
    }

    function staticSection(frame as Frame) as Dictionary<String, String> {
        var layer = frame.staticLayer;
        var parts = {
            "ring-background" => circle(layer.background),
            "well" => circle(layer.well),
            "lip" => circle(layer.lip)
        } as Dictionary<String, String>;
        for (var i = 0; i < layer.leftTicks.size(); i++) {
            parts["steps-ticks-" + i] = line(layer.leftTicks[i]);
            parts["steps-lit-ticks-" + i] = i < frame.litTicks.left ? line(layer.leftLit[i]) : "none";
        }
        for (var i = 0; i < layer.rightTicks.size(); i++) {
            parts["im-ticks-" + i] = line(layer.rightTicks[i]);
            parts["im-lit-ticks-" + i] = i < frame.litTicks.right ? line(layer.rightLit[i]) : "none";
        }
        return parts;
    }

    // The clock section of a frame: its records by part name.
    function clockSection(f as Frame) as Dictionary<String, String> {
        return {
            "time" => text(f.time),
            "seconds" => text(f.seconds),
            "weekday" => text(f.weekday),
            "date" => text(f.date)
        } as Dictionary<String, String>;
    }

    function goalSection(f as Frame) as Dictionary<String, String> {
        return {
            "steps" => text(f.leftArc.number),
            "steps-icon" => icon(f.leftArc.icon),
            "steps-lit" => count(f.litTicks.left),
            "im" => text(f.rightArc.number),
            "im-icon" => icon(f.rightArc.icon),
            "im-lit" => count(f.litTicks.right)
        } as Dictionary<String, String>;
    }

    function poolSection(f as Frame) as Dictionary<String, String> {
        var pool = f.pool;
        return {
            "pool" => pool == null ? "none" : circle(pool.circle),
            "pool-clip" => pool == null ? "none" : box(pool.clip)
        } as Dictionary<String, String>;
    }

    function waterlineSection(f as Frame) as Dictionary<String, String> {
        var parts = {} as Dictionary<String, String>;
        for (var i = 0; i < f.waterline.size(); i++) {
            parts["waterline-" + i] = rectangle(f.waterline[i]);
        }
        return parts;
    }

    function bbReadoutSection(f as Frame) as Dictionary<String, String> {
        var readout = f.bbReadout;
        return {
            "bb" => text(readout.number),
            "bb-bolt" => icon(readout.bolt),
            "bb-capsule-box" => box(readout.capsuleBounds),
            "bb-capsule-fill" => rectangle(readout.capsuleFill),
            "bb-capsule-outline" => rectangle(readout.capsuleOutline)
        } as Dictionary<String, String>;
    }

    function bubbleSection(bubble as BubblePart) as Dictionary<String, String> {
        var track = bubble.track;
        var fill = bubble.fill;
        var progress = "none";
        if (bubble.sweep > 0 && track != null) {
            var geometry = track.x + "," + track.y + "," + track.radius + "," + track.pen + ",";
            var paint = bubble.progressColor.format("%06X") + ")";
            progress = bubble.sweep == Layout.TURN * 10 ? "C(" + geometry + paint
                : "A(" + geometry + bubble.sweep + "," + paint;
        }
        return {
            "moat" => circle(bubble.moat),
            "track" => track == null ? "none" : circle(track),
            "fill" => fill == null ? "none" : circle(fill),
            "progress" => progress,
            "icon" => icon(bubble.icon),
            "number" => text(bubble.number)
        } as Dictionary<String, String>;
    }

    function batterySection(part as BatteryPart) as Dictionary<String, String> {
        var dashes = part.dashes;
        var parts = {
            "icon" => icon(part.icon),
            "number" => text(part.number),
            "fill" => rectangle(part.fill)
        } as Dictionary<String, String>;
        for (var i = 0; i < Layout.BATTERY_DASH_COUNT; i++) {
            parts["dash-" + i] = i < dashes.size() ? rectangle(dashes[i]) : "none";
        }
        return parts;
    }

    // The Always On section of a frame: its records by part name.
    function aodSection(f as AodFrame) as Dictionary<String, String> {
        return {
            "time" => text(f.time),
            "weekday" => text(f.weekday),
            "date" => text(f.date),
            "offset" => point(f.offsetX, f.offsetY)
        } as Dictionary<String, String>;
    }

    function framesEqual(a as Frame, b as Frame) as Boolean {
        return describeFrame(a).equals(describeFrame(b))
            && sectionsEqual(staticSection(a), staticSection(b));
    }

    // One comparison per awake FramePart. AOD and the fixed static geometry
    // have separate sections.
    function framePartEqual(part as Number, a as Frame, b as Frame) as Boolean {
        switch (part) {
            case PART_TIME: return text(a.time).equals(text(b.time));
            case PART_SECONDS: return text(a.seconds).equals(text(b.seconds));
            case PART_DATE:
                return text(a.weekday).equals(text(b.weekday)) && text(a.date).equals(text(b.date));
            case PART_LIT_TICKS:
                return a.litTicks.left == b.litTicks.left && a.litTicks.right == b.litTicks.right;
            case PART_LEFT_ARC: return goalArcsEqual(a.leftArc, b.leftArc);
            case PART_RIGHT_ARC: return goalArcsEqual(a.rightArc, b.rightArc);
            case PART_POOL: return sectionsEqual(poolSection(a), poolSection(b));
            case PART_WATERLINE: return sectionsEqual(waterlineSection(a), waterlineSection(b));
            case PART_BB_READOUT: return sectionsEqual(bbReadoutSection(a), bbReadoutSection(b));
            case PART_BATTERY:
                return sectionsEqual(batterySection(a.topReadout), batterySection(b.topReadout));
            case PART_STRESS: return sectionsEqual(bubbleSection(a.rightBubble), bubbleSection(b.rightBubble));
            case PART_HR: return sectionsEqual(bubbleSection(a.leftBubble), bubbleSection(b.leftBubble));
        }
        return false;
    }

    function goalArcsEqual(a as GoalArcPart, b as GoalArcPart) as Boolean {
        return text(a.number).equals(text(b.number)) && icon(a.icon).equals(icon(b.icon));
    }

    function sectionsEqual(a as Dictionary<String, String>, b as Dictionary<String, String>)
            as Boolean {
        if (a.size() != b.size()) {
            return false;
        }
        var keys = a.keys();
        for (var i = 0; i < keys.size(); i++) {
            var record = b[keys[i]];
            if (record == null || !record.equals(a[keys[i]])) {
                return false;
            }
        }
        return true;
    }

    function aodFramesEqual(a as AodFrame, b as AodFrame) as Boolean {
        return describeAod(a).equals(describeAod(b));
    }

    // The frame's changing sections, in one string for comparison and diagnostics.
    function describeFrame(f as Frame) as String {
        return describe(clockSection(f)) + "|" + describe(goalSection(f))
            + "|" + describe(poolSection(f)) + "|" + describe(waterlineSection(f))
            + "|" + describe(bbReadoutSection(f)) + "|" + describe(bubbleSection(f.leftBubble))
            + "|" + describe(bubbleSection(f.rightBubble)) + "|" + describe(batterySection(f.topReadout));
    }

    function describeAod(f as AodFrame) as String {
        return describe(aodSection(f));
    }

    // A section's records as "part=record" joined by "|", in a fixed part
    // order.
    function describe(section as Dictionary<String, String>) as String {
        var parts = ["time", "seconds", "weekday", "date", "offset",
            "steps", "steps-icon", "steps-lit", "im", "im-icon", "im-lit", "pool", "pool-clip",
            "waterline-0", "waterline-1", "waterline-2", "waterline-3",
            "bb", "bb-bolt", "bb-capsule-box", "bb-capsule-fill", "bb-capsule-outline",
            "moat", "track", "fill", "progress", "icon", "number", "dash-0", "dash-1"] as Array<String>;
        var out = "";
        for (var i = 0; i < parts.size(); i++) {
            var record = section[parts[i]];
            if (record != null) {
                out += (out.length() > 0 ? "|" : "") + parts[i] + "=" + record;
            }
        }
        return out;
    }

    // T(x,y,justify,font,tracking,color,string), or none for a part not
    // drawn (an empty string).
    function text(part as TextPart) as String {
        if (part.text.length() == 0) {
            return "none";
        }
        return "T(" + part.x + "," + part.y + "," + justify(part.justify) + ","
            + FontCatalog.entry(part.font).name + "," + part.tracking + ","
            + part.color.format("%06X") + "," + part.text + ")";
    }

    // P(x,y).
    function point(x as Number, y as Number) as String {
        return "P(" + x + "," + y + ")";
    }

    function circle(part as CirclePart) as String {
        return "C(" + part.x + "," + part.y + "," + part.radius + "," + part.pen + ","
            + part.color.format("%06X") + ")";
    }

    function box(part as RectBounds) as String {
        return "B(" + part.x + "," + part.y + "," + part.width + "," + part.height + ")";
    }

    function rectangle(part as RectPart?) as String {
        if (part == null) {
            return "none";
        }
        return "R(" + part.x + "," + part.y + "," + part.width + "," + part.height + ","
            + part.corner + "," + part.pen + "," + part.color.format("%06X") + ")";
    }

    function line(part as LinePart) as String {
        return "L(" + part.x1 + "," + part.y1 + "," + part.x2 + "," + part.y2 + ","
            + part.pen + "," + part.color.format("%06X") + ")";
    }

    function icon(part as IconPart?) as String {
        if (part == null) {
            return "none";
        }
        var kinds = ["footprint", "chevron", "bolt", "heart", "stress", "stress_flat", "battery"] as Array<String>;
        var kind = kinds[part.kind];
        return "I(" + kind + "," + part.x + "," + part.y + "," + part.color.format("%06X") + ")";
    }

    function count(value as Number) as String {
        return "N(" + value + ")";
    }

    function justify(side as Graphics.TextJustification) as String {
        if (side == Graphics.TEXT_JUSTIFY_LEFT) {
            return "L";
        }
        if (side == Graphics.TEXT_JUSTIFY_CENTER) {
            return "C";
        }
        if (side == Graphics.TEXT_JUSTIFY_RIGHT) {
            return "R";
        }
        return "justify " + side;
    }
}

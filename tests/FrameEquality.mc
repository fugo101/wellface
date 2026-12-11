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

    function staticSection(layer as StaticLayer) as Dictionary<String, String> {
        var parts = {
            "ring-background" => circle(layer.background),
            "well" => circle(layer.well),
            "lip" => circle(layer.lip)
        } as Dictionary<String, String>;
        for (var i = 0; i < layer.leftTicks.size(); i++) {
            parts["steps-ticks-" + i] = line(layer.leftTicks[i]);
        }
        for (var i = 0; i < layer.rightTicks.size(); i++) {
            parts["im-ticks-" + i] = line(layer.rightTicks[i]);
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
            && sectionsEqual(staticSection(a.staticLayer), staticSection(b.staticLayer));
    }

    // One comparison per awake FramePart. AOD and the fixed static geometry
    // have separate sections. Add the reserved parts' comparisons with their
    // content in W2-10 and W2-11.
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
            case PART_POOL:
            case PART_WATERLINE:
            case PART_BB_READOUT:
            case PART_BATTERY:
            case PART_STRESS:
            case PART_HR:
                return true;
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
        return describe(clockSection(f)) + "|" + describe(goalSection(f));
    }

    function describeAod(f as AodFrame) as String {
        return describe(aodSection(f));
    }

    // A section's records as "part=record" joined by "|", in a fixed part
    // order.
    function describe(section as Dictionary<String, String>) as String {
        var parts = ["time", "seconds", "weekday", "date", "offset",
            "steps", "steps-icon", "steps-lit", "im", "im-icon", "im-lit"] as Array<String>;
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

    function line(part as LinePart) as String {
        return "L(" + part.x1 + "," + part.y1 + "," + part.x2 + "," + part.y2 + ","
            + part.pen + "," + part.color.format("%06X") + ")";
    }

    function icon(part as IconPart?) as String {
        if (part == null) {
            return "none";
        }
        var kind = part.kind == ICON_FOOTPRINT ? "footprint" : "chevron";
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

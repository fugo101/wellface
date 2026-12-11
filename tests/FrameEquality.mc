import Toybox.Graphics;
import Toybox.Lang;

// Test-only descriptions of FaceModel's output in the golden description
// grammar (tools/goldengen/README.md), so a golden test compares strings,
// part by part, with tools/goldengen's GoldenValues. Two frames are equal
// when their descriptions are. A frame part added to the model adds its
// records to its section here.
(:test)
module FrameEquality {
    // The clock section of a frame: its records by part name.
    function clockSection(f as Frame) as Dictionary<String, String> {
        return {
            "time" => text(f.time),
            "seconds" => text(f.seconds),
            "weekday" => text(f.weekday),
            "date" => text(f.date)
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
        return describeFrame(a).equals(describeFrame(b));
    }

    function aodFramesEqual(a as AodFrame, b as AodFrame) as Boolean {
        return describeAod(a).equals(describeAod(b));
    }

    // Every section of a frame, in one string.
    function describeFrame(f as Frame) as String {
        return describe(clockSection(f));
    }

    function describeAod(f as AodFrame) as String {
        return describe(aodSection(f));
    }

    // A section's records as "part=record" joined by "|", in a fixed part
    // order.
    function describe(section as Dictionary<String, String>) as String {
        var parts = ["time", "seconds", "weekday", "date", "offset"] as Array<String>;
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

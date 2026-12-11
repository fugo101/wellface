import Toybox.Lang;
import Toybox.Test;

// Wellface 2 text fits on every screen size: the date group with each of the
// fourteen weekday forms (the seven English abbreviations and the seven
// Vietnamese short forms) and the widest date, 28/12, stays within the date
// width limit (Q58) and inside the well. Widths come from FontCatalog,
// places from FaceModel and limits from Layout, never from one size's
// numbers, so a size whose generated layout or fonts break one fails here.
(:test)
module TextFitPropertyTest {
    function fromCodePoints(codePoints as Array<Number>) as String {
        var text = "";
        for (var i = 0; i < codePoints.size(); i++) {
            text += codePoints[i].toChar();
        }
        return text;
    }

    // The weekday names the watch returns, by weekday number - 1: null for
    // the English fallback, then "Chủ nhật" and "Thứ 2" ... "Thứ 7".
    function names(english as Boolean) as Array<String?> {
        var all = new Array<String?>[7];
        if (english) {
            return all;
        }
        all[0] = fromCodePoints([0x43, 0x68, 0x1EE7, 0x20, 0x6E, 0x68, 0x1EAD, 0x74]);
        for (var digit = 2; digit <= 7; digit++) {
            all[digit - 1] = fromCodePoints([0x54, 0x68, 0x1EE9, 0x20, '0'.toNumber() + digit]);
        }
        return all;
    }

    (:test)
    function everyWeekdayFormWithTheWidestDateFitsTheLimitAndTheWell(logger as Test.Logger)
            as Boolean {
        var forms = [
            ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"],
            ["CN", "T2", "T3", "T4", "T5", "T6", "T7"]
        ] as Array<Array<String> >;
        var config = FaceModel.resolve(new FaceConfig("mint"));
        var text = FontCatalog.entry(FONT_TEXT);
        for (var language = 0; language < forms.size(); language++) {
            var watchNames = names(language == 0);
            for (var i = 0; i < 7; i++) {
                var s = CatalogSnapshots.widest();
                s.weekday = i + 1;
                s.weekdayName = watchNames[i];
                var frame = FaceModel.compute(s, config);
                var expected = forms[language][i];
                // The form itself, not a fallback.
                Test.assertEqual(expected, frame.weekday.text);
                Test.assertEqual("28/12", frame.date.text);
                var right = frame.date.x
                    + FaceModel.trackedWidth(frame.date.text, FONT_TEXT, frame.date.tracking);
                var width = right - frame.weekday.x;
                Test.assertMessage(width <= Layout.DATE_WIDTH_LIMIT, expected + " 28/12 is "
                    + width + " px wide, the limit is " + Layout.DATE_WIDTH_LIMIT);
                // The capitals' box: from the cap line to the baseline.
                var baseline = frame.weekday.y + text.base;
                var top = baseline - text.capHeight;
                var corners = [[frame.weekday.x, top], [right, top], [frame.weekday.x, baseline],
                    [right, baseline]] as Array<Array<Number> >;
                for (var c = 0; c < corners.size(); c++) {
                    var dx = corners[c][0] - Layout.CENTER_X;
                    var dy = corners[c][1] - Layout.CENTER_Y;
                    Test.assertMessage(dx * dx + dy * dy <= Layout.WELL_RADIUS * Layout.WELL_RADIUS,
                        expected + " 28/12 leaves the well at " + corners[c][0] + ", "
                        + corners[c][1]);
                }
            }
        }
        return true;
    }
}

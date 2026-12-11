import Toybox.Lang;
import Toybox.Test;

// Q60 gives each Wellface 2 bitmap its own exact glyph set.
(:test)
function wellface2BitmapRolesCoverDesignGlyphs(logger as Test.Logger) as Boolean {
    Test.assertEqual("0123456789:", FontCatalog.entry(FONT_TIME).glyphs);
    Test.assertEqual("0123456789-", FontCatalog.entry(FONT_BODY_BATTERY).glyphs);
    Test.assertEqual("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789./-", FontCatalog.entry(FONT_TEXT).glyphs);
    Test.assertEqual("0123456789%", FontCatalog.entry(FONT_SMALL).glyphs);

    var widths = FontCatalog.entry(FONT_TIME).widths;
    var digits = "0123456789".toCharArray();
    for (var i = 0; i < digits.size(); i++) {
        Test.assertEqual(FontCatalog.TIME_DIGIT_ADVANCE, widths[digits[i]]);
    }
    Test.assertEqual(FontCatalog.TIME_COLON_ADVANCE, widths[':']);
    return true;
}

// Every string the Wellface 2 clock and Always On can print uses only glyphs
// its font holds: the time in Time, the seconds in Small, the weekday and
// the dd/mm in Text, whatever the clock, the date or the watch's weekday
// name. Checked on FaceModel's output.
(:test)
module GlyphCoverageTest {
    function assertDrawable(part as TextPart, what as String) as Void {
        var entry = FontCatalog.entry(part.font);
        var chars = part.text.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            Test.assertMessage(entry.widths.hasKey(chars[i]), what + " \"" + part.text
                + "\": " + entry.name + " has no U+" + chars[i].toNumber().format("%04X"));
        }
    }

    function config() as ResolvedFaceConfig {
        return FaceModel.resolve(new FaceConfig("mint"));
    }

    // Every hour and every minute, so every digit in every place.
    (:test)
    function everyTimeIsDrawable(logger as Test.Logger) as Boolean {
        var s = CatalogSnapshots.normal();
        for (var hour = 0; hour < 24; hour++) {
            for (var minute = 0; minute < 60; minute += (hour == 0 ? 1 : 59)) {
                s.hour = hour;
                s.minute = minute;
                assertDrawable(FaceModel.compute(s, config()).time, "time");
                assertDrawable(FaceModel.computeAod(s, config()).time, "Always On time");
            }
        }
        return true;
    }

    (:test)
    function everySecondIsDrawable(logger as Test.Logger) as Boolean {
        var s = CatalogSnapshots.normal();
        var frame = FaceModel.compute(s, config());
        for (var second = 0; second < 60; second++) {
            s.second = second;
            assertDrawable(FaceModel.update(frame, s, config(), CHANGE_SECOND).seconds, "seconds");
        }
        return true;
    }

    // Every day and month, with a few weekday names: the English fallback
    // (no name), names that fold, one too wide and the Vietnamese ones.
    (:test)
    function everyDateIsDrawable(logger as Test.Logger) as Boolean {
        var names = [null, "Thu", "Thu 8", "Wednesday", "WEDNESDAYWEDNESDAY",
            "Th" + (0x1EE9).toChar() + " 2",
            "Ch" + (0x1EE7).toChar() + " nh" + (0x1EAD).toChar() + "t"] as Array<String?>;
        for (var weekday = 1; weekday <= 7; weekday++) {
            for (var n = 0; n < names.size(); n++) {
                var s = CatalogSnapshots.normal();
                s.weekday = weekday;
                s.weekdayName = names[n];
                s.month = 12;
                for (var day = 1; day <= 31; day++) {
                    s.day = day;
                    var frame = FaceModel.compute(s, config());
                    assertDrawable(frame.weekday, "weekday");
                    assertDrawable(frame.date, "date");
                }
                s.day = 28;
                for (var month = 1; month <= 12; month++) {
                    s.month = month;
                    var aod = FaceModel.computeAod(s, config());
                    assertDrawable(aod.weekday, "Always On weekday");
                    assertDrawable(aod.date, "Always On date");
                }
            }
        }
        return true;
    }

    // Every character a weekday name can fold to is in the Text font, but
    // the space, which only the Vietnamese short forms drop: a name left
    // with one falls back to English (FaceModelTest).
    (:test)
    function everyFoldedWeekdayCharacterIsDrawable(logger as Test.Logger) as Boolean {
        var widths = FontCatalog.entry(FONT_TEXT).widths;
        var blocks = [[0x0020, 0x024F], [0x1EA0, 0x1EF9]] as Array<Array<Number> >;
        for (var b = 0; b < blocks.size(); b++) {
            for (var c = blocks[b][0]; c <= blocks[b][1]; c++) {
                var folded = FaceModel.foldChar(c);
                if (folded != null && folded != ' ') {
                    Test.assertMessage(widths.hasKey(folded),
                        "U+" + c.format("%04X") + " folds to a glyph Text lacks");
                }
            }
        }
        return true;
    }
}

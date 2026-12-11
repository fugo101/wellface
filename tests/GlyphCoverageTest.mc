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

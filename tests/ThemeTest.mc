import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

(:test)
module ThemeTest {
    const NAMES = ["mint", "volt", "aqua", "glacier", "lavender", "platinum"] as Array<String>;
    const ROLES = ["accent", "background", "well", "pool", "lip", "track", "seconds", "aod"]
        as Array<String>;

    // The theme colors published in design/wellface-2/out/spec.json, in ROLES order.
    const PALETTES = [
        [0x8EE3B8, 0x1C2D25, 0x0A100D, 0x335242, 0x406653, 0x4E7D65, 0x6BAA8A, 0x436B57],
        [0xD4F26A, 0x2A3015, 0x0F1107, 0x404920, 0x5F6D30, 0x75853A, 0x9FB650, 0x5B682D],
        [0x66E0F0, 0x142D30, 0x071011, 0x255156, 0x2E656C, 0x387B84, 0x4DA8B4, 0x326D75],
        [0x8CCFFF, 0x1C2933, 0x0A0E12, 0x324B5C, 0x3F5D73, 0x4D728C, 0x699BBF, 0x45667E],
        [0xB9A8FF, 0x252233, 0x010102, 0x433C5C, 0x534C73, 0x665C8C, 0x8B7EBF, 0x655C8B],
        [0xD5DBE0, 0x2B2C2D, 0x0F0F10, 0x4D4F51, 0x606365, 0x75787B, 0xA0A4A8, 0x5F6164]
    ] as Array<Array<Number> >;
    const ZONES = [0xB4B4B4, 0x4DA6FF, 0x4CD964, 0xFF8A3D, 0xFF4D4D] as Array<Number>;

    (:test)
    function wellface2ThemesMatchSpec(logger as Test.Logger) as Boolean {
        for (var i = 0; i < NAMES.size(); i++) {
            assertPalette(NAMES[i], PALETTES[i]);
        }
        assertPalette("unknown", PALETTES[0]); // Mint is the fallback.
        return true;
    }

    function assertPalette(name as String, expected as Array<Number>) as Void {
        var theme = Themes.named(name);
        var actual = [theme.accent, theme.background, theme.well, theme.pool, theme.lip,
            theme.track, theme.seconds, theme.aod] as Array<Number>;
        for (var i = 0; i < ROLES.size(); i++) {
            assertColor(name, ROLES[i], expected[i], actual[i]);
        }

        assertColor(name, "orange", 0xFF8A3D, theme.orange);
        assertColor(name, "red", 0xFF4D4D, theme.red);
        assertColor(name, "gray", 0x8C8C8C, theme.gray);
        assertColor(name, "ink", 0x000000, theme.ink);
        assertColor(name, "white", 0xFFFFFF, theme.white);
        Test.assertEqual(ZONES.size(), theme.zones.size());
        for (var i = 0; i < ZONES.size(); i++) {
            assertColor(name, "HR zone " + (i + 1), ZONES[i], theme.zones[i]);
        }
    }

    function assertColor(name as String, role as String, expected as Number, actual as Number)
            as Void {
        Test.assertMessage(actual == expected, name + " " + role + ": expected "
            + expected.format("%06X") + ", got " + actual.format("%06X"));
    }

    // Q70 exempts black ink on solid warning-red capsules from the 10:1 target.
    (:test)
    function wellface2ThemesMeetContrastTargets(logger as Test.Logger) as Boolean {
        for (var i = 0; i < NAMES.size(); i++) {
            var name = NAMES[i];
            var theme = Themes.named(name);
            var accent = relativeLuminance(theme.accent);
            var pool = relativeLuminance(theme.pool);
            var ink = relativeLuminance(theme.ink);
            var white = relativeLuminance(theme.white);
            var well = relativeLuminance(theme.well);

            assertContrast(name, "accent on pool", accent, pool, 4.5d);
            assertContrast(name, "white on pool", white, pool, 7.0d);
            assertContrast(name, "black on accent", accent, ink, 10.0d);
            assertContrast(name, "accent on well", accent, well, 10.0d);
        }
        return true;
    }

    function assertContrast(name as String, pair as String, light as Double, dark as Double,
            minimum as Double) as Void {
        var ratio = (light + 0.05d) / (dark + 0.05d);
        Test.assertMessage(ratio >= minimum, name + " " + pair + ": "
            + ratio + ":1, minimum " + minimum + ":1");
    }

    // WCAG relative luminance uses linear RGB.
    function relativeLuminance(color as Number) as Double {
        var red = linearChannel((color >> 16) & 0xFF);
        var green = linearChannel((color >> 8) & 0xFF);
        var blue = linearChannel(color & 0xFF);
        return 0.2126d * red + 0.7152d * green + 0.0722d * blue;
    }

    function linearChannel(channel as Number) as Double {
        var srgb = channel / 255.0d;
        return srgb <= 0.04045d ? srgb / 12.92d
            : Math.pow((srgb + 0.055d) / 1.055d, 2.4d).toDouble();
    }
}

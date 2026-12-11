import Toybox.Lang;

// The Wellface 2 palette (Q69–Q70).
(:wellface2)
class Theme {
    public var accent as Number;
    public var background as Number;
    public var well as Number;
    public var pool as Number;
    public var lip as Number;
    public var track as Number;
    public var seconds as Number;
    public var aod as Number;

    public var orange as Number = 0xFF8A3D;
    public var red as Number = 0xFF4D4D;
    public var gray as Number = 0x8C8C8C;
    public var ink as Number = 0x000000;
    public var white as Number = 0xFFFFFF;
    // In Garmin's heart-rate zone order, from 1 to 5.
    public var zones as Array<Number>;

    function initialize(accent as Number, background as Number, well as Number, pool as Number,
            lip as Number, track as Number, seconds as Number, aod as Number) {
        self.accent = accent;
        self.background = background;
        self.well = well;
        self.pool = pool;
        self.lip = lip;
        self.track = track;
        self.seconds = seconds;
        self.aod = aod;
        zones = [0xB4B4B4, 0x4DA6FF, 0x4CD964, orange, red] as Array<Number>;
    }
}

(:wellface2)
module Themes {
    // Precomputed channel tints from design/wellface-2/out/spec.json.
    // The names match the design's lowercase theme IDs.
    function named(name as String) as Theme {
        if (name.equals("volt")) {
            return new Theme(0xD4F26A, 0x2A3015, 0x0F1107, 0x404920,
                0x5F6D30, 0x75853A, 0x9FB650, 0x5B682D);
        }
        if (name.equals("aqua")) {
            return new Theme(0x66E0F0, 0x142D30, 0x071011, 0x255156,
                0x2E656C, 0x387B84, 0x4DA8B4, 0x326D75);
        }
        if (name.equals("glacier")) {
            return new Theme(0x8CCFFF, 0x1C2933, 0x0A0E12, 0x324B5C,
                0x3F5D73, 0x4D728C, 0x699BBF, 0x45667E);
        }
        if (name.equals("lavender")) {
            return new Theme(0xB9A8FF, 0x252233, 0x010102, 0x433C5C,
                0x534C73, 0x665C8C, 0x8B7EBF, 0x655C8B);
        }
        if (name.equals("platinum")) {
            return new Theme(0xD5DBE0, 0x2B2C2D, 0x0F0F10, 0x4D4F51,
                0x606365, 0x75787B, 0xA0A4A8, 0x5F6164);
        }
        // Mint is also the fallback for unknown names.
        return new Theme(0x8EE3B8, 0x1C2D25, 0x0A100D, 0x335242,
            0x406653, 0x4E7D65, 0x6BAA8A, 0x436B57);
    }
}

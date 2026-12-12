import Toybox.Graphics;
import Toybox.Lang;

// The bubble's fixed geometry and its current paints.
(:wellface2)
class BubblePart {
    public var moat as CirclePart;
    public var track as CirclePart?;
    // Clockwise from twelve, in tenths of a degree. A full turn draws as
    // a circle. At zero there is no progress arc.
    public var sweep as Number = 0;
    public var progressColor as Number;
    // A warning disc replaces the track and progress when present.
    public var fill as CirclePart? = null;
    public var defaultIcon as IconKind;
    public var icon as IconPart;
    public var number as TextPart = new TextPart(FONT_TEXT, Graphics.TEXT_JUSTIFY_CENTER, 0);

    function initialize(x as Number, y as Number, kind as IconKind, theme as Theme) {
        defaultIcon = kind;
        progressColor = theme.gray;
        moat = new CirclePart(Layout.BUBBLE_RADIUS, 0, theme.well);
        moat.x = x;
        moat.y = y;
        track = centeredCircle(Layout.BUBBLE_RING_RADIUS, Layout.BUBBLE_RING_PEN, theme.track);
        icon = new IconPart(kind, y - Layout.BUBBLE_ICON_RISE);
        icon.x = x;
        number.x = x;
        number.y = FaceModel.lineTop(y + Layout.BUBBLE_BASELINE_DROP, FONT_TEXT);
        number.color = theme.white;
    }

    function centeredCircle(radius as Number, pen as Number, color as Number) as CirclePart {
        var circle = new CirclePart(radius, pen, color);
        circle.x = moat.x;
        circle.y = moat.y;
        return circle;
    }
}

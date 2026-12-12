import Toybox.Graphics;
import Toybox.Lang;

(:wellface2)
class BatteryPart {
    public var icon as IconPart = new IconPart(ICON_BATTERY, Layout.BATTERY_Y);
    public var number as TextPart = new TextPart(FONT_SMALL, Graphics.TEXT_JUSTIFY_LEFT, 0);
    public var fill as RectPart? = null;
    public var dashes as Array<RectPart> = [] as Array<RectPart>;

    function initialize() {
        number.y = FaceModel.lineTop(Layout.BATTERY_BASELINE_Y, FONT_SMALL);
    }
}

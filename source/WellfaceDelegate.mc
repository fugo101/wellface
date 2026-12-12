import Toybox.Complications;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

(:wellface2, :appview)
class WellfaceDelegate extends WatchUi.WatchFaceDelegate {
    private var _view as WellfaceView;

    function initialize(view as WellfaceView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPress(event as WatchUi.ClickEvent) as Boolean {
        if (System.getDisplayMode() != System.DISPLAY_MODE_HIGH_POWER) {
            return false;
        }
        var point = event.getCoordinates();
        var target = FaceModel.longPressTarget(point[0], point[1], _view.config());
        if (target == null || target.complication == Complications.COMPLICATION_TYPE_INVALID) {
            return false;
        }
        Diagnostics.complication("exitTo", target.complication);
        try {
            Complications.exitTo(new Complications.Id(target.complication));
        } catch (error instanceof Lang.Exception) {
            return false;
        }
        return true;
    }
}

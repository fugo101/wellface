import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class CaptureApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        if (CaptureScenario.WELLFACE2) {
            return [new Wellface2CaptureView()];
        }
        return [new CaptureView()];
    }
}

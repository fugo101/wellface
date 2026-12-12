import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class CaptureApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        return [captureView()];
    }

    (:wellface2)
    function captureView() as WatchUi.WatchFace {
        return new Wellface2CaptureView();
    }

    (:nowellface2)
    function captureView() as WatchUi.WatchFace {
        return new CaptureView();
    }
}

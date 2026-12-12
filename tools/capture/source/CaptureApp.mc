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

    // The V1 build leaves the Wellface 2 code out, as the shipped face does
    // until W2-14, so its captures run with the shipped face's memory.
    (:wellface2)
    function captureView() as WatchUi.WatchFace {
        if (CaptureScenario.WELLFACE2) {
            return new Wellface2CaptureView();
        }
        return new CaptureView();
    }

    (:nowellface2)
    function captureView() as WatchUi.WatchFace {
        return new CaptureView();
    }
}

import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

(:wellface2)
class Wellface2CaptureView extends WatchUi.WatchFace {
    private const MAX_SETTLING = 5;
    private var _config as ResolvedFaceConfig;
    private var _renderer as Renderer;
    private var _snapshot as Snapshot;
    private var _frame as Frame? = null;
    private var _aodFrame as AodFrame? = null;
    private var _step as Number = 0;
    private var _settling as Number = 0;
    private var _ready as Boolean = false;
    private var _wake as Boolean = true;

    function initialize() {
        WatchFace.initialize();
        _config = FaceModel.resolve(new FaceConfig(CaptureScenario.THEME));
        _renderer = new Renderer(new Fonts(), _config);
        _renderer.forceFullRepaint = CaptureScenario.FULL_REPAINT;
        _snapshot = CaptureScenario.snapshot();
        if (CaptureScenario.TIMED) {
            _aodFrame = FaceModel.computeAod(CatalogSnapshots.aod_0808(), _config);
        } else if (CaptureScenario.NAME.equals("aod") || CaptureScenario.NAME.equals("aod-0808")) {
            _aodFrame = FaceModel.computeAod(_snapshot, _config);
        }
    }

    function onUpdate(dc as Dc) as Void {
        dc.setAntiAlias(true);
        if (CaptureScenario.TIMED) {
            paintTimed(dc);
            return;
        }
        var aod = _aodFrame;
        if (aod != null) {
            _renderer.paintAod(dc, aod);
            // The first paint must reach the window before the ready marker.
            if (_step == 0) {
                _step = 1;
                WatchUi.requestUpdate();
            } else {
                ready();
            }
        } else {
            paintCapture(dc);
        }
    }

    private function paintCapture(dc as Dc) as Void {
        var frame = _frame;
        if (frame == null) {
            // First build the buffers for the previous second. The final
            // second is painted over the cached minute layer.
            var second = _snapshot.second;
            if (second != null) {
                _snapshot.second = (second + 59) % 60;
            }
            frame = FaceModel.compute(_snapshot, _config);
            _snapshot.second = second;
            _frame = frame;
            _renderer.paint(dc, frame, RefreshPlan.staticLayerChanged(null, frame), true);
        } else if (_step == 0) {
            _renderer.paint(dc, frame, false, false);
            if (_renderer.minuteLayerReady() || CaptureScenario.FULL_REPAINT) {
                _step = 1;
            } else if (_settling >= MAX_SETTLING) {
                throw new Lang.InvalidValueException("capture: no minute layer after "
                    + MAX_SETTLING + " repaints");
            }
            _settling++;
        } else if (_step == 1) {
            frame = FaceModel.update(frame, _snapshot, _config, CHANGE_SECOND);
            _renderer.paint(dc, frame, false, RefreshPlan.minuteLayerChanged(CHANGE_SECOND, _config));
            _step = 2;
        } else {
            _renderer.paint(dc, frame, false, false);
            ready();
            return;
        }
        WatchUi.requestUpdate();
    }

    // The timing script drives display mode; the catalog supplies minute
    // data and the simulator clock supplies the seconds.
    private function paintTimed(dc as Dc) as Void {
        var mode = System.getDisplayMode();
        if (mode == System.DISPLAY_MODE_OFF) {
            return;
        }
        if (mode != System.DISPLAY_MODE_HIGH_POWER) {
            Timing.start(TIMING_AOD);
            _renderer.paintAod(dc, _aodFrame as AodFrame);
            Timing.stop(TIMING_AOD);
            return;
        }
        Timing.start(TIMING_UPDATE);
        var frame = _frame;
        var changes = CHANGE_SECOND;
        _snapshot.second = _snapshot.second == null ? null : System.getClockTime().sec;
        if (frame == null || _wake) {
            changes |= CHANGE_MINUTE_DATA;
            var before = frame == null ? null : new LitTicksPart(frame.litTicks.left, frame.litTicks.right);
            Timing.start(TIMING_FRAME);
            frame = FaceModel.update(frame, _snapshot, _config, changes);
            Timing.stop(TIMING_FRAME);
            _frame = frame;
            _wake = false;
            _renderer.paint(dc, frame, RefreshPlan.staticLayerChanged(before, frame),
                RefreshPlan.minuteLayerChanged(changes, _config));
        } else {
            frame = FaceModel.update(frame, _snapshot, _config, changes);
            _renderer.paint(dc, frame, false, false);
        }
        Timing.stop(TIMING_UPDATE);
    }

    function onExitSleep() as Void {
        if (CaptureScenario.TIMED) {
            _wake = true;
            _renderer.showAtOnce();
            WatchUi.requestUpdate();
        }
    }

    function onEnterSleep() as Void {
        if (CaptureScenario.TIMED) {
            Timing.flush("sleep");
            WatchUi.requestUpdate();
        }
    }

    function onHide() as Void {
        if (CaptureScenario.TIMED) {
            Timing.flush("hide");
        }
    }

    private function ready() as Void {
        if (!_ready) {
            _ready = true;
            reportCounts();
            System.println("capture: ready " + CaptureScenario.THEME + " " + CaptureScenario.NAME);
        }
    }

    (:capture)
    private function reportCounts() as Void {
        _renderer.printDrawCounts();
    }

    (:nocapture)
    private function reportCounts() as Void {
    }
}

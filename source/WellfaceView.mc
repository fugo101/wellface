import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Drives the model and the renderer from the watch face's lifecycle.
(:wellface2, :appview)
class WellfaceView extends WatchUi.WatchFace {
    private var _config as ResolvedFaceConfig;
    private var _reader as DataReader;
    private var _renderer as Renderer;
    private var _frame as Frame? = null;
    private var _aodFrame as AodFrame? = null;
    // Keep clock changes seen in one mode until the other mode next paints.
    private var _frameChanges as Number = 0;
    private var _aodChanges as Number = 0;
    private var _asleep as Boolean = false;

    function initialize() {
        WatchFace.initialize();
        _config = FaceModel.resolve(AppOptions.faceConfig());
        _reader = AppOptions.reader(_config);
        _renderer = new Renderer(new Fonts());
        _renderer.forceFullRepaint = AppOptions.FULL_REPAINT;
    }

    function config() as ResolvedFaceConfig {
        return _config;
    }

    function onUpdate(dc as Dc) as Void {
        var mode = System.getDisplayMode();
        if (mode == System.DISPLAY_MODE_OFF) {
            _reader.countNextUpdateAsWake();
            return;
        }
        var highPower = mode == System.DISPLAY_MODE_HIGH_POWER;
        var timing = !highPower ? TIMING_AOD : _asleep ? TIMING_ASLEEP : TIMING_UPDATE;
        Timing.start(timing);
        var changes = _reader.update(highPower, !_asleep);
        _frameChanges |= changes;
        _aodChanges |= changes & CHANGE_CLOCK;
        dc.setAntiAlias(true);

        if (highPower) {
            paintAwake(dc);
        } else {
            paintAod(dc);
        }
        Timing.stop(timing);
        AppOptions.afterPaint(highPower, _renderer);
    }

    private function paintAwake(dc as Dc) as Void {
        var frame = _frame;
        var staticChanged = frame == null;
        var minuteChanged = false;
        if (frame == null || _frameChanges != 0) {
            var changes = _frameChanges;
            var timed = frame == null || changes != CHANGE_SECOND;
            // update mutates the frame, including its lit tick counts.
            var previousTicks = frame != null && (changes & CHANGE_MINUTE_DATA) != 0
                ? new LitTicksPart(frame.litTicks.left, frame.litTicks.right) : null;
            if (timed) {
                Timing.start(TIMING_FRAME);
            }
            frame = FaceModel.update(frame, _reader.snapshot(), _config, changes);
            if (timed) {
                Timing.stop(TIMING_FRAME);
            }
            if (previousTicks != null) {
                staticChanged = RefreshPlan.staticLayerChanged(previousTicks, frame);
            }
            minuteChanged = (changes & (CHANGE_CLOCK | CHANGE_MINUTE_DATA)) != 0
                && RefreshPlan.minuteLayerChanged(changes, _config);
            _frame = frame;
            _frameChanges = 0;
        }

        if (_asleep) {
            // No per-second updates follow while the screen stays lit.
            _renderer.showAtOnce();
        }
        _renderer.paint(dc, frame, staticChanged, minuteChanged);
    }

    private function paintAod(dc as Dc) as Void {
        var frame = _aodFrame;
        if (frame == null || _aodChanges != 0) {
            Timing.start(TIMING_AOD_FRAME);
            frame = FaceModel.updateAod(frame, _reader.snapshot(), _config, _aodChanges);
            Timing.stop(TIMING_AOD_FRAME);
            _aodFrame = frame;
            _aodChanges = 0;
        }
        _renderer.paintAod(dc, frame);
    }

    function onEnterSleep() as Void {
        _asleep = true;
        Timing.flush("sleep");
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _asleep = false;
        _reader.countNextUpdateAsWake();
        _renderer.showAtOnce();
        WatchUi.requestUpdate();
    }

    function onShow() as Void {
        _asleep = false;
        _reader.countNextUpdateAsWake();
        _renderer.showAtOnce();
    }

    function onHide() as Void {
        Timing.flush("hide");
    }
}

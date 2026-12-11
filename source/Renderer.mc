import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Paints Wellface 2 frame parts. The caller passes RefreshPlan's changes
// for the frame, preserving the previous lit counts across FaceModel.update.
(:wellface2)
class Renderer {
    private var _fonts as Fonts;
    private var _dateFont as FontResource? = null;
    private var _iconFont as FontResource? = null;
    // Keeping each get() result locks it against eviction from the pool.
    private var _staticBitmap as BufferedBitmap? = null;
    private var _minuteBitmap as BufferedBitmap? = null;
    private var _staticStale as Boolean = true;
    private var _minuteStale as Boolean = true;
    private var _rebuildDue as Boolean = false;
    private var _noRoom as Boolean = false;

    public var forceFullRepaint as Boolean = false;
    private var _loggedFallback as Boolean = false;
    function initialize(fonts as Fonts) {
        _fonts = fonts;
    }

    // On wake or show, display the first stale frame before rebuilding. A
    // pool allocation that failed can be tried again on the following update.
    function showAtOnce() as Void {
        _rebuildDue = false;
        _noRoom = false;
    }

    function minuteLayerReady() as Boolean {
        return !_minuteStale && !forceFullRepaint;
    }

    function paint(dc as Dc, frame as Frame, staticChanged as Boolean, minuteChanged as Boolean)
            as Void {
        if (staticChanged) {
            _staticStale = true;
        }
        if (staticChanged || minuteChanged) {
            _minuteStale = true;
            _rebuildDue = false;
        }

        if (forceFullRepaint) {
            if (!_loggedFallback) {
                _loggedFallback = true;
                System.println("wellface: full repaint (forced)");
            }
            paintStatic(dc, frame, TIMING_STATIC);
            paintMinute(dc, frame);
            paintSecond(dc, frame);
            return;
        }
        if (!_minuteStale) {
            copyMinute(dc, frame);
            return;
        }

        // Draw the stale frame on screen first, then rebuild at most one
        // buffer per update. While rebuilding, paint the rest on screen.
        if (!_rebuildDue) {
            _rebuildDue = true;
        } else if (!_noRoom) {
            if (_staticStale) {
                rebuildStatic(dc, frame);
            } else if (rebuildMinute(dc, frame)) {
                copyMinute(dc, frame);
                return;
            }
        }
        if (_staticStale) {
            paintStatic(dc, frame, TIMING_STATIC);
        } else {
            dc.drawBitmap(0, 0, _staticBitmap as BufferedBitmap);
        }
        paintMinute(dc, frame);
        paintSecond(dc, frame);
    }

    private function allocate(dc as Dc) as BufferedBitmap? {
        try {
            return Graphics.createBufferedBitmap({
                :width => dc.getWidth(), :height => dc.getHeight()
            }).get() as BufferedBitmap?;
        } catch (e instanceof Graphics.OutOfGraphicsMemoryException) {
            return null;
        }
    }

    private function rebuildStatic(dc as Dc, frame as Frame) as Void {
        var bitmap = _staticBitmap;
        if (bitmap == null) {
            bitmap = allocate(dc);
            if (bitmap == null) {
                _noRoom = true;
                logFallback("static buffer");
                return;
            }
            _staticBitmap = bitmap;
        }
        var bufferDc = bitmap.getDc();
        bufferDc.setAntiAlias(true);
        paintStatic(bufferDc, frame, TIMING_STATIC_BUFFER);
        _staticStale = false;
    }

    private function rebuildMinute(dc as Dc, frame as Frame) as Boolean {
        var bitmap = _minuteBitmap;
        if (bitmap == null) {
            bitmap = allocate(dc);
            if (bitmap == null) {
                _noRoom = true;
                logFallback("minute layer");
                return false;
            }
            _minuteBitmap = bitmap;
        }
        Timing.start(TIMING_MINUTE);
        var bufferDc = bitmap.getDc();
        bufferDc.setAntiAlias(true);
        bufferDc.drawBitmap(0, 0, _staticBitmap as BufferedBitmap);
        paintMinute(bufferDc, frame);
        Timing.stop(TIMING_MINUTE);
        _minuteStale = false;
        _rebuildDue = false;
        _loggedFallback = false;
        return true;
    }

    private function copyMinute(dc as Dc, frame as Frame) as Void {
        dc.drawBitmap(0, 0, _minuteBitmap as BufferedBitmap);
        paintSecond(dc, frame);
    }

    private function logFallback(what as String) as Void {
        if (!_loggedFallback) {
            _loggedFallback = true;
            System.println("wellface: no room for the " + what + ", full repaint");
        }
    }

    private function paintStatic(dc as Dc, frame as Frame, kind as TimingKind) as Void {
        Timing.start(kind);
        beginTier(0);
        clear(dc);
        var layer = frame.staticLayer;
        drawCircle(dc, layer.background);
        drawCircle(dc, layer.well);
        drawCircle(dc, layer.lip);
        drawLines(dc, layer.leftTicks, layer.leftTicks.size());
        drawLines(dc, layer.rightTicks, layer.rightTicks.size());
        drawLines(dc, layer.leftLit, frame.litTicks.left);
        drawLines(dc, layer.rightLit, frame.litTicks.right);
        Timing.stop(kind);
    }

    private function paintMinute(dc as Dc, frame as Frame) as Void {
        beginTier(1);
        var pool = frame.pool;
        if (pool != null) {
            var clip = pool.clip;
            dc.setClip(clip.x, clip.y, clip.width, clip.height);
            drawCircle(dc, pool.circle);
            dc.clearClip();
            countDraws(2);
        }
        drawRects(dc, frame.waterline);
        drawText(dc, frame.time);
        drawIcon(dc, frame.topReadout.icon);
        drawRect(dc, frame.topReadout.fill);
        drawRects(dc, frame.topReadout.dashes);
        drawText(dc, frame.topReadout.number);
        drawText(dc, frame.weekday);
        drawText(dc, frame.date);
        drawGoal(dc, frame.leftArc);
        drawGoal(dc, frame.rightArc);
        if ((frame.secondBubbleParts & PART_HR) == 0) {
            drawBubble(dc, frame.leftBubble);
        }
        if ((frame.secondBubbleParts & PART_STRESS) == 0) {
            drawBubble(dc, frame.rightBubble);
        }
        var readout = frame.bbReadout;
        drawRect(dc, readout.capsuleFill);
        drawRect(dc, readout.capsuleOutline);
        drawIcon(dc, readout.bolt);
        drawText(dc, readout.number);
    }

    private function paintSecond(dc as Dc, frame as Frame) as Void {
        beginTier(2);
        drawText(dc, frame.seconds);
        if ((frame.secondBubbleParts & PART_HR) != 0) {
            drawBubble(dc, frame.leftBubble);
        }
        if ((frame.secondBubbleParts & PART_STRESS) != 0) {
            drawBubble(dc, frame.rightBubble);
        }
    }

    function paintAod(dc as Dc, frame as AodFrame) as Void {
        beginTier(0);
        clear(dc);
        beginTier(1);
        drawText(dc, frame.time);
        drawText(dc, frame.weekday);
        drawText(dc, frame.date);
        beginTier(2);
    }

    private function clear(dc as Dc) as Void {
        dc.setColor(FaceModel.AOD_BLACK, FaceModel.AOD_BLACK);
        dc.clear();
        countDraws(1);
    }

    private function drawCircle(dc as Dc, circle as CirclePart) as Void {
        dc.setColor(circle.color, Graphics.COLOR_TRANSPARENT);
        if (circle.pen == 0) {
            dc.fillCircle(circle.x, circle.y, circle.radius);
        } else {
            dc.setPenWidth(circle.pen);
            dc.drawCircle(circle.x, circle.y, circle.radius);
        }
        countDraws(1);
    }

    private function drawRects(dc as Dc, parts as Array<RectPart>) as Void {
        for (var i = 0; i < parts.size(); i++) {
            drawRect(dc, parts[i]);
        }
    }

    private function drawRect(dc as Dc, part as RectPart?) as Void {
        if (part == null) {
            return;
        }
        dc.setColor(part.color, Graphics.COLOR_TRANSPARENT);
        if (part.pen > 0) {
            dc.setPenWidth(part.pen);
            dc.drawRoundedRectangle(part.x, part.y, part.width, part.height, part.corner);
        } else if (part.corner > 0) {
            dc.fillRoundedRectangle(part.x, part.y, part.width, part.height, part.corner);
        } else {
            dc.fillRectangle(part.x, part.y, part.width, part.height);
        }
        countDraws(1);
    }

    private function drawGoal(dc as Dc, part as GoalArcPart) as Void {
        drawText(dc, part.number);
        drawIcon(dc, part.icon);
    }

    private function drawBubble(dc as Dc, part as BubblePart) as Void {
        drawCircle(dc, part.moat);
        var fill = part.fill;
        if (fill != null) {
            drawCircle(dc, fill);
        }
        var track = part.track;
        if (track != null) {
            drawCircle(dc, track);
            if (part.sweep > 0) {
                drawProgress(dc, track, part.sweep, part.progressColor);
            }
        }
        drawIcon(dc, part.icon);
        drawText(dc, part.number);
    }

    private function drawProgress(dc as Dc, track as CirclePart, sweep as Number, color as Number)
            as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        // The track has already set the pen. Connect IQ measures angles
        // counterclockwise from three o'clock, in degrees.
        if (sweep == 3600) {
            dc.drawCircle(track.x, track.y, track.radius);
        } else {
            var end = 90.0 - sweep / 10.0;
            if (end < 0) {
                end += 360.0;
            }
            dc.drawArc(track.x, track.y, track.radius, Graphics.ARC_CLOCKWISE, 90, end);
        }
        countDraws(1);
    }

    // Each arc uses one pen and color throughout.
    private function drawLines(dc as Dc, lines as Array<LinePart>, count as Number) as Void {
        if (count == 0) {
            return;
        }
        dc.setPenWidth(lines[0].pen);
        dc.setColor(lines[0].color, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < count; i++) {
            var line = lines[i];
            dc.drawLine(line.x1, line.y1, line.x2, line.y2);
        }
        countDraws(count);
    }

    private function drawText(dc as Dc, part as TextPart) as Void {
        if (part.text.length() == 0) {
            return;
        }
        var font = part.tracking == 0 ? _fonts.get(part.font) : dateFont();
        dc.setColor(part.color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(part.x, part.y, font, part.text, part.justify);
        countDraws(1);
    }

    // Same glyphs and baseline as Text, with date tracking in the advances.
    // The parts are left-aligned at positions FaceModel already measured.
    private function dateFont() as FontResource {
        var font = _dateFont;
        if (font == null) {
            font = WatchUi.loadResource(Wellface2Fonts.DATE_RESOURCE) as FontResource;
            _dateFont = font;
        }
        return font;
    }

    private function drawIcon(dc as Dc, part as IconPart?) as Void {
        if (part == null) {
            return;
        }
        var font = _iconFont;
        if (font == null) {
            font = WatchUi.loadResource(Wellface2Fonts.ICON_RESOURCE) as FontResource;
            _iconFont = font;
        }
        dc.setColor(part.color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(part.x, part.y - Wellface2Fonts.ICON_ANCHOR_Y, font, ICON_GLYPHS[part.kind],
            Graphics.TEXT_JUSTIFY_CENTER);
        countDraws(1);
    }

    // Indexed in IconKind order. Cache the one-character strings for HR updates.
    private const ICON_GLYPHS = [
        Wellface2Fonts.FOOTPRINT.toChar().toString(),
        Wellface2Fonts.CHEVRON.toChar().toString(),
        Wellface2Fonts.BOLT.toChar().toString(),
        Wellface2Fonts.HEART.toChar().toString(),
        Wellface2Fonts.STRESS.toChar().toString(),
        Wellface2Fonts.STRESS_FLAT.toChar().toString(),
        Wellface2Fonts.BATTERY.toChar().toString()
    ] as Array<String>;

    // Counts the last paint of each tier, including clears and excluding
    // bitmap copies. A cached tier retains the tally from its last paint.
    (:capture)
    private var _draws as Array<Number> = [0, 0, 0] as Array<Number>;
    (:capture)
    private var _tier as Number = 0;

    (:capture)
    private function beginTier(tier as Number) as Void {
        _tier = tier;
        _draws[tier] = 0;
    }

    (:capture)
    private function countDraws(count as Number) as Void {
        _draws[_tier] += count;
    }

    (:capture)
    function printDrawCounts() as Void {
        System.println("capture: draws static=" + _draws[0] + " minute=" + _draws[1]
            + " second=" + _draws[2]);
    }

    (:nocapture)
    private function beginTier(tier as Number) as Void {
    }

    (:nocapture)
    private function countDraws(count as Number) as Void {
    }
}

import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;

// Geometry of the Wellface 2 model at every supported screen size.
(:test)
module LayoutPropertyTest {
    function widestFrame() as Frame {
        return FaceModel.compute(CatalogSnapshots.widest(), FaceModel.resolve(FaceConfigs.defaultConfig()));
    }

    function distanceSquared(x as Number, y as Number, circle as CirclePart) as Number {
        var dx = x - circle.x;
        var dy = y - circle.y;
        return dx * dx + dy * dy;
    }

    function assertTickFits(tick as LinePart, layer as StaticLayer, label as String) as Void {
        // Test doubled radii so a stroke with an odd pen still has its half pixel.
        var outer = 2 * layer.background.radius - tick.pen;
        Test.assertMessage(4 * distanceSquared(tick.x1, tick.y1, layer.background) <= outer * outer
            && 4 * distanceSquared(tick.x2, tick.y2, layer.background) <= outer * outer,
            label + " extends past the disc");

        // The inner endpoint is the closest point on the line to the well
        // center when the line points outward from it.
        var dx = tick.x1 - layer.well.x;
        var dy = tick.y1 - layer.well.y;
        Test.assertMessage(dx * (tick.x2 - tick.x1) + dy * (tick.y2 - tick.y1) >= 0,
            label + " points toward the well");
        var inner = 2 * layer.well.radius + tick.pen;
        Test.assertMessage(4 * (dx * dx + dy * dy) > inner * inner, label + " touches the well");
    }

    (:test)
    function goalTicksStayInsideTheDiscAndOutsideTheWell(logger as Test.Logger) as Boolean {
        var layer = widestFrame().staticLayer;
        Test.assertEqual(15, layer.leftTicks.size());
        Test.assertEqual(15, layer.rightTicks.size());
        for (var i = 0; i < layer.leftTicks.size(); i++) {
            assertTickFits(layer.leftTicks[i], layer, "left tick " + i);
            assertTickFits(layer.rightTicks[i], layer, "right tick " + i);
        }
        return true;
    }

    function assertNumberFits(number as TextPart, timeTop as Number, well as CirclePart) as Void {
        var font = FontCatalog.entry(number.font);
        var width = FaceModel.trackedWidth(number.text, number.font, number.tracking);
        var left = number.justify == Graphics.TEXT_JUSTIFY_RIGHT ? number.x - width : number.x;
        var right = left + width;
        // The digits in the bitmap can extend one pixel past the baseline.
        var bottom = number.y + font.base + 1;
        Test.assertMessage(bottom < timeTop, number.text + " enters the time row");
        var limit = well.radius * well.radius;
        Test.assertMessage(distanceSquared(left, number.y, well) <= limit
            && distanceSquared(right, number.y, well) <= limit
            && distanceSquared(left, bottom, well) <= limit
            && distanceSquared(right, bottom, well) <= limit, number.text + " exceeds the well");
    }

    (:test)
    function widestGoalNumbersFitTheWellAboveTheTime(logger as Test.Logger) as Boolean {
        var frame = widestFrame();
        var timeFont = FontCatalog.entry(frame.time.font);
        // Allow one pixel above the nominal cap line for bitmap rounding.
        var timeTop = frame.time.y + timeFont.base - timeFont.capHeight - 1;
        assertNumberFits(frame.leftArc.number, timeTop, frame.staticLayer.well);
        assertNumberFits(frame.rightArc.number, timeTop, frame.staticLayer.well);
        return true;
    }

    (:test)
    function bubblesStayInsideTheWellBelowTheTime(logger as Test.Logger) as Boolean {
        var frame = widestFrame();
        var well = frame.staticLayer.well;
        var timeBottom = frame.time.y + FontCatalog.entry(frame.time.font).base + 1;
        var bubbles = [frame.leftBubble, frame.rightBubble] as Array<BubblePart>;
        for (var i = 0; i < bubbles.size(); i++) {
            var moat = bubbles[i].moat;
            var inset = well.radius - moat.radius;
            Test.assert(inset >= 0 && distanceSquared(moat.x, moat.y, well) <= inset * inset);
            Test.assert(moat.y - moat.radius > timeBottom);
        }
        return true;
    }

    function assertBubbleNumberFits(bubble as BubblePart) as Void {
        var number = bubble.number;
        var font = FontCatalog.entry(number.font);
        var half = (FaceModel.trackedWidth(number.text, number.font, number.tracking) + 1) / 2;
        var baseline = number.y + font.base;
        var top = baseline - font.capHeight - 1;
        var bottom = baseline + 1;
        var moat = bubble.moat;
        var limit = moat.radius * moat.radius;
        for (var side = -1; side <= 1; side += 2) {
            var edge = number.x + side * half;
            Test.assertMessage(distanceSquared(edge, top, moat) <= limit
                && distanceSquared(edge, bottom, moat) <= limit, number.text + " exceeds the bubble");
        }
    }

    (:test)
    function widestBubbleStringsFit(logger as Test.Logger) as Boolean {
        var snapshot = CatalogSnapshots.widest();
        var config = FaceModel.resolve(FaceConfigs.defaultConfig());
        var widths = FontCatalog.entry(FONT_TEXT).widths;
        var widestDigit = 0;
        for (var i = 1; i < 10; i++) {
            if ((widths[('0'.toNumber() + i).toChar()] as Number)
                    > (widths[('0'.toNumber() + widestDigit).toChar()] as Number)) {
                widestDigit = i;
            }
        }
        snapshot.hr = 111 * widestDigit;
        var frame = FaceModel.compute(snapshot, config);
        assertBubbleNumberFits(frame.leftBubble);
        assertBubbleNumberFits(frame.rightBubble);
        snapshot.stress = 11 * widestDigit;
        frame = FaceModel.update(frame, snapshot, config, CHANGE_MINUTE_DATA);
        assertBubbleNumberFits(frame.rightBubble);
        return true;
    }

    (:test)
    function batteryGroupCentersItsInkWithinHalfAPixel(logger as Test.Logger) as Boolean {
        var snapshot = new Snapshot(8, 42);
        var config = FaceModel.resolve(FaceConfigs.defaultConfig());
        var frame = FaceModel.compute(snapshot, config);
        for (var value = -1; value <= Layout.PERCENT_MAX; value++) {
            snapshot.battery = value < 0 ? null : value;
            frame = FaceModel.update(frame, snapshot, config, CHANGE_MINUTE_DATA);
            var battery = frame.topReadout;
            var left = 2 * battery.icon.x - Layout.BATTERY_WIDTH - Layout.BATTERY_PEN;
            var right = 0;
            if (battery.dashes.size() > 0) {
                var last = battery.dashes[battery.dashes.size() - 1];
                right = last.x + last.width;
            } else {
                var text = battery.number.text;
                var stem = text.substring(0, text.length() - 1) as String;
                right = battery.number.x + FaceModel.trackedWidth(stem, FONT_SMALL, 0)
                    + Wellface2Fonts.SMALL_PERCENT_INK_RIGHT;
            }
            // Compare centers in quarter pixels because the pen extends half
            // its width outside the nominal edge.
            var error = left + 2 * right - 4 * Layout.CENTER_X;
            Test.assertMessage(error >= -2 && error <= 2, "battery center at " + value);
        }
        return true;
    }

    (:test)
    function secondPartsClearMinutePartsDrawnAfterThem(logger as Test.Logger) as Boolean {
        // In the design, the time, pool and waterline draw before the seconds.
        // The HR moat draws last, with no later minute part to check.
        var secondsTop = Layout.SECONDS_BASELINE_Y - FontCatalog.entry(FONT_SMALL).capHeight - 1;
        var secondsBottom = Layout.SECONDS_BASELINE_Y + 1;
        var batteryBottom = Layout.BATTERY_BASELINE_Y + Layout.BATTERY_HEIGHT;
        var dateBottom = Layout.DATE_BASELINE_Y + 1;
        var goalBottom = Layout.GOAL_BASELINE_Y + 1;
        // The atlas cell bounds both goal icons, including their padding.
        var goalIconBottom = Layout.GOAL_ICON_Y + Wellface2Fonts.ICON_ANCHOR_Y;
        var stressTop = Layout.STRESS_CENTER_Y - Layout.BUBBLE_RADIUS;
        var readoutTop = Layout.HR_CENTER_Y + Layout.BUBBLE_RADIUS;
        Test.assert(secondsTop > batteryBottom);
        Test.assert(secondsTop > dateBottom);
        Test.assert(secondsTop > goalBottom && secondsTop > goalIconBottom);
        Test.assert(secondsBottom < stressTop);
        Test.assert(secondsBottom < readoutTop);
        return true;
    }

    (:test)
    function longPressTargetsAreDisjointAndInsideTheDisc(logger as Test.Logger) as Boolean {
        var config = FaceModel.resolve(FaceConfigs.defaultConfig());
        var targets = FaceModel.longPressTargets(config);
        Test.assertEqual(5, targets.size());
        for (var i = 0; i < targets.size(); i++) {
            var target = targets[i];
            var hit = FaceModel.longPressTarget(target.x, target.y, config);
            Test.assert(hit != null && hit.field == target.field
                && hit.complication == target.complication);
            var dx = target.x - Layout.CENTER_X;
            var dy = target.y - Layout.CENTER_Y;
            var inset = Layout.DISC_RADIUS - target.radius;
            Test.assert(inset >= 0 && dx * dx + dy * dy <= inset * inset);
            for (var j = i + 1; j < targets.size(); j++) {
                var other = targets[j];
                dx = target.x - other.x;
                dy = target.y - other.y;
                var span = target.radius + other.radius;
                Test.assert(dx * dx + dy * dy > span * span);
            }
        }
        return true;
    }

    (:test)
    function longPressIncludesTheCircleEdgeAndFollowsTheMappedMetric(logger as Test.Logger)
            as Boolean {
        var face = FaceConfigs.defaultConfig();
        face.setMetric(FIELD_LEFT_BUBBLE, METRIC_STRESS);
        face.setMetric(FIELD_RIGHT_BUBBLE, METRIC_HEART_RATE);
        var config = FaceModel.resolve(face);
        var radius = Layout.BUBBLE_RADIUS + Layout.TARGET_PADDING;
        var x = Layout.HR_CENTER_X + radius;
        var y = Layout.HR_CENTER_Y;
        var target = FaceModel.longPressTarget(x, y, config);
        Test.assert(target != null && target.field == FIELD_LEFT_BUBBLE
            && target.complication == Complications.COMPLICATION_TYPE_STRESS);
        Test.assert(FaceModel.longPressTarget(x + 1, y, config) == null);
        Test.assert(FaceModel.longPressTarget(Layout.HR_CENTER_X - radius, y + radius, config) == null);
        Test.assert(FaceModel.longPressTarget(Layout.CENTER_X, Layout.CENTER_Y, config) == null);
        return true;
    }
}

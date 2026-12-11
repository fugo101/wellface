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
}

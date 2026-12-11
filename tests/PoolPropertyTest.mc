import Toybox.Lang;
import Toybox.Test;

// Geometry through FaceModel at every supported size.
(:test)
module PoolPropertyTest {
    (:test)
    function poolRisesInEvenStepsAndClearsTheCapsuleEdges(logger as Test.Logger) as Boolean {
        var config = FaceModel.resolve(new FaceConfig("mint"));
        var sample = CatalogSnapshots.normal();
        var frame = FaceModel.compute(sample, config);
        var previous = Layout.SCREEN_HEIGHT;
        for (var bb = 0; bb <= Layout.PERCENT_MAX; bb++) {
            sample.bb = bb;
            FaceModel.update(frame, sample, config, CHANGE_MINUTE_DATA);
            var pool = frame.pool;
            if (pool == null) {
                Test.assertMessage(false, "Missing pool at BB " + bb);
                return false;
            }
            var level = pool.clip.y;
            var box = frame.bbReadout.capsuleBounds;
            Test.assertMessage(level % 2 == 0 && level <= previous, "Pool level at BB " + bb);
            // Use doubled widths for the nominal half-pixel band edges.
            Test.assertMessage(2 * (level - box.y).abs() - Layout.WATERLINE_PEN >= 2 * 3
                && 2 * (level - (box.y + box.height)).abs() - Layout.WATERLINE_PEN >= 2 * 3,
                "Pool band clearance at BB " + bb);
            Test.assertEqual(2 * Layout.CENTER_X, 2 * box.x + box.width);
            previous = level;
        }
        return true;
    }

    (:test)
    function waterlinePiecesMirrorAndFitTheWellWithClearances(logger as Test.Logger) as Boolean {
        var config = FaceModel.resolve(new FaceConfig("mint"));
        var sample = CatalogSnapshots.normal();
        var frame = FaceModel.compute(sample, config);
        var well = frame.staticLayer.well;
        for (var bb = 0; bb <= Layout.PERCENT_MAX; bb++) {
            sample.bb = bb;
            FaceModel.update(frame, sample, config, CHANGE_MINUTE_DATA);
            var pieces = frame.waterline;
            var pool = frame.pool;
            var box = frame.bbReadout.capsuleBounds;
            if (pool == null) {
                Test.assertMessage(false, "Missing pool at BB " + bb);
                return false;
            }
            Test.assertEqualMessage(bb > 14, pieces.size() > 0, "Waterline presence at BB " + bb);
            for (var i = 0; i < pieces.size(); i++) {
                var piece = pieces[i];
                var mirror = pieces[pieces.size() - 1 - i];
                var label = "BB " + bb + " piece " + i;
                var right = piece.x + piece.width;
                var bottom = piece.y + piece.height;
                Test.assertEqualMessage(pool.clip.y - Layout.WATERLINE_PEN / 2, piece.y, label);
                Test.assertEqualMessage(Layout.WATERLINE_PEN, piece.height, label);
                Test.assertMessage(piece.width >= Layout.WATERLINE_MIN_PIECE, label + " width");
                Test.assertMessage(right + mirror.x == 2 * well.x && piece.width == mirror.width,
                    label + " mirror");
                Test.assertMessage(insideWell(piece.x, piece.y, well) && insideWell(right, piece.y, well)
                    && insideWell(piece.x, bottom, well) && insideWell(right, bottom, well), label + " well");
                Test.assertMessage(edgeDistance(box.y, piece.y, bottom) >= 3
                    && edgeDistance(box.y + box.height, piece.y, bottom) >= 3, label + " band clearance");
                if (bottom >= box.y && piece.y <= box.y + box.height) {
                    Test.assertMessage(box.x - right >= 6 || piece.x - (box.x + box.width) >= 6,
                        label + " capsule gap");
                }
                assertBubbleGap(piece, Layout.HR_CENTER_X, Layout.HR_CENTER_Y, label);
                assertBubbleGap(piece, Layout.STRESS_CENTER_X, Layout.STRESS_CENTER_Y, label);
            }
        }
        return true;
    }

    function insideWell(x as Number, y as Number, well as CirclePart) as Boolean {
        var dx = x - well.x;
        var dy = y - well.y;
        return dx * dx + dy * dy <= well.radius * well.radius;
    }

    function edgeDistance(point as Number, start as Number, end as Number) as Number {
        return start > point ? start - point : (point > end ? point - end : 0);
    }

    function assertBubbleGap(piece as RectPart, x as Number, y as Number, label as String) as Void {
        var dy = edgeDistance(y, piece.y, piece.y + piece.height);
        if (dy <= Layout.BUBBLE_RADIUS + Layout.WATERLINE_BUBBLE_GUARD) {
            var dx = edgeDistance(x, piece.x, piece.x + piece.width);
            var clearance = Layout.BUBBLE_RADIUS + 6;
            Test.assertMessage(dx * dx + dy * dy >= clearance * clearance, label + " bubble gap");
        }
    }
}

import Toybox.Lang;
import Toybox.Test;

module V1 {
// The contour texture (Q43, stories 40-46, 67-68): its color in the static
// layer, and the contour pieces generated at build time
// (tools/contourgen/generate.py, resources-round-<W>x<H>/contours/) checked
// against the static layer's wells and against the counts generated with
// them (ContourCounts), so a layout change without regenerating the table
// fails here. The geometry is in TestGeometry.
(:test)
module ContourTest {
    // The texture is accent x 0.36: mint #335242 ("Final design: main
    // elements", Background), volt #4C5726 (the design's shade(C, 0.36)).
    (:test)
    function theStaticLayerCarriesTheTextureColor(logger as Test.Logger) as Boolean {
        Test.assertEqual(0x335242, FaceModel.staticLayer(TestConfigs.mintDefault()).contourColor);
        var config = FaceConfigs.defaultConfig();
        config.themeName = Themes.VOLT;
        Test.assertEqual(0x4C5726, FaceModel.staticLayer(FaceModel.resolve(config)).contourColor);
        return true;
    }

    // One piece decoded from the table: its line, pen and points ([x, y]).
    class Piece {
        public var line as Number;
        public var pen as Number;
        public var points as Array<[Number, Number]>;

        function initialize(line as Number, pen as Number, points as Array<[Number, Number]>) {
            self.line = line;
            self.pen = pen;
            self.points = points;
        }
    }

    // The generated table, decoded. Fails if it is not a run of headers
    // each followed by its points.
    function pieces() as Array<Piece> {
        var table = Contours.table();
        var out = [] as Array<Piece>;
        var i = 0;
        while (i < table.size()) {
            var header = table[i];
            Test.assertMessage(header < 0, "a piece must start with a header at " + i);
            header = -header;
            var count = header & Contours.BYTE_MASK;
            Test.assertMessage(count >= 2 && i + count < table.size(), "bad count at " + i);
            var points = [] as Array<[Number, Number]>;
            for (var k = 1; k <= count; k++) {
                var p = table[i + k];
                Test.assertMessage(p >= 0, "a point must not be negative at " + (i + k));
                points.add([p >> Contours.POINT_SHIFT, p & Contours.POINT_MASK]);
            }
            out.add(new Piece(header >> Contours.LINE_SHIFT,
                (header >> Contours.PEN_SHIFT) & Contours.BYTE_MASK, points));
            i += count + 1;
        }
        return out;
    }

    // Lines 1 to ContourCounts.LAST_LINE, the ones that reach the background
    // disc, in order outward from the peak; pen $.Layout.CONTOUR_PEN, every 5th
    // line $.Layout.CONTOUR_MAJOR_PEN (Q43).
    (:test)
    function everyLineThatReachesTheDiscIsThereInOrder(logger as Test.Logger) as Boolean {
        var all = pieces();
        var seen = new Array<Boolean>[ContourCounts.LAST_LINE + 1];
        var previous = 0;
        for (var i = 0; i < all.size(); i++) {
            var piece = all[i];
            Test.assertMessage(piece.line >= previous, "lines out of order at piece " + i);
            Test.assertMessage(piece.line >= 1 && piece.line <= ContourCounts.LAST_LINE, "line " + piece.line);
            Test.assertEqualMessage(piece.pen,
                piece.line % 5 == 0 ? $.Layout.CONTOUR_MAJOR_PEN : $.Layout.CONTOUR_PEN,
                "pen of line " + piece.line);
            seen[piece.line] = true;
            previous = piece.line;
        }
        for (var l = 1; l <= ContourCounts.LAST_LINE; l++) {
            Test.assertMessage(seen[l] == true, "no piece of line " + l);
        }
        return true;
    }

    // Every segment of every piece stays at least half a pen inside the
    // background disc and at least a pen width outside every well: the time
    // band, the round fields and the bottom field measured at their rims,
    // and the battery well (an arc band with round caps, no rim). The wells
    // come from the static layer, so moving one without running
    // scripts/gen-contours.sh fails here.
    (:test)
    function everyPieceKeepsItsMargins(logger as Test.Logger) as Boolean {
        var layer = FaceModel.staticLayer(TestConfigs.mintDefault());
        var rects = [layer.timeBandRim, layer.bottomFieldRim] as Array<RoundedRect>;
        var circles = [] as Array<Circle>;
        circles.addAll(layer.fieldRims);
        circles.addAll(layer.batteryCaps);
        var battery = layer.batteryWell;
        var all = pieces();
        var segments = 0;
        for (var i = 0; i < all.size(); i++) {
            var piece = all[i];
            var pen = piece.pen.toFloat();
            var inside = $.Layout.V1_DISC_RADIUS - pen / 2;
            var pts = piece.points;
            for (var k = 0; k < pts.size(); k++) {
                var r = TestGeometry.distance(pts[k][0], pts[k][1], $.Layout.CENTER_X,
                    $.Layout.CENTER_Y);
                Test.assertMessage(r <= inside,
                    "line " + piece.line + " point " + pts[k] + " is " + r + " from the center");
            }
            for (var k = 0; k + 1 < pts.size(); k++) {
                var a = [pts[k][0].toFloat(), pts[k][1].toFloat()] as [Float, Float];
                var b = [pts[k + 1][0].toFloat(), pts[k + 1][1].toFloat()] as [Float, Float];
                var where = "line " + piece.line + " segment " + pts[k] + "-" + pts[k + 1];
                for (var c = 0; c < circles.size(); c++) {
                    var circle = circles[c];
                    var d = TestGeometry.segmentPointDistance(a, b, circle.x.toFloat(),
                        circle.y.toFloat()) - circle.radius;
                    Test.assertMessage(d >= pen, where + " is " + d + " from a circle");
                }
                for (var c = 0; c < rects.size(); c++) {
                    var d = TestGeometry.segmentRectDistance(a, b, rects[c]);
                    Test.assertMessage(d >= pen, where + " is " + d + " from a rounded rect");
                }
                var d = TestGeometry.segmentArcDistance(a, b, battery);
                Test.assertMessage(d >= pen, where + " is " + d + " from the battery well");
                segments++;
            }
        }
        // Every segment the generator wrote is here (not empty, not stale).
        Test.assertEqualMessage(segments, ContourCounts.SEGMENTS, "segments");
        return true;
    }
}
}

import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

module V1 {
// Plane geometry for the shared tests (ContourTest and the property tests),
// exact, no sampling: distances, gaps between shapes, how far a shape
// reaches from the screen's center C ($.Layout.CENTER_X, $.Layout.CENTER_Y) and
// whether it stays on the screen. A gap is > 0 when two shapes are apart,
// 0 when they touch and < 0 when they overlap. Halves are exact
// (pen / 2.0), never integer division, so a half-pixel overflow is not
// truncated away.
(:test)
module TestGeometry {
    // The slack for comparing exact values computed in double precision
    // (a tick's stroke corner lies exactly on the screen's edge).
    const EPSILON = 1e-9d;

    // Shapes with a name each, for the messages.
    class Shapes {
        public var names as Array<String> = [] as Array<String>;
        public var items as Array<Object> = [] as Array<Object>;

        function initialize() {
        }

        function add(name as String, shape as Object) as Void {
            names.add(name);
            items.add(shape);
        }

        // Each shape of `shapes` as name[i].
        function addAll(name as String, shapes as Array<Circle> or Array<Arc> or Array<Line>)
                as Void {
            for (var i = 0; i < shapes.size(); i++) {
                add(name + "[" + i + "]", shapes[i]);
            }
        }
    }

    // ---- Distances (single precision, as ContourTest has always used) ----

    function distance(x1 as Numeric, y1 as Numeric, x2 as Numeric, y2 as Numeric) as Float {
        var dx = (x1 - x2).toFloat();
        var dy = (y1 - y2).toFloat();
        return Math.sqrt(dx * dx + dy * dy).toFloat();
    }

    // The distance from segment a-b to the point (px, py).
    function segmentPointDistance(a as [Float, Float], b as [Float, Float], px as Float,
            py as Float) as Float {
        var vx = b[0] - a[0];
        var vy = b[1] - a[1];
        var length2 = vx * vx + vy * vy;
        var t = 0.0;
        if (length2 > 0) {
            t = ((px - a[0]) * vx + (py - a[1]) * vy) / length2;
            t = t < 0 ? 0.0 : (t > 1 ? 1.0 : t);
        }
        return distance(a[0] + t * vx, a[1] + t * vy, px, py);
    }

    // Whether segments a-b and c-d cross.
    function crosses(a as [Float, Float], b as [Float, Float], c as [Float, Float],
            d as [Float, Float]) as Boolean {
        var d1 = cross(c, d, a);
        var d2 = cross(c, d, b);
        var d3 = cross(a, b, c);
        var d4 = cross(a, b, d);
        return ((d1 > 0) != (d2 > 0)) && ((d3 > 0) != (d4 > 0));
    }

    function cross(o as [Float, Float], p as [Float, Float], q as [Float, Float]) as Float {
        return (p[0] - o[0]) * (q[1] - o[1]) - (p[1] - o[1]) * (q[0] - o[0]);
    }

    // The distance from segment a-b to a rounded rect: to its inner rect
    // (inset by the radius; convex, so 0 if an end is inside or the segment
    // crosses an edge, else the least of the ends' distances to it and its
    // corners' distances to the segment), less the radius.
    function segmentRectDistance(a as [Float, Float], b as [Float, Float],
            rect as RoundedRect) as Float {
        var x0 = (rect.x + rect.radius).toFloat();
        var y0 = (rect.y + rect.radius).toFloat();
        var x1 = (rect.x + rect.width - rect.radius).toFloat();
        var y1 = (rect.y + rect.height - rect.radius).toFloat();
        var d = pointRectDistance(a, x0, y0, x1, y1);
        var db = pointRectDistance(b, x0, y0, x1, y1);
        d = db < d ? db : d;
        var corners = [[x0, y0], [x1, y0], [x1, y1], [x0, y1]] as Array<[Float, Float]>;
        for (var i = 0; i < 4 && d > 0; i++) {
            if (crosses(a, b, corners[i], corners[(i + 1) % 4])) {
                d = 0.0;
            }
        }
        for (var i = 0; i < 4 && d > 0; i++) {
            var dc = segmentPointDistance(a, b, corners[i][0], corners[i][1]);
            d = dc < d ? dc : d;
        }
        return d - rect.radius;
    }

    function pointRectDistance(p as [Float, Float], x0 as Float, y0 as Float, x1 as Float,
            y1 as Float) as Float {
        var dx = x0 - p[0] > p[0] - x1 ? x0 - p[0] : p[0] - x1;
        var dy = y0 - p[1] > p[1] - y1 ? y0 - p[1] : p[1] - y1;
        return distance(dx > 0 ? dx : 0.0, dy > 0 ? dy : 0.0, 0, 0);
    }

    // The distance from segment a-b to the band within pen / 2 of an arc in
    // the arc contract (its round caps are circles of their own, checked
    // with the other circles): 0 if the part of the segment inside the
    // arc's wedge crosses the arc's centerline, else | |p| - r | at its
    // nearest point, less pen / 2. Outside the wedge the arc's nearest
    // points are its ends, whose caps cover them.
    function segmentArcDistance(a as [Float, Float], b as [Float, Float], arc as Arc) as Float {
        var cx = arc.x.toFloat();
        var cy = arc.y.toFloat();
        // The wedge in math orientation (y up): from the end angle
        // counter-clockwise to the start angle (drawn clockwise from start
        // to end, sweep < 180).
        var start = Math.toRadians(arc.start);
        var end = Math.toRadians(arc.end);
        // Inside when cross(u_end, v) >= 0 and cross(v, u_start) >= 0, with
        // v = (px - cx, cy - py).
        var sides = [
            [-Math.sin(end), Math.cos(end)],
            [Math.sin(start), -Math.cos(start)]
        ] as Array<[Float, Float]>;
        var t0 = 0.0;
        var t1 = 1.0;
        for (var i = 0; i < 2; i++) {
            var fa = sides[i][0] * (a[0] - cx) + sides[i][1] * (cy - a[1]);
            var fb = sides[i][0] * (b[0] - cx) + sides[i][1] * (cy - b[1]);
            if (fa < 0 && fb < 0) {
                return 1000.0;
            }
            if (fa < 0 || fb < 0) {
                var t = fa / (fa - fb);
                if (fa < 0) {
                    t0 = t > t0 ? t : t0;
                } else {
                    t1 = t < t1 ? t : t1;
                }
            }
        }
        if (t0 > t1) {
            return 1000.0;
        }
        var p = [a[0] + t0 * (b[0] - a[0]), a[1] + t0 * (b[1] - a[1])] as [Float, Float];
        var q = [a[0] + t1 * (b[0] - a[0]), a[1] + t1 * (b[1] - a[1])] as [Float, Float];
        var near = segmentPointDistance(p, q, cx, cy);
        var farP = distance(p[0], p[1], cx, cy);
        var farQ = distance(q[0], q[1], cx, cy);
        var far = farP > farQ ? farP : farQ;
        var d = 0.0;
        if (far < arc.radius) {
            d = arc.radius - far;
        } else if (near > arc.radius) {
            d = near - arc.radius;
        }
        return d - arc.pen / 2.0;
    }

    // ---- Gaps between shapes ----

    // A rounded rect is its inner rect (shrunk by its radius on every side)
    // grown by its radius: [left, top, right, bottom].
    function innerRect(rect as RoundedRect) as [Float, Float, Float, Float] {
        return [
            (rect.x + rect.radius).toFloat(),
            (rect.y + rect.radius).toFloat(),
            (rect.x + rect.width - rect.radius).toFloat(),
            (rect.y + rect.height - rect.radius).toFloat()
        ];
    }

    function circleCircleGap(a as Circle, b as Circle) as Float {
        return distance(a.x, a.y, b.x, b.y) - a.radius - b.radius;
    }

    function circleRectGap(c as Circle, rect as RoundedRect) as Float {
        var r = innerRect(rect);
        return pointRectDistance([c.x.toFloat(), c.y.toFloat()], r[0], r[1], r[2], r[3])
            - rect.radius - c.radius;
    }

    // The inner rects' distance (the hypotenuse of the gaps on each axis)
    // less both radii.
    function rectRectGap(a as RoundedRect, b as RoundedRect) as Float {
        var p = innerRect(a);
        var q = innerRect(b);
        var dx = p[0] - q[2] > q[0] - p[2] ? p[0] - q[2] : q[0] - p[2];
        var dy = p[1] - q[3] > q[1] - p[3] ? p[1] - q[3] : q[1] - p[3];
        return distance(dx > 0 ? dx : 0.0, dy > 0 ? dy : 0.0, 0, 0) - a.radius - b.radius;
    }

    // The least distance from the inner rect's edges to the arc's band, less
    // the rect's radius; the arc's caps are circles, checked on their own.
    // An arc wholly inside the inner rect crosses no edge, so an arc whose
    // end or middle lies inside it overlaps.
    function rectArcGap(rect as RoundedRect, arc as Arc) as Float {
        var r = innerRect(rect);
        var points = arcPoints(arc);
        for (var i = 0; i < points.size(); i++) {
            if (pointRectDistance(points[i], r[0], r[1], r[2], r[3]) == 0) {
                return -(rect.radius + arc.pen / 2.0);
            }
        }
        var corners = [[r[0], r[1]], [r[2], r[1]], [r[2], r[3]], [r[0], r[3]]]
            as Array<[Float, Float]>;
        var d = 1000.0;
        for (var i = 0; i < 4; i++) {
            var edge = segmentArcDistance(corners[i], corners[(i + 1) % 4], arc);
            d = edge < d ? edge : d;
        }
        return d - rect.radius;
    }

    // The circle's center as a segment of length 0.
    function circleArcGap(c as Circle, arc as Arc) as Float {
        var p = [c.x.toFloat(), c.y.toFloat()] as [Float, Float];
        return segmentArcDistance(p, p, arc) - c.radius;
    }

    // An arc's start, middle and end on its centerline (Connect IQ degrees:
    // 0 = 3 o'clock, counter-clockwise; drawn clockwise from start).
    function arcPoints(arc as Arc) as Array<[Float, Float]> {
        var angles = [arc.start.toFloat(), arc.start - arc.sweep / 2.0, arc.end.toFloat()]
            as Array<Float>;
        var points = [] as Array<[Float, Float]>;
        for (var i = 0; i < angles.size(); i++) {
            var a = Math.toRadians(angles[i]);
            points.add([(arc.x + arc.radius * Math.cos(a)).toFloat(),
                (arc.y - arc.radius * Math.sin(a)).toFloat()]);
        }
        return points;
    }

    // The gap between two wells or targets: circles, rounded rects and arcs
    // (an arc's caps are circles of their own).
    function gap(a as Object, b as Object) as Float {
        if (b instanceof Circle && !(a instanceof Circle)) {
            return gap(b, a);
        }
        if (b instanceof RoundedRect && a instanceof Arc) {
            return gap(b, a);
        }
        if (a instanceof Circle) {
            if (b instanceof Circle) {
                return circleCircleGap(a, b);
            }
            if (b instanceof RoundedRect) {
                return circleRectGap(a, b);
            }
            if (b instanceof Arc) {
                return circleArcGap(a, b);
            }
        } else if (a instanceof RoundedRect) {
            if (b instanceof RoundedRect) {
                return rectRectGap(a, b);
            }
            if (b instanceof Arc) {
                return rectArcGap(a, b);
            }
        }
        Test.assertMessage(false, "no gap between these two kinds of shape");
        return 0.0;
    }

    // ---- How far a shape reaches from the screen's center ----

    function fromCenter(x as Numeric, y as Numeric) as Double {
        var dx = x.toDouble() - $.Layout.CENTER_X;
        var dy = y.toDouble() - $.Layout.CENTER_Y;
        return Math.sqrt(dx * dx + dy * dy).toDouble();
    }

    function maxRadiusCircle(c as Circle) as Double {
        return fromCenter(c.x, c.y) + c.radius;
    }

    // Exact: the farthest point is on a corner circle, whose center is a
    // corner of the inner rect.
    function maxRadiusRect(rect as RoundedRect) as Double {
        var x0 = rect.x + rect.radius;
        var y0 = rect.y + rect.radius;
        var x1 = rect.x + rect.width - rect.radius;
        var y1 = rect.y + rect.height - rect.radius;
        var corners = [[x0, y0], [x1, y0], [x1, y1], [x0, y1]] as Array<[Number, Number]>;
        var far = 0.0d;
        for (var i = 0; i < corners.size(); i++) {
            var r = fromCenter(corners[i][0], corners[i][1]);
            far = r > far ? r : far;
        }
        return far + rect.radius;
    }

    // The whole circle's band, so an upper bound for a part of it.
    function maxRadiusArc(arc as Arc) as Double {
        return fromCenter(arc.x, arc.y) + arc.radius + arc.pen / 2.0d;
    }

    function maxRadius(shape as Object) as Double {
        if (shape instanceof Circle) {
            return maxRadiusCircle(shape);
        }
        if (shape instanceof RoundedRect) {
            return maxRadiusRect(shape);
        }
        if (shape instanceof Arc) {
            return maxRadiusArc(shape);
        }
        if (shape instanceof Line) {
            var corners = strokeCorners(shape);
            var far = 0.0d;
            for (var i = 0; i < corners.size(); i++) {
                var r = fromCenter(corners[i][0], corners[i][1]);
                far = r > far ? r : far;
            }
            return far;
        }
        Test.assertMessage(false, "no reach for this kind of shape");
        return 0.0d;
    }

    // ---- Staying on the screen ----

    // The four corners of a line's stroke: its ends moved pen / 2 each way
    // across the line.
    function strokeCorners(line as Line) as Array<[Double, Double]> {
        var dx = (line.x2 - line.x1).toDouble();
        var dy = (line.y2 - line.y1).toDouble();
        var length = Math.sqrt(dx * dx + dy * dy).toDouble();
        var half = line.pen / 2.0d;
        var nx = length > 0 ? -dy / length * half : half;
        var ny = length > 0 ? dx / length * half : 0.0d;
        return [
            [line.x1 + nx, line.y1 + ny], [line.x1 - nx, line.y1 - ny],
            [line.x2 + nx, line.y2 + ny], [line.x2 - nx, line.y2 - ny]
        ] as Array<[Double, Double]>;
    }

    // The box the shape lies in: [left, top, right, bottom]. A whole circle
    // for an arc, so an upper bound for a part of it.
    function bounds(shape as Object) as [Double, Double, Double, Double] {
        if (shape instanceof Circle) {
            return [shape.x - shape.radius.toDouble(), shape.y - shape.radius.toDouble(),
                shape.x + shape.radius.toDouble(), shape.y + shape.radius.toDouble()];
        }
        if (shape instanceof RoundedRect) {
            return [shape.x.toDouble(), shape.y.toDouble(),
                (shape.x + shape.width).toDouble(), (shape.y + shape.height).toDouble()];
        }
        if (shape instanceof Arc) {
            var r = shape.radius + shape.pen / 2.0d;
            return [shape.x - r, shape.y - r, shape.x + r, shape.y + r];
        }
        if (shape instanceof Line) {
            var corners = strokeCorners(shape);
            var box = [corners[0][0], corners[0][1], corners[0][0], corners[0][1]]
                as [Double, Double, Double, Double];
            for (var i = 1; i < corners.size(); i++) {
                box[0] = corners[i][0] < box[0] ? corners[i][0] : box[0];
                box[1] = corners[i][1] < box[1] ? corners[i][1] : box[1];
                box[2] = corners[i][0] > box[2] ? corners[i][0] : box[2];
                box[3] = corners[i][1] > box[3] ? corners[i][1] : box[3];
            }
            return box;
        }
        Test.assertMessage(false, "no bounds for this kind of shape");
        return [0.0d, 0.0d, 0.0d, 0.0d];
    }

    // Fails unless every shape lies in [0, W] x [0, H].
    function assertOnTheScreen(shapes as Shapes, what as String) as Void {
        var w = $.Layout.SCREEN_WIDTH;
        var h = $.Layout.SCREEN_HEIGHT;
        for (var i = 0; i < shapes.items.size(); i++) {
            var b = bounds(shapes.items[i]);
            if (b[0] < -EPSILON || b[1] < -EPSILON || b[2] > w + EPSILON || b[3] > h + EPSILON) {
                Test.assertMessage(false, what + " " + shapes.names[i] + " spans x "
                    + b[0].format("%.3f") + " to " + b[2].format("%.3f") + ", y "
                    + b[1].format("%.3f") + " to " + b[3].format("%.3f") + ", outside the "
                    + w + "x" + h + " screen");
            }
        }
    }

    // Fails unless every shape reaches at most `limit` from the center.
    function assertWithin(shapes as Shapes, limit as Numeric, limitName as String,
            what as String) as Void {
        for (var i = 0; i < shapes.items.size(); i++) {
            var r = maxRadius(shapes.items[i]);
            if (r > limit + EPSILON) {
                Test.assertMessage(false, what + " " + shapes.names[i] + " reaches r "
                    + r.format("%.3f") + " > " + limitName + " " + limit);
            }
        }
    }

    // ---- Text and containment ----

    // The box of a text drawn from line top `top` at `x`, `width` wide:
    // from its cap height above the baseline down to the baseline.
    function textBox(x as Number, top as Number, width as Number, font as FontEntry)
            as RoundedRect {
        return new RoundedRect(x, top + font.base - font.capHeight, width, font.capHeight, 0, 0);
    }

    // Inside a rounded rect, its edge included, for any point (the face's
    // FaceModel.insideRoundedRect takes whole pixels only).
    function insideRoundedRectF(x as Numeric, y as Numeric, rect as RoundedRect) as Boolean {
        var px = x.toDouble();
        var py = y.toDouble();
        var x0 = (rect.x + rect.radius).toDouble();
        var y0 = (rect.y + rect.radius).toDouble();
        var x1 = (rect.x + rect.width - rect.radius).toDouble();
        var y1 = (rect.y + rect.height - rect.radius).toDouble();
        var nx = px < x0 ? x0 : (px > x1 ? x1 : px);
        var ny = py < y0 ? y0 : (py > y1 ? y1 : py);
        var dx = px - nx;
        var dy = py - ny;
        return dx * dx + dy * dy <= rect.radius * rect.radius + EPSILON;
    }

    // Fails unless the box's four corners lie in the rounded rect (convex,
    // so the whole box does).
    function assertBoxInside(box as RoundedRect, rect as RoundedRect, what as String) as Void {
        var xs = [box.x, box.x + box.width] as Array<Number>;
        var ys = [box.y, box.y + box.height] as Array<Number>;
        for (var i = 0; i < 2; i++) {
            for (var j = 0; j < 2; j++) {
                if (!insideRoundedRectF(xs[i], ys[j], rect)) {
                    Test.assertMessage(false, what + ": corner (" + xs[i] + ", " + ys[j]
                        + ") is outside " + describe(rect));
                }
            }
        }
    }

    function describe(rect as RoundedRect) as String {
        return "the rounded rect x " + rect.x + " y " + rect.y + " w " + rect.width + " h "
            + rect.height + " r " + rect.radius;
    }
}
}

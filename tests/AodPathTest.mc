import Toybox.Lang;
import Toybox.Test;

// The Always On burn-in shift (Q68), through FaceModel.computeAod: a loop of
// 32 steps within the shift radius on both axes, one pixel on one axis each
// minute, including 23:59 to 00:00, no coordinate held for three minutes,
// and the time and the date moved together. The shift is in pixels at every
// size, so these run on every size.
(:test)
module AodPathTest {
    const MINUTES_PER_DAY = 1440;
    const PATH_LENGTH = 32;

    function config() as ResolvedFaceConfig {
        return FaceModel.resolve(new FaceConfig("mint"));
    }

    // The Always On frame at a minute of the day.
    function frameAt(minuteOfDay as Number) as AodFrame {
        var s = CatalogSnapshots.aod();
        s.hour = minuteOfDay / 60;
        s.minute = minuteOfDay % 60;
        return FaceModel.computeAod(s, config());
    }

    // The shift [x, y] at each of the first PATH_LENGTH minutes of the day.
    function firstLoop() as Array<Array<Number> > {
        var path = new Array<Array<Number> >[PATH_LENGTH];
        for (var m = 0; m < PATH_LENGTH; m++) {
            var f = frameAt(m);
            path[m] = [f.offsetX, f.offsetY] as Array<Number>;
        }
        return path;
    }

    function abs(value as Number) as Number {
        return value < 0 ? -value : value;
    }

    // Every minute of the day takes the step of its minute mod 32, within
    // the shift radius, and the loop's 32 steps are all different.
    (:test)
    function the32StepLoopRepeatsAllDayWithinTheRadius(logger as Test.Logger) as Boolean {
        var path = firstLoop();
        var radius = Layout.AOD_SHIFT_RADIUS;
        for (var m = 0; m < MINUTES_PER_DAY; m++) {
            var f = frameAt(m);
            var step = path[m % PATH_LENGTH];
            Test.assertMessage(f.offsetX == step[0] && f.offsetY == step[1],
                "minute " + m + " is not step " + (m % PATH_LENGTH));
            Test.assertMessage(abs(f.offsetX) <= radius && abs(f.offsetY) <= radius,
                "minute " + m + " shifts by " + f.offsetX + ", " + f.offsetY);
        }
        for (var a = 0; a < PATH_LENGTH; a++) {
            for (var b = a + 1; b < PATH_LENGTH; b++) {
                Test.assertMessage(path[a][0] != path[b][0] || path[a][1] != path[b][1],
                    "steps " + a + " and " + b + " are the same");
            }
        }
        // The loop starts at (-radius, 0), as in the design's spec.
        Test.assertEqual(-radius, path[0][0]);
        Test.assertEqual(0, path[0][1]);
        return true;
    }

    // From each minute to the next, around the loop, the shift moves by one
    // pixel on exactly one axis.
    (:test)
    function everyMinuteMovesOnePixelOnOneAxis(logger as Test.Logger) as Boolean {
        var path = firstLoop();
        for (var m = 0; m < PATH_LENGTH; m++) {
            var a = path[m];
            var b = path[(m + 1) % PATH_LENGTH];
            Test.assertEqualMessage(1, abs(b[0] - a[0]) + abs(b[1] - a[1]),
                "step " + m + " to the next");
        }
        return true;
    }

    // 1440 is a multiple of 32, so midnight closes the loop with one step.
    (:test)
    function midnightIsOneStepToo(logger as Test.Logger) as Boolean {
        var last = frameAt(MINUTES_PER_DAY - 1);
        var first = frameAt(0);
        Test.assertEqual(1, abs(first.offsetX - last.offsetX) + abs(first.offsetY - last.offsetY));
        return true;
    }

    // No x and no y stays the same for three minutes in a row.
    (:test)
    function noCoordinateIsHeldForThreeMinutes(logger as Test.Logger) as Boolean {
        var path = firstLoop();
        for (var m = 0; m < PATH_LENGTH; m++) {
            var a = path[m];
            var b = path[(m + 1) % PATH_LENGTH];
            var c = path[(m + 2) % PATH_LENGTH];
            for (var axis = 0; axis < 2; axis++) {
                Test.assertMessage(a[axis] != b[axis] || b[axis] != c[axis],
                    "axis " + axis + " held from step " + m);
            }
        }
        return true;
    }

    // The time, the weekday and the date move together, by the shift, from
    // the awake frame's places.
    (:test)
    function theTimeAndDateMoveTogetherByTheShift(logger as Test.Logger) as Boolean {
        var awake = FaceModel.compute(CatalogSnapshots.aod(), config());
        for (var m = 0; m < PATH_LENGTH; m++) {
            var s = CatalogSnapshots.aod();
            s.minute = m;
            var f = FaceModel.computeAod(s, config());
            var dx = f.offsetX;
            var dy = f.offsetY;
            var at = FaceModel.compute(s, config());
            Test.assertEqual(at.time.x + dx, f.time.x);
            Test.assertEqual(at.time.y + dy, f.time.y);
            Test.assertEqual(at.weekday.x + dx, f.weekday.x);
            Test.assertEqual(at.weekday.y + dy, f.weekday.y);
            Test.assertEqual(at.date.x + dx, f.date.x);
            Test.assertEqual(awake.date.y + dy, f.date.y);
        }
        return true;
    }
}

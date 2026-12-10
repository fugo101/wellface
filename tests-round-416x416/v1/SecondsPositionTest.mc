import Toybox.Lang;
import Toybox.Test;

module V1 {
// SecondsTest's test of where the seconds sit on the 416x416 canvas:
// left-aligned at x 309 on the time's baseline y 155. Expected positions
// come from the design (x 309, baseline 155) and the 26 px number font's
// own file (resources-round-416x416/fonts/number_medium.fnt: base 28).
// Same module as tests/v1/SecondsTest.mc, whose helpers it uses.
(:test)
module SecondsTest {
    // Stories 5, 7: left-aligned at x 309, so the hours and minutes never
    // move; the line top is the baseline 155 minus the font's base 28; in
    // the ink, like the time.
    (:test)
    function secondsSitAfterTheMinutesOnTheTimesBaseline(logger as Test.Logger) as Boolean {
        var seconds = [0, 11, 59] as Array<Number>;
        for (var i = 0; i < seconds.size(); i++) {
            var frame = FaceModel.compute(at(seconds[i]), config());
            Test.assertEqual(309, frame.secondsX);
            Test.assertEqual(127, frame.secondsY);
            Test.assertEqual(0x000000, frame.secondsColor);
            Test.assertEqual(114, frame.timeX);
        }
        return true;
    }
}
}

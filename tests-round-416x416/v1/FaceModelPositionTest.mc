import Toybox.Lang;
import Toybox.Test;

module V1 {
// FaceModelTest's tests that pin positions, sizes and font metrics of the
// 416x416 layout (time, date, battery bar, round and bottom fields, Always
// On, long-press targets). Same module as tests/v1/FaceModelTest.mc, whose
// helpers they use.
(:test)
module FaceModelTest {
    // The line top to baseline distance of a generated font.
    function baseOf(font as FontId) as Number {
        return FontCatalog.entry(font).base;
    }

    // A box from x, width wide, centered on x 208 to within half a pixel.
    function assertCenteredOn208(x as Number, width as Number) as Void {
        var twiceCenter = 2 * x + width;
        Test.assert(twiceCenter == 416 || twiceCenter == 415 || twiceCenter == 417);
    }

    // The static layer's well centered on (x, y), asserted to be there.
    function wellAt(x as Number, y as Number) as Circle {
        return circleAt(mintLayer().fieldWells, x, y);
    }

    function assertCircle(circle as Circle, x as Number, y as Number, radius as Number,
            color as Number) as Void {
        Test.assertEqual(x, circle.x);
        Test.assertEqual(y, circle.y);
        Test.assertEqual(radius, circle.radius);
        Test.assertEqual(color, circle.color);
    }

    // The long-press target at a touch point, asserted to be a hit.
    function targetAt(x as Number, y as Number) as LongPressTarget {
        var target = FaceModel.longPressTarget(x, y, config());
        Test.assert(target != null);
        return target as LongPressTarget;
    }

    // A hit on `field`, opening the metric the mapping shows there.
    function assertTarget(x as Number, y as Number, field as Field) as Void {
        var target = targetAt(x, y);
        Test.assertEqual(field, target.field);
        Test.assertEqual(config().metricOf(field), target.metric);
    }

    function assertMiss(x as Number, y as Number) as Void {
        Test.assert(FaceModel.longPressTarget(x, y, config()) == null);
    }

    (:test)
    function timeIsCenteredOnX208(logger as Test.Logger) as Boolean {
        var frame = frameAt(8, 42);
        var centerTwice = 2 * frame.timeX + frame.timeWidth;
        Test.assert(centerTwice >= 415 && centerTwice <= 417);
        return true;
    }

    (:test)
    function timeBaselineIsAtY155(logger as Test.Logger) as Boolean {
        // The renderer draws from the line top, which sits `base` above the baseline.
        Test.assertEqual(155, frameAt(8, 42).timeY + baseOf(FONT_V1_TIME));
        return true;
    }

    // Q8/Q16: the 86 px time font has tabular digits of 42 px and a 21 px
    // colon, so "08:42" is 4 x 42 + 21 = 189 px wide, from x 208 - 94 = 114
    // (the design's 113.5 in integer math); timeBaselineIsAtY155 places it
    // vertically.
    (:test)
    function time0842Is189PxWideFromX114(logger as Test.Logger) as Boolean {
        var frame = frameAt(8, 42);
        Test.assertEqual(42, FontCatalog.entry(FONT_V1_TIME).widths['0']);
        Test.assertEqual(21, FontCatalog.entry(FONT_V1_TIME).widths[':']);
        Test.assertEqual(189, frame.timeWidth);
        Test.assertEqual(114, frame.timeX);
        return true;
    }

    // The band (64, 78, 288, 88), radius 24, in the accent; its black well is
    // the band grown by the 6 px well: (58, 72, 300, 100), radius 30.
    (:test)
    function timeBandSitsInItsBlackWell(logger as Test.Logger) as Boolean {
        var layer = mintLayer();
        assertRoundedRect(layer.timeBand, 64, 78, 288, 88, 24, 0x8EE3B8);
        assertRoundedRect(layer.timeBandWell, 58, 72, 300, 100, 30, 0x000000);
        return true;
    }

    // Q39: a 2 px rim in the well-rim color just outside the time band's
    // well: (56, 70, 304, 104), radius 32.
    (:test)
    function timeBandWellHasA2PxRim(logger as Test.Logger) as Boolean {
        assertRoundedRect(mintLayer().timeBandRim, 56, 70, 304, 104, 32, 0x446D58);
        return true;
    }

    // Q39: each round field's rim is its well (r R + 6) grown by 2 px, at
    // the field's center, in the well-rim color: left (88, 252) r 46, center
    // (208, 262) r 68, right (328, 252) r 46.
    (:test)
    function roundFieldWellsHave2PxRims(logger as Test.Logger) as Boolean {
        var rims = mintLayer().fieldRims;
        Test.assertEqual(3, rims.size());
        assertCircle(circleAt(rims, 88, 252), 88, 252, 46, 0x446D58);
        assertCircle(circleAt(rims, 208, 262), 208, 262, 68, 0x446D58);
        assertCircle(circleAt(rims, 328, 252), 328, 252, 46, 0x446D58);
        return true;
    }

    // Q39: the bottom field's pill (126, 336, 164, 40), radius 20, is its own
    // well; its rim is the pill grown by 2 px: (124, 334, 168, 44), radius 22.
    (:test)
    function bottomFieldPillHasA2PxRim(logger as Test.Logger) as Boolean {
        assertRoundedRect(mintLayer().bottomFieldRim, 124, 334, 168, 44, 22, 0x446D58);
        return true;
    }

    (:test)
    function mintUnlitBatterySegmentsAreGaugeTrack(logger as Test.Logger) as Boolean {
        var segments = mintLayer().batteryTrack;
        Test.assertEqual(0x2E3330, segments[0].color);
        Test.assertEqual(180, segments[0].radius);
        Test.assertEqual(4, segments[0].pen);
        return true;
    }

    // Design -36 to +36 deg, r 180, pen 12: ciq 126 clockwise to 54.
    (:test)
    function batteryWellSpansDesignMinus36ToPlus36(logger as Test.Logger) as Boolean {
        var well = mintLayer().batteryWell;
        Test.assertEqual(126, well.start);
        Test.assertEqual(54, well.end);
        Test.assertEqual(72, well.sweep);
        Test.assertEqual(180, well.radius);
        Test.assertEqual(12, well.pen);
        Test.assertEqual(0x000000, well.color);
        return true;
    }

    // At design +-36 deg, r 180: x = 208 +- 105.8, y = 208 - 145.6.
    (:test)
    function batteryWellHasRoundCapsAtBothEnds(logger as Test.Logger) as Boolean {
        var caps = mintLayer().batteryCaps;
        Test.assertEqual(2, caps.size());
        Test.assertEqual(102, caps[0].x);
        Test.assertEqual(62, caps[0].y);
        Test.assertEqual(314, caps[1].x);
        Test.assertEqual(62, caps[1].y);
        Test.assertEqual(6, caps[0].radius);
        Test.assertEqual(0x000000, caps[1].color);
        return true;
    }

    // The date font bakes 2 px of letter spacing into every xadvance, the
    // last glyph's too, but the design spaces letters only between
    // characters: the date's width leaves out exactly one trailing
    // tracking. A single "I" advances 7 px and measures 7 - 2 = 5.
    (:test)
    function dateTextWidthLeavesOutOneTrailingTracking(logger as Test.Logger) as Boolean {
        Test.assertEqual(2, FontCatalog.entry(FONT_DATE).letterSpacing);
        Test.assertEqual(7, FaceModel.textWidth("I", FontCatalog.entry(FONT_DATE)));
        Test.assertEqual(5, FaceModel.dateTextWidth("I"));
        Test.assertEqual(97, FaceModel.textWidth("THU 12/11", FontCatalog.entry(FONT_DATE)));
        Test.assertEqual(95, FaceModel.dateTextWidth("THU 12/11"));
        return true;
    }

    // The '/' is a glyph of the date font, 10 px wide (2 px tracking
    // included), so "THU 12/11" advances THU (40) + " " (5) + "12" (22) +
    // "/" (10) + "11" (20) = 97 px, and measures 97 - 2 = 95 px.
    (:test)
    function thu1211Is95PxWide(logger as Test.Logger) as Boolean {
        Test.assertEqual(10, FontCatalog.entry(FONT_DATE).widths['/']);
        Test.assertEqual(95, frameOnDate("Thu", 5, 12, 11).dateWidth);
        return true;
    }

    // The pill is the text plus 14 px on each side: 95 + 28 = 123 wide, from
    // x 208 - 61 = 147, at (147, 162, 123, 28), radius 14, ink fill.
    (:test)
    function thu1211FillsItsPill(logger as Test.Logger) as Boolean {
        var pill = frameOnDate("Thu", 5, 12, 11).datePill;
        assertRoundedRect(pill, 147, 162, 123, 28, 14, 0x000000);
        return true;
    }

    // The text is centered on x 208: 95 px from x 208 - 47 = 161.
    (:test)
    function thu1211IsCenteredOnX208(logger as Test.Logger) as Boolean {
        var frame = frameOnDate("Thu", 5, 12, 11);
        Test.assertEqual(161, frame.dateX);
        assertCenteredOn208(frame.datePill.x, frame.datePill.width);
        return true;
    }

    // The date's ink (its measured width, without the trailing tracking) is
    // centered on x 208, whatever the date: "THU 12/11" is 95 px from 161
    // (2 x 161 + 95 = 417), "WEDNESDAY 28/11" 183 px from 117, "I 11/11"
    // 60 px from 178.
    (:test)
    function dateInkIsCenteredOnX208(logger as Test.Logger) as Boolean {
        var thu = frameOnDate("Thu", 5, 12, 11);
        assertCenteredOn208(thu.dateX, thu.dateWidth);
        var wed = frameOnDate("Wednesday", 4, 28, 11);
        Test.assertEqual(117, wed.dateX);
        assertCenteredOn208(wed.dateX, wed.dateWidth);
        var oneLetter = frameOnDate("I", 6, 11, 11);
        Test.assertEqual(178, oneLetter.dateX);
        assertCenteredOn208(oneLetter.dateX, oneLetter.dateWidth);
        return true;
    }

    // The weekday starts the centered group (x 161); the day/month starts
    // after the weekday and the space, letter spacing included: "THU "
    // advances 40 + 5 = 45, so x 206, and "12/11" measures 52 - 2 = 50 px,
    // ending at 256 = 161 + 95, the whole date's end.
    (:test)
    function dayMonthStartsAfterTheWeekdayAndTheSpace(logger as Test.Logger) as Boolean {
        var frame = frameOnDate("Thu", 5, 12, 11);
        Test.assertEqual(161, frame.dateX);
        Test.assertEqual(206, frame.dayMonthX);
        Test.assertEqual(frame.dateX + frame.dateWidth,
            frame.dayMonthX + FaceModel.dateTextWidth(frame.dayMonth));
        return true;
    }

    // Q21: the Vietnamese short weekday is the accent run: "T5 12/11"
    // advances T5 (24) + " " (5) + 12/11 (52) = 81 and measures 79 px, from
    // x 208 - 39 = 169; the day/month starts at 169 + 29 = 198.
    (:test)
    function vietnameseShortWeekdayIsTheAccentRun(logger as Test.Logger) as Boolean {
        var thu5 = fromCodePoints([0x54, 0x68, 0x1EE9, 0x20, 0x35] as Array<Number>);
        var frame = frameOnDate(thu5, 5, 12, 11);
        Test.assertEqual("T5", frame.weekday);
        Test.assertEqual("12/11", frame.dayMonth);
        Test.assertEqual(79, frame.dateWidth);
        Test.assertEqual(169, frame.dateX);
        Test.assertEqual(198, frame.dayMonthX);
        Test.assertEqual(frame.dateX + frame.dateWidth,
            frame.dayMonthX + FaceModel.dateTextWidth(frame.dayMonth));
        return true;
    }

    // The date's capitals (cap height 12) span y 170-182, centered on 176,
    // so the baseline sits on 176 + 6 = 182.
    (:test)
    function dateBaselineSitsOnY182(logger as Test.Logger) as Boolean {
        Test.assertEqual(182, frameOnDate("Thu", 5, 12, 11).dateY + baseOf(FONT_DATE));
        return true;
    }

    // Every real dd/mm date is wider than 68 px, but a one-letter weekday
    // shows the minimum still holds: "I 11/11" advances I (7) + " " (5) +
    // 5 x 10 = 62 px and measures 62 - 2 = 60 px, and 60 + 28 = 88 < 96.
    // The limit itself: 68 px gives exactly 96, 69 px gives 97.
    (:test)
    function shortDateKeepsTheMinimumPillWidth(logger as Test.Logger) as Boolean {
        var frame = frameOnDate("I", 6, 11, 11);
        Test.assertEqual("I 11/11", frame.date);
        Test.assertEqual(60, frame.dateWidth);
        Test.assertEqual(96, frame.datePill.width);
        Test.assertEqual(96, FaceModel.datePillWidth(68));
        Test.assertEqual(97, FaceModel.datePillWidth(69));
        return true;
    }

    // "WEDNESDAY 28/11" advances 125 + 60 = 185 px and measures 185 - 2 =
    // 183 px, a pill of 183 + 28 = 211 from x 208 - 105 = 103.
    (:test)
    function longerNameGrowsThePillCenteredOnX208(logger as Test.Logger) as Boolean {
        var frame = frameOnDate("Wednesday", 4, 28, 11);
        var pill = frame.datePill;
        Test.assertEqual("WEDNESDAY 28/11", frame.date);
        Test.assertEqual(183, frame.dateWidth);
        Test.assertEqual(211, pill.width);
        Test.assertEqual(103, pill.x);
        Test.assert(pill.width <= 272);
        assertCenteredOn208(pill.x, pill.width);
        assertCenteredOn208(frame.dateX, frame.dateWidth);
        return true;
    }

    // Q33 at its edge, with widths from the date font: 10 x M (170) + I (7)
    // + E (12) = 189, + " 12/11" (57) = 246 px advanced, 246 - 2 = 244 px
    // measured, a pill of exactly 272 from x 72, is kept; 10 x M (170) + I
    // (7) + R (13) = 190 makes 247 - 2 = 245 px, a 273 px pill, and falls
    // back, although the band is 288 px wide.
    (:test)
    function pillOfExactlyTheMaximumWidthIsKept(logger as Test.Logger) as Boolean {
        var frame = frameOnDate("MMMMMMMMMMIE", 5, 12, 11);
        Test.assertEqual("MMMMMMMMMMIE 12/11", frame.date);
        Test.assertEqual(244, frame.dateWidth);
        Test.assertEqual(272, frame.datePill.width);
        Test.assertEqual(72, frame.datePill.x);
        return true;
    }

    (:test)
    function pillOnePixelWiderThanTheMaximumFallsBack(logger as Test.Logger) as Boolean {
        Test.assertEqual(245, FaceModel.dateTextWidth("MMMMMMMMMMIR 12/11"));
        Test.assertEqual(273, FaceModel.datePillWidth(245));
        Test.assertEqual("THU 12/11", dateOf("MMMMMMMMMMIR", 5, 12, 11));
        return true;
    }

    // Stories 27, 28: a lit gauge has a round cap at each end, a filled
    // circle of radius pen / 2 on the ring's centerline, in the arc's color.
    // Body Battery 56 on the center ring (208, 262, r 54, pen 12) sweeps
    // design 0 to 201: caps r 6 at (208, 208) and (208 + 54 sin 201, 262 -
    // 54 cos 201) = (188.65, 312.41) -> (189, 312).
    (:test)
    function litGaugeHasRoundCapsAtBothEnds(logger as Test.Logger) as Boolean {
        var caps = bodyBatteryAt(56).caps;
        Test.assertEqual(2, caps.size());
        assertCircle(caps[0], 208, 208, 6, 0x8EE3B8);
        assertCircle(caps[1], 189, 312, 6, 0x8EE3B8);
        return true;
    }

    // The caps take the warning color with the arc: stress 27 on the left
    // ring (88, 252, r 35, pen 6) sweeps 97 deg, caps r 3 at (88, 217) and
    // (122.74, 256.27) -> (123, 256); stress 80 is red.
    (:test)
    function capsFollowTheArcAndItsColor(logger as Test.Logger) as Boolean {
        var caps = stressAt(27).caps;
        Test.assertEqual(2, caps.size());
        assertCircle(caps[0], 88, 217, 3, 0x8EE3B8);
        assertCircle(caps[1], 123, 256, 3, 0x8EE3B8);
        var red = stressAt(80).caps;
        Test.assertEqual(0xFF4D4D, red[0].color);
        Test.assertEqual(0xFF4D4D, red[1].color);
        return true;
    }

    // Stories 29, 30: a white dot of radius 3 at the end of the Body
    // Battery gauge, on its centerline (the end cap's center), whatever the
    // warning color: (189, 312) at 56; Body Battery 10 (red) sweeps 36 deg,
    // dot at (239.74, 218.31) -> (240, 218).
    (:test)
    function bodyBatteryGaugeEndsInAWhiteDot(logger as Test.Logger) as Boolean {
        var dot = bodyBatteryAt(56).dot;
        Test.assert(dot != null);
        assertCircle(dot as Circle, 189, 312, 3, 0xFFFFFF);
        var red = bodyBatteryAt(10).dot;
        Test.assert(red != null);
        assertCircle(red as Circle, 240, 218, 3, 0xFFFFFF);
        return true;
    }

    // Story 31: lit zone segments have caps too, two per segment in its
    // zone's color: zone 1 on the right ring (328, 252, r 35, pen 6) spans
    // design 9 to 63, caps r 3 at (333.48, 217.43) -> (333, 217) and
    // (359.19, 236.11) -> (359, 236).
    (:test)
    function litZoneSegmentsHaveRoundCaps(logger as Test.Logger) as Boolean {
        var caps = heartRateAt(100).caps;
        Test.assertEqual(2, caps.size());
        assertCircle(caps[0], 333, 217, 3, 0xB4B4B4);
        assertCircle(caps[1], 359, 236, 3, 0xB4B4B4);
        Test.assertEqual(10, heartRateAt(200).caps.size());
        Test.assertEqual(0, heartRateAt(95).caps.size());
        return true;
    }

    // Story 32: the unlit zone segments in the static layer have caps in
    // the track color, two per segment; the gauges' full-ring tracks have
    // none.
    (:test)
    function unlitZoneSegmentsHaveRoundCapsAndRingTracksNone(logger as Test.Logger)
            as Boolean {
        var caps = mintLayer().fieldTrackCaps;
        Test.assertEqual(10, caps.size());
        assertCircle(circleAt(caps, 333, 217), 333, 217, 3, 0x2E3330);
        assertCircle(circleAt(caps, 323, 217), 323, 217, 3, 0x2E3330);
        assertCircle(circleAt(caps, 344, 283), 344, 283, 3, 0x2E3330);
        return true;
    }

    // Story 9: the center field's number is Manrope ExtraBold 48, centered on
    // x 208 by its measured width ("5" 28 + "6" 30 px in the generated font),
    // whatever metric it shows.
    (:test)
    function centerNumberIs48PxCenteredOnX208(logger as Test.Logger) as Boolean {
        var field = positionWith(FIELD_CENTER, 56);
        Test.assertEqual(FONT_NUMBER_LARGE, field.numberFont);
        Test.assertEqual(58, field.numberWidth);
        assertCenteredOn208(field.numberX, field.numberWidth);
        var dashes = positionWith(FIELD_CENTER, null);
        Test.assertEqual(FONT_NUMBER_LARGE, dashes.numberFont);
        assertCenteredOn208(dashes.numberX, dashes.numberWidth);
        Test.assertEqual(FONT_NUMBER_LARGE, positionWith(FIELD_CENTER, 100).numberFont);
        return true;
    }

    // The center number's digits are vertically centered on y 274: with a
    // 35 px cap height the baseline sits on 274 + 17 = 291. The renderer
    // draws from the line top, `base` above the baseline.
    (:test)
    function centerBaselineSitsOnY291(logger as Test.Logger) as Boolean {
        Test.assertEqual(291, positionWith(FIELD_CENTER, 56).numberY + baseOf(FONT_NUMBER_LARGE));
        Test.assertEqual(291, positionWith(FIELD_CENTER, null).numberY + baseOf(FONT_NUMBER_LARGE));
        return true;
    }

    // Each round field's icon slot stays with the position whatever it
    // shows: left (76, 222), center (196, 219), right (316, 222).
    (:test)
    function iconSlotsStayWithThePosition(logger as Test.Logger) as Boolean {
        // Left to right.
        var fields = Layout.ROUND_FIELDS;
        var xs = [76, 196, 316] as Array<Number>;
        var ys = [222, 219, 222] as Array<Number>;
        for (var i = 0; i < fields.size(); i++) {
            var field = positionWith(fields[i], null);
            Test.assertEqual(xs[i], field.iconX);
            Test.assertEqual(ys[i], field.iconY);
        }
        return true;
    }

    // Each round field's ring stays with the position, whatever track its
    // metric needs: left (88, 252) and right (328, 252) r 35 (the design's
    // ring centerline, 38 - 6 / 2), pen 6; center (208, 262) r 54 (60 -
    // 12 / 2), pen 12.
    (:test)
    function ringsStayWithThePosition(logger as Test.Logger) as Boolean {
        var xs = [88, 208, 328] as Array<Number>;
        var ys = [252, 262, 252] as Array<Number>;
        var radii = [35, 54, 35] as Array<Number>;
        var pens = [6, 12, 6] as Array<Number>;
        for (var i = 0; i < xs.size(); i++) {
            var tracks = tracksAt(xs[i], ys[i]);
            Test.assert(tracks.size() > 0);
            for (var t = 0; t < tracks.size(); t++) {
                Test.assertEqual(radii[i], tracks[t].radius);
                Test.assertEqual(pens[i], tracks[t].pen);
            }
        }
        return true;
    }

    // The center field sits in a black well of r 60 + 6 around (208, 262).
    (:test)
    function centerFieldHasABlackWell(logger as Test.Logger) as Boolean {
        var well = wellAt(208, 262);
        Test.assertEqual(66, well.radius);
        Test.assertEqual(0x000000, well.color);
        return true;
    }

    // Centered on the field's x 88 by the measured width in its font:
    // "27" is 16 + 14 px at 26 px.
    (:test)
    function leftNumberIsCenteredOnX88(logger as Test.Logger) as Boolean {
        var field = positionWith(FIELD_LEFT, 27);
        Test.assertEqual(30, field.numberWidth);
        Test.assertEqual(73, field.numberX);
        return true;
    }

    // The digits are vertically centered on y 266: at 26 px (cap height 19)
    // the baseline sits on 266 + 9 = 275; at 22 px (cap 16) on 274.
    (:test)
    function leftNumberBaselineFollowsItsFont(logger as Test.Logger) as Boolean {
        Test.assertEqual(275, positionWith(FIELD_LEFT, 27).numberY + baseOf(FONT_NUMBER_MEDIUM));
        Test.assertEqual(274, positionWith(FIELD_LEFT, 1000).numberY + baseOf(FONT_NUMBER_SMALL));
        return true;
    }

    // The left field sits in a black well of r 38 + 6 around (88, 252).
    (:test)
    function leftFieldHasABlackWell(logger as Test.Logger) as Boolean {
        var well = wellAt(88, 252);
        Test.assertEqual(44, well.radius);
        Test.assertEqual(0x000000, well.color);
        return true;
    }

    // Story 17 for the right field: 62 is 26 px, centered on x 328 ("6" 16 +
    // "2" 16 px), its digits centered on y 266 (baseline 266 + 9 = 275); 4
    // characters are 22 px. Whatever metric it shows.
    (:test)
    function rightNumberSizeFollowsItsLength(logger as Test.Logger) as Boolean {
        var field = positionWith(FIELD_RIGHT, 62);
        Test.assertEqual(FONT_NUMBER_MEDIUM, field.numberFont);
        Test.assertEqual(32, field.numberWidth);
        Test.assertEqual(312, field.numberX);
        Test.assertEqual(275, field.numberY + baseOf(FONT_NUMBER_MEDIUM));
        Test.assertEqual(FONT_NUMBER_SMALL, positionWith(FIELD_RIGHT, 1000).numberFont);
        return true;
    }

    // The right field sits in a black well of r 38 + 6 around (328, 252).
    (:test)
    function rightFieldHasABlackWell(logger as Test.Logger) as Boolean {
        var well = wellAt(328, 252);
        Test.assertEqual(44, well.radius);
        Test.assertEqual(0x000000, well.color);
        return true;
    }

    // Story 22, design frame 1: "1.147" (22 px, 53 wide) right-aligned at
    // x 228, "/ 3.110" (Bold 15, 47 wide) left-aligned at x 233, the foot
    // at (140, 344). It fits: 175 >= 164 and 280 <= 286.
    (:test)
    function stepsAndGoalSitAtTheirAnchors(logger as Test.Logger) as Boolean {
        var field = bottomAt(1147, 3110);
        Test.assertEqual("1.147", field.number);
        Test.assertEqual(FONT_NUMBER_SMALL, field.numberFont);
        Test.assertEqual(175, field.numberX);
        Test.assertEqual("/ 3.110", field.goal);
        Test.assertEqual(233, field.goalX);
        Test.assertEqual((0xE003).toChar().toString(), field.icon);
        Test.assertEqual(140, field.iconX);
        Test.assertEqual(344, field.iconY);
        return true;
    }

    // Story 28: "10.000" is 77 px at 22 (would start at 151 < 164), so it
    // drops to 18 px (62 wide) at the same anchor: 228 - 62 = 166. The goal
    // "/ 11.111" (49) ends at 282 <= 286, so the foot and goal stay.
    (:test)
    function fiveDigitStepsShrinkTo18(logger as Test.Logger) as Boolean {
        var field = bottomAt(10000, 11111);
        Test.assertEqual(FONT_NUMBER_XSMALL, field.numberFont);
        Test.assertEqual(166, field.numberX);
        Test.assertEqual("/ 11.111", field.goal);
        Test.assertEqual(233, field.goalX);
        Test.assertEqual((0xE003).toChar().toString(), field.icon);
        return true;
    }

    // The number's left edge on the limit: "2.004" (64 px) starts at 164
    // and stays at 22 px; "2.000" (65 px) would start at 163, so it drops to
    // 18 px (53 wide): 228 - 53 = 175.
    (:test)
    function numberStartingAt164StaysAt22(logger as Test.Logger) as Boolean {
        var fits = bottomAt(2004, null);
        Test.assertEqual(FONT_NUMBER_SMALL, fits.numberFont);
        Test.assertEqual(164, fits.numberX);
        var shrunk = bottomAt(2000, null);
        Test.assertEqual(FONT_NUMBER_XSMALL, shrunk.numberFont);
        Test.assertEqual(175, shrunk.numberX);
        return true;
    }

    // The goal's right edge on the limit: "/ 10.117" (53 px) ends at 286 and
    // stays beside the foot; "/ 10.112" (54 px) would end at 287, so the
    // foot hides and the text is centered.
    (:test)
    function goalEndingAt286KeepsTheFoot(logger as Test.Logger) as Boolean {
        var fits = bottomAt(1147, 10117);
        Test.assertEqual((0xE003).toChar().toString(), fits.icon);
        Test.assertEqual(233, fits.goalX);
        Test.assertEqual("", bottomAt(1147, 10112).icon);
        return true;
    }

    // The centered group on the limit: "100.000" (74 at 18) + 5 +
    // "/ 111.117" (57) = 136 keeps the goal, number at 208 - 68 = 140 and
    // goal at 140 + 74 + 5 = 219; "/ 111.112" (58) makes 137, so the goal
    // is dropped.
    (:test)
    function centeredGroupOf136KeepsTheGoal(logger as Test.Logger) as Boolean {
        var fits = bottomAt(100000, 111117);
        Test.assertEqual("/ 111.117", fits.goal);
        Test.assertEqual(140, fits.numberX);
        Test.assertEqual(219, fits.goalX);
        Test.assertEqual("", bottomAt(100000, 111112).goal);
        return true;
    }

    // Q24: "/ 10.000" (61 px) would end at 294 > 286 whatever the number's
    // size, so the foot hides and "1.147" (18 px, 43) + 5 + 61 = 109 px is
    // centered on 208: number at 208 - 54 = 154, goal at 154 + 43 + 5 = 202.
    (:test)
    function aFiveDigitGoalHidesTheFootAndCentersTheText(logger as Test.Logger) as Boolean {
        var field = bottomAt(1147, 10000);
        Test.assertEqual("", field.icon);
        Test.assertEqual(FONT_NUMBER_XSMALL, field.numberFont);
        Test.assertEqual("/ 10.000", field.goal);
        Test.assertEqual(154, field.numberX);
        Test.assertEqual(202, field.goalX);
        return true;
    }

    // "12.345" (58 at 18) + 5 + "/ 20.000" (63) = 126 px, centered:
    // number at 208 - 63 = 145, goal at 145 + 58 + 5 = 208.
    (:test)
    function fiveDigitStepsAndGoalCenterWithoutTheFoot(logger as Test.Logger) as Boolean {
        var field = bottomAt(12345, 20000);
        Test.assertEqual("", field.icon);
        Test.assertEqual(145, field.numberX);
        Test.assertEqual(208, field.goalX);
        return true;
    }

    // Q34: "100.000" (74 at 18) + 5 + "/ 200.000" (73) = 152 > 136, so
    // "/ goal" is dropped and the number alone is centered: 208 - 37 = 171.
    (:test)
    function sixDigitStepsDropTheGoal(logger as Test.Logger) as Boolean {
        var field = bottomAt(100000, 200000);
        Test.assertEqual("100.000", field.number);
        Test.assertEqual("", field.goal);
        Test.assertEqual("", field.icon);
        Test.assertEqual(FONT_NUMBER_XSMALL, field.numberFont);
        Test.assertEqual(171, field.numberX);
        return true;
    }

    // Q25, design frame 7 changed: goal reached shows the foot and "3.512"
    // (22 px, 56 wide) centered as a group of 24 + 4 + 56 = 84 px: foot at
    // 208 - 42 = 166, number at 166 + 28 = 194; no "/ goal".
    (:test)
    function goalReachedCentersFootAndNumber(logger as Test.Logger) as Boolean {
        var field = bottomAt(3512, 3110);
        Test.assertEqual(166, field.iconX);
        Test.assertEqual(344, field.iconY);
        Test.assertEqual(FONT_NUMBER_SMALL, field.numberFont);
        Test.assertEqual(194, field.numberX);
        Test.assertEqual("", field.goal);
        return true;
    }

    // Five digits reached: 24 + 4 + 70 = 98 px fits within 136 at 22 px:
    // foot at 208 - 49 = 159, number at 187.
    (:test)
    function goalReachedWithFiveDigitsStaysAt22(logger as Test.Logger) as Boolean {
        var field = bottomAt(12345, 10000);
        Test.assertEqual(FONT_NUMBER_SMALL, field.numberFont);
        Test.assertEqual(159, field.iconX);
        Test.assertEqual(187, field.numberX);
        Test.assertEqual("", field.goal);
        return true;
    }

    // Reached, on the limit: "1.000.014" (108 px) makes a 24 + 4 + 108 = 136
    // group and stays at 22 px (foot at 140, number at 168); "1.000.001"
    // (109) would make 137, so it drops to 18 px (88 wide): a 116 px group,
    // foot at 208 - 58 = 150, number at 178.
    (:test)
    function reachedGroupOf136StaysAt22(logger as Test.Logger) as Boolean {
        var fits = bottomAt(1000014, 3110);
        Test.assertEqual(FONT_NUMBER_SMALL, fits.numberFont);
        Test.assertEqual(140, fits.iconX);
        Test.assertEqual(168, fits.numberX);
        var shrunk = bottomAt(1000001, 3110);
        Test.assertEqual(FONT_NUMBER_XSMALL, shrunk.numberFont);
        Test.assertEqual(150, shrunk.iconX);
        Test.assertEqual(178, shrunk.numberX);
        return true;
    }

    // The pill is (126, 336, 164, 40) with radius 20, reached or not: 8 px
    // below the center field's well, which ends at y 262 + 66 = 328.
    (:test)
    function bottomFieldPillIsTheDesignedRoundedRect(logger as Test.Logger) as Boolean {
        var values = [1147, 3512] as Array<Number>;
        for (var i = 0; i < values.size(); i++) {
            var pill = bottomAt(values[i], 3110).pill;
            Test.assertEqual(126, pill.x);
            Test.assertEqual(336, pill.y);
            Test.assertEqual(164, pill.width);
            Test.assertEqual(40, pill.height);
            Test.assertEqual(20, pill.radius);
        }
        return true;
    }

    // Story 30: missing steps are "--" in gray (18 px wide, at 228 - 18 =
    // 210), still with "/ goal" when the goal is known.
    (:test)
    function missingStepsAreGrayDashesWithTheGoal(logger as Test.Logger) as Boolean {
        var field = bottomAt(null, 3110);
        Test.assertEqual("--", field.number);
        Test.assertEqual(0x8C8C8C, field.numberColor);
        Test.assertEqual(210, field.numberX);
        Test.assertEqual("/ 3.110", field.goal);
        Test.assertEqual(233, field.goalX);
        return true;
    }

    // Story 29: goal 0 or missing shows the steps without "/ goal", in the
    // not-reached style.
    (:test)
    function noGoalShowsStepsWithoutGoal(logger as Test.Logger) as Boolean {
        var goals = [0, null] as Array<Number?>;
        for (var i = 0; i < goals.size(); i++) {
            var field = bottomAt(1147, goals[i]);
            Test.assertEqual("1.147", field.number);
            Test.assertEqual(0xFFFFFF, field.numberColor);
            Test.assertEqual("", field.goal);
            Test.assertEqual(175, field.numberX);
            Test.assertEqual(0x000000, field.pill.color);
        }
        return true;
    }

    // Steps and goal both missing: "--" in gray only.
    (:test)
    function stepsAndGoalMissingShowGrayDashesOnly(logger as Test.Logger) as Boolean {
        var field = bottomAt(null, null);
        Test.assertEqual("--", field.number);
        Test.assertEqual(0x8C8C8C, field.numberColor);
        Test.assertEqual("", field.goal);
        Test.assertEqual(210, field.numberX);
        Test.assertEqual((0xE003).toChar().toString(), field.icon);
        Test.assertEqual(140, field.iconX);
        return true;
    }

    // Digits centered on y 356: baseline 356 + 16 / 2 = 364 at 22 px and
    // 356 + 13 / 2 = 362 at 18 px. The goal (Bold 15, cap 11) on y 357:
    // baseline 357 + 5 = 362.
    (:test)
    function stepTextSitsOnItsBaselines(logger as Test.Logger) as Boolean {
        var field = bottomAt(1147, 3110);
        Test.assertEqual(364, field.numberY + baseOf(FONT_NUMBER_SMALL));
        Test.assertEqual(362, field.goalY + baseOf(FONT_GOAL));
        Test.assertEqual(362, bottomAt(10000, 11111).numberY + baseOf(FONT_NUMBER_XSMALL));
        return true;
    }

    // Q12: the AOD time is filled. Stories 37, 56: in the same font, size
    // and position as the normal time (08:42 is 4 x 42 + 21 = 189 px wide,
    // from x 208 - 94 = 114; baseline 155), moved by the minute's offset.
    (:test)
    function aodTimeSitsWhereTheNormalTimeIsMovedByTheOffset(logger as Test.Logger) as Boolean {
        var aod = aodAt(8, 42);
        Test.assertEqual("08:42", aod.time);
        Test.assertEqual(114 + aod.offsetX, aod.timeX);
        Test.assertEqual(155 - baseOf(FONT_V1_TIME) + aod.offsetY, aod.timeY);
        return true;
    }

    // The AOD time is measured with the time font's own table, so it lands
    // exactly on the normal time, whatever the digits: the digits are
    // tabular, so "00:00", "11:11" and "23:59" are all 189 px wide, from
    // x 114.
    (:test)
    function aodTimeIsMeasuredWithTheTimeTable(logger as Test.Logger) as Boolean {
        var times = [[0, 0], [11, 11], [23, 59]] as Array<Array<Number> >;
        for (var i = 0; i < times.size(); i++) {
            var aod = aodAt(times[i][0], times[i][1]);
            var normal = frameAt(times[i][0], times[i][1]);
            Test.assertEqual(114 + aod.offsetX, aod.timeX);
            Test.assertEqual(normal.timeX + aod.offsetX, aod.timeX);
            Test.assertEqual(normal.timeY + aod.offsetY, aod.timeY);
        }
        return true;
    }

    // Stories 37, 38: the AOD date is the normal date text at the normal
    // position ("THU 12/11" measures 95 px, from x 208 - 47 = 161; baseline
    // 182 - base 18 = line top 164), moved by the minute's offset, as one
    // run in the AOD color.
    (:test)
    function aodDateSitsWhereTheNormalDateIsMovedByTheOffset(logger as Test.Logger) as Boolean {
        var aod = aodOnDate("Thu", 5, 12, 11);
        Test.assertEqual("THU 12/11", aod.date);
        Test.assertEqual(161 + aod.offsetX, aod.dateX);
        Test.assertEqual(164 + aod.offsetY, aod.dateY);
        Test.assertEqual(0x6BAA8A, aod.dateColor);
        return true;
    }

    // Q12: the date pill is an outline whose outer edge is the normal pill's
    // edge, so the outer pill is the normal pill (147, 162, 123, 28), radius
    // 14, filled in the AOD color and moved by the minute's offset.
    (:test)
    function aodOuterPillIsTheNormalPillMovedByTheOffset(logger as Test.Logger) as Boolean {
        var aod = aodOnDate("Thu", 5, 12, 11);
        assertRoundedRect(aod.datePill, 147 + aod.offsetX, 162 + aod.offsetY, 123, 28, 14,
            0x6BAA8A);
        return true;
    }

    // Q12: the outline is 3 px: the inner pill is the outer one inset by 3
    // on every side, (150, 165, 117, 22), radius 14 - 3 = 11, filled black
    // over it.
    (:test)
    function aodInnerPillIsTheOuterInsetBy3PxInBlack(logger as Test.Logger) as Boolean {
        var aod = aodOnDate("Thu", 5, 12, 11);
        assertRoundedRect(aod.datePillInner, 150 + aod.offsetX, 165 + aod.offsetY, 117, 22, 11,
            0x000000);
        return true;
    }

    // Both pills move with every minute's offset, the outline staying 3 px.
    (:test)
    function aodPillsMoveTogetherWithTheOffset(logger as Test.Logger) as Boolean {
        for (var m = 0; m < 12; m++) {
            var snapshot = snapshotOnDate("Thu", 5, 12, 11);
            snapshot.minute = m;
            var aod = FaceModel.computeAod(snapshot, config());
            Test.assertEqual(147 + aod.offsetX, aod.datePill.x);
            Test.assertEqual(162 + aod.offsetY, aod.datePill.y);
            Test.assertEqual(aod.datePill.x + 3, aod.datePillInner.x);
            Test.assertEqual(aod.datePill.y + 3, aod.datePillInner.y);
        }
        return true;
    }

    // A longer name grows the AOD pill as it grows the normal one:
    // "WEDNESDAY 28/11" measures 185 - 2 = 183 px, a pill of 183 + 2 x 14 =
    // 211 from x 208 - 105 = 103, so the inner pill is 205 wide from x 106.
    (:test)
    function aodPillFollowsTheNormalPillWidth(logger as Test.Logger) as Boolean {
        var aod = aodOnDate("Wednesday", 4, 28, 11);
        Test.assertEqual(211, aod.datePill.width);
        Test.assertEqual(103 + aod.offsetX, aod.datePill.x);
        Test.assertEqual(205, aod.datePillInner.width);
        Test.assertEqual(106 + aod.offsetX, aod.datePillInner.x);
        return true;
    }

    // Story 41: holding the center field opens the metric it shows (Body
    // Battery by default). Its well is the circle (208, 262) r 60 + 6.
    (:test)
    function holdInTheCenterWellTargetsTheCenterField(logger as Test.Logger) as Boolean {
        assertTarget(208, 262, FIELD_CENTER);
        return true;
    }

    // Story 42: holding the left field opens its metric (stress by
    // default). (88, 295) is 43 px
    // below the field's center (88, 252): outside the field (r 38) but
    // inside its well (r 44).
    (:test)
    function holdInTheLeftWellTargetsTheLeftField(logger as Test.Logger) as Boolean {
        assertTarget(88, 295, FIELD_LEFT);
        return true;
    }

    // Story 43: holding the right field opens its metric (heart rate by
    // default). (371, 252) is
    // 43 px right of the field's center (328, 252).
    (:test)
    function holdInTheRightWellTargetsTheRightField(logger as Test.Logger) as Boolean {
        assertTarget(371, 252, FIELD_RIGHT);
        return true;
    }

    // The well's edge is the limit: 44 px from the left field's center
    // (y 296) hits, 45 px (y 297) misses.
    (:test)
    function leftWellEdgeIsTheLimit(logger as Test.Logger) as Boolean {
        assertTarget(88, 296, FIELD_LEFT);
        assertMiss(88, 297);
        return true;
    }

    // The right well's edge is the limit: 44 px right of the right field's
    // center (x 372) hits, 45 px (x 373) misses.
    (:test)
    function rightWellEdgeIsTheLimit(logger as Test.Logger) as Boolean {
        assertTarget(372, 252, FIELD_RIGHT);
        assertMiss(373, 252);
        return true;
    }

    // The center well's top edge is the limit: y 196 (262 - 66) hits, y 195
    // misses. Nothing else is a target there: the date pill (y 162-190) is
    // not one, and the time band's well and rim end at y 174.
    (:test)
    function centerWellTopEdgeIsTheLimit(logger as Test.Logger) as Boolean {
        assertTarget(208, 196, FIELD_CENTER);
        assertMiss(208, 195);
        return true;
    }

    // The center well ends at y 328 (262 + 66): y 327 is still the center
    // field.
    (:test)
    function holdJustAboveTheCenterWellEdgeIsTheCenterField(logger as Test.Logger) as Boolean {
        assertTarget(208, 327, FIELD_CENTER);
        return true;
    }

    // The center well's edge is the limit: y 328 (66 px below the center)
    // hits, y 329 misses.
    (:test)
    function centerWellEdgeIsTheLimit(logger as Test.Logger) as Boolean {
        assertTarget(208, 328, FIELD_CENTER);
        assertMiss(208, 329);
        return true;
    }

    // The round wells' rims are not part of a target: 1-2 px outside a
    // round well (center r 67-68 below (208, 262), left r 46 below (88,
    // 252), right r 46 right of (328, 252)) all miss.
    (:test)
    function holdOnAWellRimMisses(logger as Test.Logger) as Boolean {
        assertMiss(208, 329);
        assertMiss(208, 330);
        assertMiss(88, 298);
        assertMiss(374, 252);
        return true;
    }

    // Q45: the bottom field's target is its pill (126, 336, 164, 40) padded
    // 10 px left, right and below and 4 px above: the rounded rect (116,
    // 332, 184, 54) with radius 27, its ends half circles around (143, 359)
    // and (273, 359). Its top edge is the limit: y 332 hits, y 331 misses;
    // the pill's rim (y 334-335) is inside it.
    (:test)
    function bottomFieldTopEdgeIsTheLimit(logger as Test.Logger) as Boolean {
        assertTarget(208, 332, FIELD_BOTTOM);
        assertTarget(208, 334, FIELD_BOTTOM);
        assertMiss(208, 331);
        return true;
    }

    // Its bottom edge: y 386 (332 + 54) hits, y 387 misses.
    (:test)
    function bottomFieldBottomEdgeIsTheLimit(logger as Test.Logger) as Boolean {
        assertTarget(208, 386, FIELD_BOTTOM);
        assertMiss(208, 387);
        return true;
    }

    // Its sides, on the ends' centers' line (y 359): x 116 and 300 hit,
    // x 115 and 301 miss.
    (:test)
    function bottomFieldSidesAreTheLimit(logger as Test.Logger) as Boolean {
        assertTarget(116, 359, FIELD_BOTTOM);
        assertTarget(300, 359, FIELD_BOTTOM);
        assertMiss(115, 359);
        assertMiss(301, 359);
        return true;
    }

    // The 4 px of background between the center well (ends y 328) and the
    // bottom field's target (starts y 332) is a miss.
    (:test)
    function holdInTheGapAboveTheBottomFieldMisses(logger as Test.Logger) as Boolean {
        assertMiss(208, 330);
        assertMiss(208, 331);
        return true;
    }

    // Story 44: holding the bottom field opens its metric (steps), on the
    // pill and in the padding around it.
    (:test)
    function holdInTheBottomFieldTargetsTheBottomField(logger as Test.Logger) as Boolean {
        assertTarget(208, 337, FIELD_BOTTOM);
        assertTarget(208, 356, FIELD_BOTTOM);
        assertTarget(208, 380, FIELD_BOTTOM);
        assertTarget(120, 359, FIELD_BOTTOM);
        return true;
    }

    // The target's left end is a half circle around (143, 359), r 27.
    // (125, 340) is 18 px left and 19 px up from it: inside (324 + 361 <=
    // 729).
    (:test)
    function holdJustInsideABottomFieldCornerHits(logger as Test.Logger) as Boolean {
        assertTarget(125, 340, FIELD_BOTTOM);
        return true;
    }

    // (122, 340) is inside the target's bounding box but 21 px left and 19
    // px up from the end's center: outside the arc (441 + 361 > 729).
    (:test)
    function holdJustOutsideABottomFieldCornerMisses(logger as Test.Logger) as Boolean {
        assertMiss(122, 340);
        return true;
    }

    // Q45: the bezel ring is no longer a target (a 14 px band at the
    // screen's edge was too hard to hold): its band (194 < distance <= 208),
    // at the top, the bottom and the side, misses.
    (:test)
    function holdOnTheBezelRingMisses(logger as Test.Logger) as Boolean {
        assertMiss(208, 6);
        assertMiss(208, 13);
        assertMiss(208, 0);
        assertMiss(0, 208);
        assertMiss(208, 410);
        return true;
    }

    // Beyond the round screen: 209 px from the center, and the corner of
    // the square canvas.
    (:test)
    function holdOutsideTheScreenMisses(logger as Test.Logger) as Boolean {
        assertMiss(208, -1);
        assertMiss(0, 0);
        return true;
    }

    // Story 45: holding the time band does nothing: its middle (y 78 + 42 =
    // 120), its well's top edge (y 72) and its rim (y 70).
    (:test)
    function holdOnTheTimeBandMisses(logger as Test.Logger) as Boolean {
        assertMiss(208, 120);
        assertMiss(208, 72);
        assertMiss(208, 70);
        return true;
    }

    // Story 45: holding the date pill does nothing. Its middle is y 162 + 14
    // = 176, above the center well's top edge (262 - 66 = 196).
    (:test)
    function holdOnTheDatePillMisses(logger as Test.Logger) as Boolean {
        assertMiss(208, 176);
        return true;
    }

    // Story 45: holding the battery bar does nothing. Its middle sits on
    // r 180 at 12 o'clock.
    (:test)
    function holdOnTheBatteryBarMisses(logger as Test.Logger) as Boolean {
        assertMiss(208, 28);
        return true;
    }

    // Story 45: holding the background between the fields does nothing.
    // (150, 300) is 58 px left of and 44 px below the center well's center
    // (3364 + 1936 > 66 x 66 = 4356), and far from the left well.
    (:test)
    function holdOnTheBackgroundMisses(logger as Test.Logger) as Boolean {
        assertMiss(150, 300);
        return true;
    }
}
}

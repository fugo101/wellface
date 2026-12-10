import Toybox.Lang;
import Toybox.Test;

module V1 {
// Every declaration here is (:test) so no test code reaches a release build.
(:test)
module FaceModelTest {

    // Helpers stay unannotated: the (:test) module keeps them out of release builds.

    // Frames are built from the built-in face config with the mint theme.
    // Tests of a metric's look find its field through the config (fieldOf);
    // tests of a field's own geometry go by position, whatever metric it
    // shows.
    function config() as ResolvedFaceConfig {
        return TestConfigs.mintDefault();
    }

    function compute(snapshot as Snapshot) as Frame {
        return FaceModel.compute(snapshot, config());
    }

    function frameAt(hour as Number, minute as Number) as Frame {
        return compute(new Snapshot(hour, minute));
    }

    // The round field the default mapping shows `metric` in, asserted to be
    // one.
    function fieldOf(metric as Metric) as Field {
        var fields = Layout.ROUND_FIELDS;
        for (var i = 0; i < fields.size(); i++) {
            if (config().metricOf(fields[i]) == metric) {
                return fields[i];
            }
        }
        Test.assertMessage(false, "no round field shows metric " + metric);
        return FIELD_LEFT;
    }

    // The geometry of the round field showing `metric`.
    function geometryOf(metric as Metric) as RoundField {
        return Layout.roundField(fieldOf(metric));
    }

    function roundFieldIn(frame as Frame, field as Field) as FieldFrame {
        if (field == FIELD_LEFT) {
            return frame.leftField;
        }
        return field == FIELD_CENTER ? frame.centerField : frame.rightField;
    }

    // The round field showing `metric` at `value` (with sample zones).
    function shownWith(metric as Metric, value as Number?) as FieldFrame {
        var snapshot = new Snapshot(8, 42);
        snapshot.setValue(metric, value);
        snapshot.heartRateZones = zones();
        return roundFieldIn(compute(snapshot), fieldOf(metric));
    }

    // The round field at `field`, its metric (whichever the mapping shows
    // there) at `value`.
    function positionWith(field as Field, value as Number?) as FieldFrame {
        var snapshot = new Snapshot(8, 42);
        snapshot.setValue(config().metricOf(field), value);
        snapshot.heartRateZones = zones();
        return roundFieldIn(compute(snapshot), field);
    }

    function mintLayer() as StaticLayer {
        return FaceModel.staticLayer(config());
    }

    function frameWithBattery(battery as Number?) as Frame {
        var snapshot = new Snapshot(8, 42);
        snapshot.battery = battery;
        return compute(snapshot);
    }

    // weekdayNumber: 1 = Sunday ... 7 = Saturday (FORMAT_SHORT).
    // day: 1-31; month: 1-12.
    function snapshotOnDate(weekdayName as String?, weekdayNumber as Number, day as Number,
            month as Number) as Snapshot {
        var snapshot = new Snapshot(8, 42);
        snapshot.weekdayName = weekdayName;
        snapshot.weekdayNumber = weekdayNumber;
        snapshot.day = day;
        snapshot.month = month;
        return snapshot;
    }

    function frameOnDate(weekdayName as String?, weekdayNumber as Number, day as Number,
            month as Number) as Frame {
        return compute(snapshotOnDate(weekdayName, weekdayNumber, day, month));
    }

    function dateOf(weekdayName as String?, weekdayNumber as Number, day as Number,
            month as Number) as String {
        return frameOnDate(weekdayName, weekdayNumber, day, month).date;
    }

    // A string spelled out code point by code point, so tests state exactly
    // what the watch returns (precomposed or combining).
    function fromCodePoints(codePoints as Array<Number>) as String {
        var text = "";
        for (var i = 0; i < codePoints.size(); i++) {
            text += codePoints[i].toChar();
        }
        return text;
    }

    function litAt(battery as Number?) as Number {
        return frameWithBattery(battery).batteryLit.size();
    }

    function litColorAt(battery as Number) as Number {
        return frameWithBattery(battery).batteryLit[0].color;
    }

    // Steps is the only goal metric, so the bottom field and the bezel ring
    // (which take only goal metrics, Q40) show it.
    function frameWithSteps(steps as Number?, goal as Number?) as Frame {
        var snapshot = new Snapshot(8, 42);
        snapshot.setValue(METRIC_STEPS, steps);
        snapshot.setGoal(METRIC_STEPS, goal);
        return compute(snapshot);
    }

    function bodyBatteryAt(bodyBattery as Number?) as FieldFrame {
        return shownWith(METRIC_BODY_BATTERY, bodyBattery);
    }

    function stressAt(stress as Number?) as FieldFrame {
        return shownWith(METRIC_STRESS, stress);
    }

    function bottomAt(steps as Number?, goal as Number?) as BottomFieldFrame {
        return frameWithSteps(steps, goal).bottomField;
    }

    // Sample HR_ZONE_SPORT_GENERIC zones (50-100% of a max HR of 192): 0-4 are the lower bounds of zones 1-5, 5 is max.
    function zones() as Array<Number> {
        return [96, 115, 134, 154, 173, 192] as Array<Number>;
    }

    // The field showing heart rate, with these zones.
    function heartRateWithZones(heartRate as Number?, heartRateZones as Array<Number>?)
            as FieldFrame {
        var snapshot = new Snapshot(8, 42);
        snapshot.setValue(METRIC_HEART_RATE, heartRate);
        snapshot.heartRateZones = heartRateZones;
        return roundFieldIn(compute(snapshot), fieldOf(METRIC_HEART_RATE));
    }

    function heartRateAt(heartRate as Number?) as FieldFrame {
        return shownWith(METRIC_HEART_RATE, heartRate);
    }

    function litZonesAt(heartRate as Number?) as Number {
        return heartRateAt(heartRate).arcs.size();
    }

    // The circle centered on (x, y), asserted to be there.
    function circleAt(circles as Array<Circle>, x as Number, y as Number) as Circle {
        for (var i = 0; i < circles.size(); i++) {
            if (circles[i].x == x && circles[i].y == y) {
                return circles[i];
            }
        }
        Test.assertMessage(false, "no circle at " + x + ", " + y);
        return circles[0];
    }

    // The static layer's track arcs centered on (x, y), in order.
    function tracksAt(x as Number, y as Number) as Array<Arc> {
        var tracks = mintLayer().fieldTracks;
        var found = [] as Array<Arc>;
        for (var i = 0; i < tracks.size(); i++) {
            if (tracks[i].x == x && tracks[i].y == y) {
                found.add(tracks[i]);
            }
        }
        return found;
    }

    // The single track arc centered on (x, y), asserted to be there.
    function trackAt(x as Number, y as Number) as Arc {
        var found = tracksAt(x, y);
        Test.assertEqual(1, found.size());
        return found[0];
    }

    // The gauge arc of a field, asserted to be there.
    function gaugeOf(field as FieldFrame) as Arc {
        Test.assertEqual(1, field.arcs.size());
        return field.arcs[0];
    }

    function assertRoundedRect(rect as RoundedRect, x as Number, y as Number, width as Number,
            height as Number, radius as Number, color as Number) as Void {
        Test.assertEqual(x, rect.x);
        Test.assertEqual(y, rect.y);
        Test.assertEqual(width, rect.width);
        Test.assertEqual(height, rect.height);
        Test.assertEqual(radius, rect.radius);
        Test.assertEqual(color, rect.color);
    }

    function aodAt(hour as Number, minute as Number) as AodFrame {
        return FaceModel.computeAod(new Snapshot(hour, minute), config());
    }

    function aodOnDate(weekdayName as String?, weekdayNumber as Number, day as Number,
            month as Number) as AodFrame {
        return FaceModel.computeAod(snapshotOnDate(weekdayName, weekdayNumber, day, month), config());
    }

    // The AOD burn-in offset [x, y] for each minute of the hour, 0-59.
    function aodOffsets() as Array<Array<Number> > {
        var offsets = new Array<Array<Number> >[60];
        for (var m = 0; m < 60; m++) {
            var aod = aodAt(10, m);
            offsets[m] = [aod.offsetX, aod.offsetY] as Array<Number>;
        }
        return offsets;
    }

    function absOf(value as Number) as Number {
        return value < 0 ? -value : value;
    }

    // Consecutive offsets move by at least 3 px in x and in y.
    function assertMovesAtLeast3PxOnBothAxes(a as Array<Number>, b as Array<Number>) as Void {
        Test.assert(absOf(a[0] - b[0]) >= 3);
        Test.assert(absOf(a[1] - b[1]) >= 3);
    }

    (:test)
    function timeJustAfterMidnightHasLeadingZeros(logger as Test.Logger) as Boolean {
        Test.assertEqual("00:05", frameAt(0, 5).time);
        return true;
    }

    (:test)
    function singleDigitHourGetsLeadingZero(logger as Test.Logger) as Boolean {
        Test.assertEqual("09:00", frameAt(9, 0).time);
        return true;
    }

    (:test)
    function lastMinuteOfDayStaysTwentyFourHour(logger as Test.Logger) as Boolean {
        Test.assertEqual("23:59", frameAt(23, 59).time);
        return true;
    }

    (:test)
    function timeWidthIsTheSameWhateverTheDigits(logger as Test.Logger) as Boolean {
        var width = frameAt(0, 0).timeWidth;
        Test.assert(width > 0);
        Test.assertEqual(width, frameAt(11, 11).timeWidth);
        Test.assertEqual(width, frameAt(8, 42).timeWidth);
        return true;
    }

    (:test)
    function mintTimeBandIsAccentWithBlackDigits(logger as Test.Logger) as Boolean {
        var frame = frameAt(8, 42);
        Test.assertEqual(0x8EE3B8, mintLayer().timeBand.color);
        Test.assertEqual(0x000000, frame.timeColor);
        return true;
    }

    (:test)
    function mintBackgroundDiscIsTintedInBlackWells(logger as Test.Logger) as Boolean {
        var layer = mintLayer();
        Test.assertEqual(0x22362C, layer.backgroundColor);
        Test.assertEqual(0x000000, layer.timeBandWell.color);
        for (var i = 0; i < layer.fieldWells.size(); i++) {
            Test.assertEqual(0x000000, layer.fieldWells[i].color);
        }
        return true;
    }

    // The mint theme's background and well rim (Q39, Q42: accent x 0.24 and
    // x 0.48, the design's values) and the ordinary unlit tick color.
    (:test)
    function mintThemeHasTheRefreshedBackgroundColors(logger as Test.Logger) as Boolean {
        var theme = Themes.mint();
        Test.assertEqual(0x22362C, theme.background);
        Test.assertEqual(0x343B37, theme.tickUnlit);
        Test.assertEqual(0x446D58, theme.wellRim);
        return true;
    }

    // Every well has a rim at its center, 2 px wider than the well.
    (:test)
    function everyFieldWellHasARim2PxWider(logger as Test.Logger) as Boolean {
        var layer = mintLayer();
        var wells = layer.fieldWells;
        Test.assertEqual(wells.size(), layer.fieldRims.size());
        for (var i = 0; i < wells.size(); i++) {
            var rim = circleAt(layer.fieldRims, wells[i].x, wells[i].y);
            Test.assertEqual(wells[i].radius + 2, rim.radius);
        }
        return true;
    }

    // Inset by a positive amount: every side moves in, the radius with it.
    (:test)
    function insetMovesEverySideIn(logger as Test.Logger) as Boolean {
        var rect = new RoundedRect(10, 20, 100, 40, 20, 0x111111);
        assertRoundedRect(FaceModel.inset(rect, 3, 0x222222), 13, 23, 94, 34, 17, 0x222222);
        // The original is left as it was.
        assertRoundedRect(rect, 10, 20, 100, 40, 20, 0x111111);
        return true;
    }

    // Inset by a negative amount: every side moves out, the radius with it.
    (:test)
    function negativeInsetMovesEverySideOut(logger as Test.Logger) as Boolean {
        var rect = new RoundedRect(10, 20, 100, 40, 20, 0x111111);
        assertRoundedRect(FaceModel.inset(rect, -2, 0x333333), 8, 18, 104, 44, 22, 0x333333);
        return true;
    }

    // Battery segment i spans design -34 + 7i to -29 + 7i (arc contract):
    // ciq = 90 - design, drawn clockwise from start to end.
    (:test)
    function unlitBatterySegmentsSitAtTheConvertedDesignAngles(logger as Test.Logger) as Boolean {
        var segments = mintLayer().batteryTrack;
        Test.assertEqual(10, segments.size());
        Test.assertEqual(124, segments[0].start);
        Test.assertEqual(119, segments[0].end);
        Test.assertEqual(61, segments[9].start);
        Test.assertEqual(56, segments[9].end);
        return true;
    }

    (:test)
    function batteryLightsOneSegmentPerTenPercentRoundedUp(logger as Test.Logger) as Boolean {
        Test.assertEqual(0, litAt(0));
        Test.assertEqual(1, litAt(1));
        Test.assertEqual(1, litAt(10));
        Test.assertEqual(2, litAt(11));
        Test.assertEqual(2, litAt(20));
        Test.assertEqual(3, litAt(21));
        Test.assertEqual(8, litAt(78));
        Test.assertEqual(10, litAt(100));
        return true;
    }

    (:test)
    function missingBatteryLightsNoSegment(logger as Test.Logger) as Boolean {
        Test.assertEqual(0, litAt(null));
        return true;
    }

    (:test)
    function batteryAbove20IsAccent(logger as Test.Logger) as Boolean {
        Test.assertEqual(0x8EE3B8, litColorAt(21));
        Test.assertEqual(0x8EE3B8, litColorAt(78));
        Test.assertEqual(0x8EE3B8, litColorAt(100));
        return true;
    }

    (:test)
    function battery11To20IsOrange(logger as Test.Logger) as Boolean {
        Test.assertEqual(0xFF8A3D, litColorAt(20));
        Test.assertEqual(0xFF8A3D, litColorAt(11));
        return true;
    }

    (:test)
    function battery10OrLessIsRed(logger as Test.Logger) as Boolean {
        Test.assertEqual(0xFF4D4D, litColorAt(10));
        Test.assertEqual(0xFF4D4D, litColorAt(1));
        return true;
    }

    (:test)
    function litSegmentsLieOnTheUnlitOnes(logger as Test.Logger) as Boolean {
        var lit = frameWithBattery(100).batteryLit;
        Test.assertEqual(124, lit[0].start);
        Test.assertEqual(119, lit[0].end);
        Test.assertEqual(61, lit[9].start);
        Test.assertEqual(56, lit[9].end);
        return true;
    }

    (:test)
    function englishWeekdayIsUpperCasedBeforeTheDate(logger as Test.Logger) as Boolean {
        Test.assertEqual("THU 12/11", dateOf("Thu", 5, 12, 11));
        return true;
    }

    // The FR265's real Vietnamese Thursday: "Th", U+1EE9, " 5".
    (:test)
    function vietnamesePrecomposedWeekdayFoldsToBaseLetters(logger as Test.Logger) as Boolean {
        Test.assertEqual("T5 12/11",
            dateOf(fromCodePoints([0x54, 0x68, 0x1EE9, 0x20, 0x35]), 5, 12, 11));
        return true;
    }

    // The English fallback uses the same dd/mm date.
    (:test)
    function missingWeekdayNameFallsBackToEnglish(logger as Test.Logger) as Boolean {
        Test.assertEqual("THU 12/11", dateOf(null, 5, 12, 11));
        Test.assertEqual("SUN 01/01", dateOf(null, 1, 1, 1));
        Test.assertEqual("SAT 31/12", dateOf(null, 7, 31, 12));
        return true;
    }

    (:test)
    function emptyWeekdayNameFallsBackToEnglish(logger as Test.Logger) as Boolean {
        Test.assertEqual("MON 03/11", dateOf("", 2, 3, 11));
        return true;
    }

    // Russian Thursday "Чт": the date font has no Cyrillic glyphs.
    (:test)
    function cyrillicWeekdayFallsBackToEnglish(logger as Test.Logger) as Boolean {
        Test.assertEqual("THU 12/11", dateOf(fromCodePoints([0x0427, 0x0442]), 5, 12, 11));
        return true;
    }

    // Latin letters next to a character the font lacks still fall back.
    (:test)
    function weekdayWithAnUnknownCharacterFallsBackToEnglish(logger as Test.Logger) as Boolean {
        Test.assertEqual("WED 04/11", dateOf("Mer.", 4, 4, 11));
        return true;
    }

    // "Thứ 5" decomposed: "Thu", combining horn U+031B, combining acute U+0301.
    (:test)
    function vietnameseCombiningMarksAreDropped(logger as Test.Logger) as Boolean {
        var name = fromCodePoints([0x54, 0x68, 0x75, 0x031B, 0x0301, 0x20, 0x35]);
        Test.assertEqual("T5 12/11", dateOf(name, 5, 12, 11));
        // A mark from the supplement block (U+1DC4, macron-acute) on "a".
        Test.assertEqual("SA 01/11", dateOf(fromCodePoints([0x53, 0x61, 0x1DC4]), 7, 1, 11));
        return true;
    }

    // Spanish "mié" (U+00E9), Czech "Čt" (U+010C), Romanian "Sâm" (U+00E2)
    // and a plain horned "ư" (U+01B0).
    (:test)
    function accentedLatinFoldsToBaseLetters(logger as Test.Logger) as Boolean {
        Test.assertEqual("MIE 04/11", dateOf(fromCodePoints([0x6D, 0x69, 0x00E9]), 4, 4, 11));
        Test.assertEqual("CT 12/11", dateOf(fromCodePoints([0x010C, 0x74]), 5, 12, 11));
        Test.assertEqual("SAM 14/11", dateOf(fromCodePoints([0x53, 0x00E2, 0x6D]), 7, 14, 11));
        Test.assertEqual("TU 01/11", dateOf(fromCodePoints([0x54, 0x01B0]), 4, 1, 11));
        return true;
    }

    // Q38: the date is always dd/mm, two digits each, whatever the watch's
    // date format and language: a single-digit day or month gets a leading
    // zero ("Thứ 2" on 2 Nov and on 5 Jan).
    (:test)
    function dayAndMonthAlwaysHaveTwoDigits(logger as Test.Logger) as Boolean {
        var thu2 = fromCodePoints([0x54, 0x68, 0x1EE9, 0x20, 0x32]);
        Test.assertEqual("T2 02/11", dateOf(thu2, 2, 2, 11));
        Test.assertEqual("T2 05/01", dateOf(thu2, 2, 5, 1));
        Test.assertEqual("FRI 05/06", dateOf("Fri", 6, 5, 6));
        return true;
    }

    // December is month 12, not 0 or 00.
    (:test)
    function decemberIsMonth12(logger as Test.Logger) as Boolean {
        Test.assertEqual("THU 24/12", dateOf("Thu", 5, 24, 12));
        return true;
    }

    // Stories 35, 36: the date is two runs, the weekday in the accent and
    // the day/month in the text color.
    (:test)
    function mintWeekdayIsAccentAndDayMonthIsWhite(logger as Test.Logger) as Boolean {
        var frame = frameOnDate("Thu", 5, 12, 11);
        Test.assertEqual("THU", frame.weekday);
        Test.assertEqual(0x8EE3B8, frame.weekdayColor);
        Test.assertEqual("12/11", frame.dayMonth);
        Test.assertEqual(0xFFFFFF, frame.dayMonthColor);
        return true;
    }

    // Q33: the English fallback is the accent run too, placed the same way.
    (:test)
    function englishFallbackIsTheAccentRun(logger as Test.Logger) as Boolean {
        var frame = frameOnDate("Wednesday Wednesday", 4, 28, 11);
        Test.assertEqual("WED 28/11", frame.date);
        Test.assertEqual("WED", frame.weekday);
        Test.assertEqual("28/11", frame.dayMonth);
        Test.assertEqual(frame.dateX + frame.dateWidth,
            frame.dayMonthX + FaceModel.dateTextWidth(frame.dayMonth));
        return true;
    }

    // Q33: a pill wider than its maximum (272 px, the design's
    // Math.min(272, ...), narrower than the 288 px band) falls back to
    // English.
    (:test)
    function nameTooWideForTheMaximumPillFallsBackToEnglish(logger as Test.Logger) as Boolean {
        var frame = frameOnDate("Wednesday Wednesday", 4, 28, 11);
        Test.assertEqual("WED 28/11", frame.date);
        Test.assertEqual(frameOnDate("Wed", 4, 28, 11).datePill.width, frame.datePill.width);
        return true;
    }

    // Q21: "Thứ 2" ... "Thứ 7" are shown as T2 ... T7.
    (:test)
    function vietnameseWeekdaysUseTheShortForm(logger as Test.Logger) as Boolean {
        Test.assertEqual("T2 09/11",
            dateOf(fromCodePoints([0x54, 0x68, 0x1EE9, 0x20, 0x32]), 2, 9, 11));
        Test.assertEqual("T7 14/11",
            dateOf(fromCodePoints([0x54, 0x68, 0x1EE9, 0x20, 0x37]), 7, 14, 11));
        return true;
    }

    // Q21: Sunday "Chủ nhật" (U+1EE7, U+1EAD) is shown as CN.
    (:test)
    function vietnameseSundayIsCN(logger as Test.Logger) as Boolean {
        var name = fromCodePoints([0x43, 0x68, 0x1EE7, 0x20, 0x6E, 0x68, 0x1EAD, 0x74]);
        Test.assertEqual("CN 15/11", dateOf(name, 1, 15, 11));
        Test.assertEqual("CN 01/01", dateOf(name, 1, 1, 1));
        Test.assertEqual("CN 15/11", dateOf("CN", 1, 15, 11));
        return true;
    }

    // Only "THU" + one digit 2-7 is shortened.
    (:test)
    function otherNamesAreNotShortened(logger as Test.Logger) as Boolean {
        Test.assertEqual("THU 8 03/11", dateOf("Thu 8", 5, 3, 11));
        Test.assertEqual("THU 12/11", dateOf("Thu", 5, 12, 11));
        return true;
    }

    (:test)
    function goalIsReachedAtExactlyTheGoal(logger as Test.Logger) as Boolean {
        Test.assert(!frameWithSteps(3109, 3110).bottomGoalReached);
        Test.assert(frameWithSteps(3110, 3110).bottomGoalReached);
        Test.assert(frameWithSteps(3512, 3110).bottomGoalReached);
        return true;
    }

    // Story 29, Q26: steps >= 0 holds for goal 0, but there is no goal to reach.
    (:test)
    function goalZeroIsNeverReached(logger as Test.Logger) as Boolean {
        Test.assert(!frameWithSteps(1147, 0).bottomGoalReached);
        return true;
    }

    (:test)
    function missingStepsNeverReachTheGoal(logger as Test.Logger) as Boolean {
        Test.assert(!frameWithSteps(null, 3110).bottomGoalReached);
        Test.assert(!frameWithSteps(1147, null).bottomGoalReached);
        return true;
    }

    // A negative count is not a real reading, so it counts as missing.
    (:test)
    function negativeStepsCountAsMissing(logger as Test.Logger) as Boolean {
        var frame = frameWithSteps(-1, 3110);
        Test.assertEqual(0, frame.bezelLit.size());
        Test.assert(frame.bezelLead == null);
        Test.assert(!frame.bottomGoalReached);
        return true;
    }

    // Story 10: the Body Battery gauge fills clockwise from 12 o'clock; 100
    // is a full circle (start == end) on its field's ring.
    (:test)
    function bodyBattery100IsAFullCircle(logger as Test.Logger) as Boolean {
        var gauge = gaugeOf(bodyBatteryAt(100));
        var geometry = geometryOf(METRIC_BODY_BATTERY);
        Test.assertEqual(360, gauge.sweep);
        Test.assertEqual(90, gauge.start);
        Test.assertEqual(90, gauge.end);
        Test.assertEqual(geometry.x, gauge.x);
        Test.assertEqual(geometry.y, gauge.y);
        Test.assertEqual(geometry.ringRadius, gauge.radius);
        Test.assertEqual(geometry.ringPen, gauge.pen);
        return true;
    }

    // Design frame 1: 56 sweeps 201 deg (56 x 360 / 100, rounded down), so
    // from ciq 90 clockwise to ciq 249, in the accent.
    (:test)
    function bodyBattery56SweepsFrom12OClock(logger as Test.Logger) as Boolean {
        var gauge = gaugeOf(bodyBatteryAt(56));
        Test.assertEqual(201, gauge.sweep);
        Test.assertEqual(90, gauge.start);
        Test.assertEqual(249, gauge.end);
        Test.assertEqual(0x8EE3B8, gauge.color);
        return true;
    }

    (:test)
    function bodyBattery0DrawsNoArc(logger as Test.Logger) as Boolean {
        Test.assertEqual(0, bodyBatteryAt(0).arcs.size());
        return true;
    }

    // A full ring (100) has no caps, and no arc means no caps (0, missing).
    (:test)
    function fullOrEmptyGaugeHasNoCaps(logger as Test.Logger) as Boolean {
        var full = bodyBatteryAt(100);
        Test.assertEqual(360, gaugeOf(full).sweep);
        Test.assertEqual(0, full.caps.size());
        Test.assertEqual(0, bodyBatteryAt(0).caps.size());
        Test.assertEqual(0, bodyBatteryAt(null).caps.size());
        Test.assertEqual(0, stressAt(null).caps.size());
        return true;
    }

    // Story 30: no dot at 0 or when the value is missing, and none on a
    // gauge of another metric (stress).
    (:test)
    function noDotAt0OrMissingOrOnOtherMetrics(logger as Test.Logger) as Boolean {
        Test.assert(bodyBatteryAt(0).dot == null);
        Test.assert(bodyBatteryAt(null).dot == null);
        Test.assert(stressAt(27).dot == null);
        Test.assert(heartRateAt(140).dot == null);
        return true;
    }

    // Story 9: the value as a white number.
    (:test)
    function bodyBatteryIsAWhiteNumber(logger as Test.Logger) as Boolean {
        var field = bodyBatteryAt(56);
        Test.assertEqual("56", field.number);
        Test.assertEqual(0xFFFFFF, field.numberColor);
        return true;
    }

    // Story 13, Q26: missing Body Battery is "--" in gray, track only.
    (:test)
    function missingBodyBatteryIsGrayDashesWithNoArc(logger as Test.Logger) as Boolean {
        var field = bodyBatteryAt(null);
        Test.assertEqual("--", field.number);
        Test.assertEqual(0x8C8C8C, field.numberColor);
        Test.assertEqual(0, field.arcs.size());
        return true;
    }

    // Story 11: 25 and up is no warning: accent gauge, white number.
    (:test)
    function bodyBattery25IsNoWarning(logger as Test.Logger) as Boolean {
        var field = bodyBatteryAt(25);
        Test.assertEqual(0x8EE3B8, gaugeOf(field).color);
        Test.assertEqual(0xFFFFFF, field.numberColor);
        return true;
    }

    // Story 11: 15-24 turns the gauge and number orange.
    (:test)
    function bodyBattery15To24IsOrange(logger as Test.Logger) as Boolean {
        var values = [15, 24] as Array<Number>;
        for (var i = 0; i < values.size(); i++) {
            var field = bodyBatteryAt(values[i]);
            Test.assertEqual(0xFF8A3D, gaugeOf(field).color);
            Test.assertEqual(0xFF8A3D, field.numberColor);
        }
        return true;
    }

    // Story 11: below 15 turns the gauge and number red.
    (:test)
    function bodyBatteryBelow15IsRed(logger as Test.Logger) as Boolean {
        var field = bodyBatteryAt(14);
        Test.assertEqual(0xFF4D4D, gaugeOf(field).color);
        Test.assertEqual(0xFF4D4D, field.numberColor);
        Test.assertEqual(0xFF4D4D, bodyBatteryAt(0).numberColor);
        return true;
    }

    // Story 12: the bolt (U+E000 in the icon font) at its field's icon slot,
    // gray without a warning, including when the value is missing.
    (:test)
    function bodyBatteryIconIsAGrayBoltWithoutWarning(logger as Test.Logger) as Boolean {
        var geometry = geometryOf(METRIC_BODY_BATTERY);
        var values = [56, 25, null] as Array<Number?>;
        for (var i = 0; i < values.size(); i++) {
            var field = bodyBatteryAt(values[i]);
            Test.assertEqual((0xE000).toChar().toString(), field.icon);
            Test.assertEqual(geometry.iconX, field.iconX);
            Test.assertEqual(geometry.iconY, field.iconY);
            Test.assertEqual(0x8C8C8C, field.iconColor);
        }
        return true;
    }

    // Story 11: in warning the icon takes the warning color too.
    (:test)
    function bodyBatteryIconTakesTheWarningColor(logger as Test.Logger) as Boolean {
        Test.assertEqual(0xFF8A3D, bodyBatteryAt(24).iconColor);
        Test.assertEqual(0xFF8A3D, bodyBatteryAt(15).iconColor);
        Test.assertEqual(0xFF4D4D, bodyBatteryAt(14).iconColor);
        return true;
    }

    // A gauge metric's track is a full circle in the gauge-track color,
    // exactly under its gauge (same center, radius and pen): Body Battery and
    // stress.
    (:test)
    function gaugeTrackIsAFullCircleUnderTheGauge(logger as Test.Logger) as Boolean {
        var metrics = [METRIC_BODY_BATTERY, METRIC_STRESS] as Array<Metric>;
        for (var i = 0; i < metrics.size(); i++) {
            var geometry = geometryOf(metrics[i]);
            var track = trackAt(geometry.x, geometry.y);
            var gauge = gaugeOf(shownWith(metrics[i], 100));
            Test.assertEqual(360, track.sweep);
            Test.assertEqual(0x2E3330, track.color);
            Test.assertEqual(gauge.x, track.x);
            Test.assertEqual(gauge.y, track.y);
            Test.assertEqual(gauge.radius, track.radius);
            Test.assertEqual(gauge.pen, track.pen);
        }
        return true;
    }

    // Story 14, design frame 1: stress 27 sweeps 97 deg (27 x 360 / 100,
    // rounded down) from 12 o'clock on its field's ring, in the accent.
    (:test)
    function stress27SweepsFrom12OClock(logger as Test.Logger) as Boolean {
        var gauge = gaugeOf(stressAt(27));
        var geometry = geometryOf(METRIC_STRESS);
        Test.assertEqual(97, gauge.sweep);
        Test.assertEqual(90, gauge.start);
        Test.assertEqual(353, gauge.end);
        Test.assertEqual(geometry.x, gauge.x);
        Test.assertEqual(geometry.y, gauge.y);
        Test.assertEqual(geometry.ringRadius, gauge.radius);
        Test.assertEqual(geometry.ringPen, gauge.pen);
        Test.assertEqual(0x8EE3B8, gauge.color);
        return true;
    }

    // Story 15: up to 50 is no warning: accent gauge, white number, gray icon.
    (:test)
    function stress50IsNoWarning(logger as Test.Logger) as Boolean {
        var field = stressAt(50);
        Test.assertEqual(0x8EE3B8, gaugeOf(field).color);
        Test.assertEqual(0xFFFFFF, field.numberColor);
        Test.assertEqual(0x8C8C8C, field.iconColor);
        return true;
    }

    // Story 15: 51-75 turns the gauge, icon and number orange.
    (:test)
    function stress51To75IsOrange(logger as Test.Logger) as Boolean {
        var values = [51, 75] as Array<Number>;
        for (var i = 0; i < values.size(); i++) {
            var field = stressAt(values[i]);
            Test.assertEqual(0xFF8A3D, gaugeOf(field).color);
            Test.assertEqual(0xFF8A3D, field.numberColor);
            Test.assertEqual(0xFF8A3D, field.iconColor);
        }
        return true;
    }

    // Story 15: above 75 turns the gauge, icon and number red.
    (:test)
    function stressAbove75IsRed(logger as Test.Logger) as Boolean {
        var field = stressAt(76);
        Test.assertEqual(0xFF4D4D, gaugeOf(field).color);
        Test.assertEqual(0xFF4D4D, field.numberColor);
        Test.assertEqual(0xFF4D4D, field.iconColor);
        return true;
    }

    // The stress wave (U+E001 in the icon font) at its field's icon slot.
    (:test)
    function stressIconIsTheWaveAboveTheNumber(logger as Test.Logger) as Boolean {
        var field = stressAt(27);
        var geometry = geometryOf(METRIC_STRESS);
        Test.assertEqual((0xE001).toChar().toString(), field.icon);
        Test.assertEqual(geometry.iconX, field.iconX);
        Test.assertEqual(geometry.iconY, field.iconY);
        return true;
    }

    // Story 16, design frame 11: missing stress is "--" in gray with the
    // gauge off and a gray icon.
    (:test)
    function missingStressIsGrayDashesWithNoArc(logger as Test.Logger) as Boolean {
        var field = stressAt(null);
        Test.assertEqual("--", field.number);
        Test.assertEqual(0x8C8C8C, field.numberColor);
        Test.assertEqual(0x8C8C8C, field.iconColor);
        Test.assertEqual(0, field.arcs.size());
        return true;
    }

    // Story 17: in the left field, up to 3 characters use 26 px ("--"
    // included), whatever metric it shows.
    (:test)
    function leftNumberUpTo3CharactersIs26(logger as Test.Logger) as Boolean {
        Test.assertEqual(FONT_NUMBER_MEDIUM, positionWith(FIELD_LEFT, 7).numberFont);
        Test.assertEqual(FONT_NUMBER_MEDIUM, positionWith(FIELD_LEFT, 100).numberFont);
        Test.assertEqual(FONT_NUMBER_MEDIUM, positionWith(FIELD_LEFT, null).numberFont);
        return true;
    }

    // Story 17: 4 characters use 22 px. The size rule belongs to the field,
    // for the metrics it may show later (Q15).
    (:test)
    function leftNumberOf4CharactersIs22(logger as Test.Logger) as Boolean {
        Test.assertEqual(FONT_NUMBER_SMALL, positionWith(FIELD_LEFT, 1000).numberFont);
        return true;
    }

    // Story 17: 5 characters or more use 18 px.
    (:test)
    function leftNumberOf5CharactersIs18(logger as Test.Logger) as Boolean {
        Test.assertEqual(FONT_NUMBER_XSMALL, positionWith(FIELD_LEFT, 10000).numberFont);
        Test.assertEqual(FONT_NUMBER_XSMALL, positionWith(FIELD_LEFT, 100000).numberFont);
        return true;
    }

    // Story 18: zone 1 lights segment 0, which spans design 9 to 63 deg
    // (ciq 81 clockwise to 27) on its field's ring: 9 deg gaps on each side.
    (:test)
    function zone1LightsSegment0FromDesign9To63(logger as Test.Logger) as Boolean {
        var field = heartRateAt(100);
        var geometry = geometryOf(METRIC_HEART_RATE);
        Test.assertEqual(1, field.arcs.size());
        var segment = field.arcs[0];
        Test.assertEqual(81, segment.start);
        Test.assertEqual(27, segment.end);
        Test.assertEqual(54, segment.sweep);
        Test.assertEqual(geometry.x, segment.x);
        Test.assertEqual(geometry.y, segment.y);
        Test.assertEqual(geometry.ringRadius, segment.radius);
        Test.assertEqual(geometry.ringPen, segment.pen);
        return true;
    }

    // Story 18: below zone 1's lower bound (96) nothing is lit.
    (:test)
    function heartRateBelowZone1LightsNoSegment(logger as Test.Logger) as Boolean {
        Test.assertEqual(0, litZonesAt(95));
        return true;
    }

    // A heart rate exactly on a lower bound counts as that zone: 134 is
    // zone 3's lower bound, so three segments light.
    (:test)
    function heartRateOnALowerBoundCountsAsThatZone(logger as Test.Logger) as Boolean {
        Test.assertEqual(3, litZonesAt(134));
        Test.assertEqual(2, litZonesAt(133));
        return true;
    }

    // From zone 5's lower bound up (and above max HR) all five light.
    (:test)
    function heartRateAboveZone5LightsAllFiveSegments(logger as Test.Logger) as Boolean {
        Test.assertEqual(5, litZonesAt(173));
        Test.assertEqual(5, litZonesAt(200));
        return true;
    }

    // Segment 4 (zone 5) spans design 297 to 351 deg: ciq 153 clockwise to 99.
    (:test)
    function zone5SegmentSpansDesign297To351(logger as Test.Logger) as Boolean {
        var segment = heartRateAt(200).arcs[4];
        Test.assertEqual(153, segment.start);
        Test.assertEqual(99, segment.end);
        return true;
    }

    // Each lit segment takes its own zone's color, in Garmin's order (Q37):
    // zone 1 gray, 2 blue, 3 green, 4 orange, 5 red.
    (:test)
    function eachLitSegmentTakesItsZoneColor(logger as Test.Logger) as Boolean {
        var segments = heartRateAt(200).arcs;
        var expected = [0xB4B4B4, 0x4DA6FF, 0x4CD964, 0xFF8A3D, 0xFF4D4D] as Array<Number>;
        for (var i = 0; i < expected.size(); i++) {
            Test.assertEqual(expected[i], segments[i].color);
        }
        // Zone 3 lights zones 1-3 in their own colors, not the current zone's.
        Test.assertEqual(0xB4B4B4, heartRateAt(142).arcs[0].color);
        return true;
    }

    // Story 20: without zones nothing is lit, but the number still shows.
    (:test)
    function missingZonesLightNothingButShowTheNumber(logger as Test.Logger) as Boolean {
        var field = heartRateWithZones(120, null);
        Test.assertEqual(0, field.arcs.size());
        Test.assertEqual("120", field.number);
        Test.assertEqual(0xFFFFFF, field.numberColor);
        Test.assertEqual(0, heartRateWithZones(120, [96, 115] as Array<Number>).arcs.size());
        return true;
    }

    // Story 19, design frame 11: missing heart rate is "--" in gray with
    // every segment off.
    (:test)
    function missingHeartRateIsGrayDashesWithNoSegment(logger as Test.Logger) as Boolean {
        var field = heartRateAt(null);
        Test.assertEqual("--", field.number);
        Test.assertEqual(0x8C8C8C, field.numberColor);
        Test.assertEqual(0, field.arcs.size());
        return true;
    }

    // The filled heart (U+E002 in the icon font) at its field's icon slot,
    // always gray.
    (:test)
    function heartRateIconIsAGrayHeart(logger as Test.Logger) as Boolean {
        var geometry = geometryOf(METRIC_HEART_RATE);
        var values = [62, 200, null] as Array<Number?>;
        for (var i = 0; i < values.size(); i++) {
            var field = heartRateAt(values[i]);
            Test.assertEqual((0xE002).toChar().toString(), field.icon);
            Test.assertEqual(geometry.iconX, field.iconX);
            Test.assertEqual(geometry.iconY, field.iconY);
            Test.assertEqual(0x8C8C8C, field.iconColor);
        }
        return true;
    }

    // Story 21: heart rate has no warning color: the number stays white and
    // the icon gray whether low or high (zones 4 and 5 are zone colors).
    (:test)
    function heartRateHasNoWarningColor(logger as Test.Logger) as Boolean {
        var values = [30, 142, 200] as Array<Number>;
        for (var i = 0; i < values.size(); i++) {
            var field = heartRateAt(values[i]);
            Test.assertEqual(0xFFFFFF, field.numberColor);
            Test.assertEqual(0x8C8C8C, field.iconColor);
        }
        return true;
    }

    // Heart rate's track is the five unlit segments in the gauge-track
    // color, not a full circle, on its field's ring: segment 0 spans ciq 81
    // to 27 like the lit one.
    (:test)
    function heartRateTrackIsFiveUnlitSegments(logger as Test.Logger) as Boolean {
        var geometry = geometryOf(METRIC_HEART_RATE);
        var segments = tracksAt(geometry.x, geometry.y);
        Test.assertEqual(5, segments.size());
        for (var i = 0; i < segments.size(); i++) {
            Test.assertEqual(54, segments[i].sweep);
            Test.assertEqual(geometry.ringRadius, segments[i].radius);
            Test.assertEqual(geometry.ringPen, segments[i].pen);
            Test.assertEqual(0x2E3330, segments[i].color);
        }
        Test.assertEqual(81, segments[0].start);
        Test.assertEqual(27, segments[0].end);
        return true;
    }

    // Story 26: reached is the accent pill with a black foot and number.
    (:test)
    function goalReachedIsAnAccentPillWithBlackText(logger as Test.Logger) as Boolean {
        var field = bottomAt(3512, 3110);
        Test.assertEqual(0x8EE3B8, field.pill.color);
        Test.assertEqual(0x000000, field.iconColor);
        Test.assertEqual(0x000000, field.numberColor);
        return true;
    }

    // Not reached: a black pill, a white number, a gray goal and foot.
    (:test)
    function notReachedIsABlackPillWithWhiteStepsAndGrayGoal(logger as Test.Logger) as Boolean {
        var field = bottomAt(1147, 3110);
        Test.assertEqual(0x000000, field.pill.color);
        Test.assertEqual(0xFFFFFF, field.numberColor);
        Test.assertEqual(0x8C8C8C, field.goalColor);
        Test.assertEqual(0x8C8C8C, field.iconColor);
        return true;
    }

    // A negative step count is no reading: "--" like a missing one.
    (:test)
    function negativeStepsShowGrayDashes(logger as Test.Logger) as Boolean {
        var field = bottomAt(-5, 3110);
        Test.assertEqual("--", field.number);
        Test.assertEqual(0x8C8C8C, field.numberColor);
        return true;
    }

    // Story 22: a dot every three digits, with the groups zero-padded.
    (:test)
    function stepsUseADotThousandsSeparator(logger as Test.Logger) as Boolean {
        Test.assertEqual("0", bottomAt(0, null).number);
        Test.assertEqual("999", bottomAt(999, null).number);
        Test.assertEqual("1.000", bottomAt(1000, null).number);
        Test.assertEqual("1.050", bottomAt(1050, null).number);
        Test.assertEqual("1.000.000", bottomAt(1000000, null).number);
        return true;
    }

    // Q13: each accent channel x 0.75, rounded half up. Mint 8E E3 B8 gives
    // 142 x 0.75 = 106.5 -> 107 (6B), 227 x 0.75 = 170.25 -> 170 (AA),
    // 184 x 0.75 = 138 (8A).
    (:test)
    function aodColorIsMintDimmedTo75Percent(logger as Test.Logger) as Boolean {
        var aod = aodAt(8, 42);
        Test.assertEqual(0x6BAA8A, aod.timeColor);
        Test.assertEqual(0x6BAA8A, aod.dateColor);
        Test.assertEqual(0x6BAA8A, aod.datePill.color);
        return true;
    }

    // Story 39, Q28: every minute's offset is within +-4 px.
    (:test)
    function aodOffsetsStayWithin4Px(logger as Test.Logger) as Boolean {
        var offsets = aodOffsets();
        for (var m = 0; m < 60; m++) {
            Test.assert(absOf(offsets[m][0]) <= 4);
            Test.assert(absOf(offsets[m][1]) <= 4);
        }
        return true;
    }

    // A fixed cycle of N >= 4 distinct offsets, indexed by the minute modulo
    // N, with N dividing 60 so the hour wraps onto the cycle.
    (:test)
    function aodOffsetsFollowACycleOfAtLeast4DistinctOffsets(logger as Test.Logger) as Boolean {
        var offsets = aodOffsets();
        // The cycle length: the smallest shift that maps every minute's
        // offset onto the offset that many minutes later.
        var n = 1;
        while (n < 60) {
            var repeats = true;
            for (var m = 0; m < 60 && repeats; m++) {
                var other = offsets[(m + n) % 60];
                repeats = offsets[m][0] == other[0] && offsets[m][1] == other[1];
            }
            if (repeats) {
                break;
            }
            n++;
        }
        // n divides 60 by construction: a repeat across the wrap at 60
        // minutes. A cycle that does not divide 60 shows up as fewer than n
        // distinct offsets below.
        Test.assert(n >= 4);
        for (var i = 0; i < n; i++) {
            for (var j = i + 1; j < n; j++) {
                Test.assert(offsets[i][0] != offsets[j][0] || offsets[i][1] != offsets[j][1]);
            }
        }
        return true;
    }

    // Each minute moves the time and date by at least 3 px in x and in y,
    // including from minute 59 back to minute 0.
    (:test)
    function aodOffsetMovesAtLeast3PxEachMinute(logger as Test.Logger) as Boolean {
        var offsets = aodOffsets();
        for (var m = 0; m < 60; m++) {
            assertMovesAtLeast3PxOnBothAxes(offsets[m], offsets[(m + 1) % 60]);
        }
        return true;
    }

    // The wrap at the top of the hour, stated on its own.
    (:test)
    function aodOffsetMovesFromMinute59ToMinute0(logger as Test.Logger) as Boolean {
        var last = aodAt(10, 59);
        var first = aodAt(11, 0);
        assertMovesAtLeast3PxOnBothAxes([last.offsetX, last.offsetY] as Array<Number>,
            [first.offsetX, first.offsetY] as Array<Number>);
        return true;
    }

    // Any 3 consecutive offsets are pairwise distinct and not on one line,
    // so the shift never steps back and forth or along one diagonal. Checked
    // cyclically, including the triples 58-59-0 and 59-0-1.
    (:test)
    function threeConsecutiveAodOffsetsAreDistinctAndNotCollinear(logger as Test.Logger) as Boolean {
        var offsets = aodOffsets();
        for (var m = 0; m < 60; m++) {
            var a = offsets[m];
            var b = offsets[(m + 1) % 60];
            var c = offsets[(m + 2) % 60];
            Test.assert(a[0] != c[0] || a[1] != c[1]);
            Test.assert(a[0] != b[0] || a[1] != b[1]);
            var cross = (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0]);
            Test.assert(cross != 0);
        }
        return true;
    }

    // The AOD date follows the same folding, short forms and dd/mm date as
    // the normal date (Q21, Q38).
    (:test)
    function aodDateUsesTheVietnameseShortForm(logger as Test.Logger) as Boolean {
        var thu5 = fromCodePoints([0x54, 0x68, 0x1EE9, 0x20, 0x35] as Array<Number>);
        Test.assertEqual("T5 12/11", aodOnDate(thu5, 5, 12, 11).date);
        Test.assertEqual("CN 01/01", aodOnDate("CN", 1, 1, 1).date);
        return true;
    }

}
}

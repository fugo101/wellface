import Toybox.Lang;
import Toybox.Test;

(:test)
module RefreshPlanTest {
    (:test)
    function eachChangeInvalidatesItsOwnFrameParts(logger as Test.Logger) as Boolean {
        var config = FaceModel.resolve(FaceConfigs.defaultConfig());
        var goalParts = PART_LEFT_ARC | PART_RIGHT_ARC;
        var minuteData = goalParts | PART_POOL | PART_WATERLINE | PART_BB_READOUT
            | PART_STRESS | PART_BATTERY;
        Test.assertEqual(0, RefreshPlan.invalidated(0, config));
        Test.assertEqual(PART_SECONDS, RefreshPlan.invalidated(CHANGE_SECOND, config));
        Test.assertEqual(PART_HR, RefreshPlan.invalidated(CHANGE_PER_SECOND, config));
        Test.assertEqual(PART_TIME | PART_DATE | PART_AOD, RefreshPlan.invalidated(CHANGE_CLOCK, config));
        Test.assertEqual(minuteData | PART_LIT_TICKS, RefreshPlan.invalidated(CHANGE_MINUTE_DATA, config));
        Test.assertEqual(PART_SECONDS | PART_HR | PART_TIME | PART_DATE | PART_AOD
            | minuteData | PART_LIT_TICKS, RefreshPlan.invalidated(CHANGE_ALL, config));
        return true;
    }

    (:test)
    function drawTiersFollowTheMappedBubbleMetrics(logger as Test.Logger) as Boolean {
        var face = FaceConfigs.defaultConfig();
        assertDrawTiers(face, PART_HR, 20, 6);

        face.setMetric(FIELD_LEFT_BUBBLE, METRIC_STRESS);
        face.setMetric(FIELD_RIGHT_BUBBLE, METRIC_HEART_RATE);
        assertDrawTiers(face, PART_STRESS, 20, 6);

        face.setMetric(FIELD_LEFT_BUBBLE, METRIC_HEART_RATE);
        assertDrawTiers(face, PART_HR | PART_STRESS, 16, 11);
        return true;
    }

    (:wellface2)
    function assertDrawTiers(face as FaceConfig, secondBubbles as Number, minuteCalls as Number,
            secondCalls as Number) as Void {
        var config = FaceModel.resolve(face);
        var second = RefreshPlan.everySecondParts(config);
        var minute = RefreshPlan.everyMinuteParts(config);
        var minuteBase = PART_TIME | PART_DATE | PART_LEFT_ARC | PART_RIGHT_ARC
            | PART_POOL | PART_WATERLINE | PART_BB_READOUT | PART_BATTERY;
        var bubbles = PART_HR | PART_STRESS;
        Test.assertEqual(PART_SECONDS | secondBubbles, second);
        Test.assertEqual(minuteBase | (bubbles & ~secondBubbles), minute);
        Test.assertEqual(0, second & minute);
        Test.assertEqual(minuteBase | PART_SECONDS | bubbles, second | minute);
        Test.assertEqual(secondBubbles, RefreshPlan.invalidated(CHANGE_PER_SECOND, config));
        Test.assert(!RefreshPlan.minuteLayerChanged(CHANGE_PER_SECOND, config));
        Test.assert(RefreshPlan.minuteLayerChanged(CHANGE_MINUTE_DATA, config));

        // In an otherwise normal frame, critical stress uses four calls and
        // heart rate uses five. Swapping the two exposes a wrong tier split.
        var snapshot = CatalogSnapshots.normal();
        snapshot.stress = 76;
        var frame = FaceModel.compute(snapshot, config);
        Test.assertEqual(secondBubbles, frame.secondBubbleParts);
        var draws = FaceModel.drawBudget(frame);
        Test.assertEqual(48, draws.staticCalls);
        Test.assertEqual(minuteCalls, draws.minuteCalls);
        Test.assertEqual(secondCalls, draws.secondCalls);
    }

    (:test)
    function awakeReadsHeartRateEachSecondAndOtherDataEachMinute(logger as Test.Logger)
            as Boolean {
        var plan = FaceModel.readPlan(FaceModel.resolve(FaceConfigs.defaultConfig()), false);
        Test.assertEqual(1, plan.everySecond.size());
        Test.assertEqual(METRIC_HEART_RATE, plan.everySecond[0]);
        Test.assertEqual(4, plan.everyMinute.size());
        Test.assert(plan.everyMinute.indexOf(METRIC_STEPS) >= 0);
        Test.assert(plan.everyMinute.indexOf(METRIC_INTENSITY_MINUTES) >= 0);
        Test.assert(plan.everyMinute.indexOf(METRIC_STRESS) >= 0);
        Test.assert(plan.everyMinute.indexOf(METRIC_BODY_BATTERY) >= 0);
        Test.assert(plan.readBattery);
        Test.assert(plan.readZonesOnWake);
        return true;
    }

    (:test)
    function alwaysOnReadsNoSensorData(logger as Test.Logger) as Boolean {
        var plan = FaceModel.readPlan(FaceModel.resolve(FaceConfigs.defaultConfig()), true);
        Test.assertEqual(0, plan.everySecond.size());
        Test.assertEqual(0, plan.everyMinute.size());
        Test.assert(!plan.readBattery);
        Test.assert(!plan.readZonesOnWake);
        return true;
    }

    (:test)
    function remappingReadsOnlyTheMetricsStillShownAndReadsEachOnce(logger as Test.Logger)
            as Boolean {
        var face = FaceConfigs.defaultConfig();
        face.setMetric(FIELD_LEFT_ARC, METRIC_INTENSITY_MINUTES);
        face.setMetric(FIELD_LEFT_BUBBLE, METRIC_STRESS);
        var plan = FaceModel.readPlan(FaceModel.resolve(face), false);
        Test.assertEqual(0, plan.everySecond.size());
        Test.assertEqual(3, plan.everyMinute.size());
        Test.assert(plan.everyMinute.indexOf(METRIC_INTENSITY_MINUTES) >= 0);
        Test.assert(plan.everyMinute.indexOf(METRIC_STRESS) >= 0);
        Test.assert(plan.everyMinute.indexOf(METRIC_BODY_BATTERY) >= 0);
        Test.assert(plan.readBattery);
        Test.assert(plan.readZonesOnWake);
        return true;
    }

    (:test)
    function heartRateChangeOnlyRefreshesTheBubblesShowingHeartRate(logger as Test.Logger) as Boolean {
        var face = FaceConfigs.defaultConfig();
        // Exercise both the design mapping and a swap of the two metrics.
        for (var swap = 0; swap < 2; swap++) {
            var config = FaceModel.resolve(face);
            var snapshot = CatalogSnapshots.normal();
            var frame = FaceModel.compute(snapshot, config);
            snapshot.hr = 160;
            var expected = FaceModel.compute(snapshot, config);
            // Leave simultaneous changes pending until their own update.
            snapshot.stress = 80;
            snapshot.battery = 4;
            snapshot.second = 30;
            frame = FaceModel.update(frame, snapshot, config, CHANGE_PER_SECOND);
            Test.assert(FrameEquality.framesEqual(expected, frame));
            face.setMetric(FIELD_LEFT_BUBBLE, METRIC_STRESS);
            face.setMetric(FIELD_RIGHT_BUBBLE, METRIC_HEART_RATE);
        }
        return true;
    }

    // A predecessor differs in every input named by the mask and agrees in the
    // other inputs. Nulls and present values exercise both kinds of transition.
    function previousSnapshot(next as Snapshot, changes as Number) as Snapshot {
        var clock = (changes & CHANGE_CLOCK) != 0;
        var minuteData = (changes & CHANGE_MINUTE_DATA) != 0;
        var heartRate = (changes & CHANGE_PER_SECOND) != 0;
        var previous = new Snapshot(clock ? (next.hour + 23) % 24 : next.hour,
            clock ? (next.minute + 59) % 60 : next.minute);
        previous.day = clock ? (next.day % 28) + 1 : next.day;
        previous.month = clock ? (next.month % 12) + 1 : next.month;
        previous.weekday = clock ? (next.weekday % 7) + 1 : next.weekday;
        previous.weekdayName = clock ? null : next.weekdayName;
        previous.second = next.second;
        if ((changes & CHANGE_SECOND) != 0) {
            previous.second = next.second == null ? 37 : null;
        }
        previous.battery = minuteData ? otherReading(next.battery, 8) : next.battery;
        previous.bb = minuteData ? otherReading(next.bb, 15) : next.bb;
        previous.stress = minuteData ? otherReading(next.stress, 80) : next.stress;
        previous.steps = minuteData ? otherReading(next.steps, 1500) : next.steps;
        previous.stepsGoal = minuteData ? otherReading(next.stepsGoal, 1000) : next.stepsGoal;
        previous.im = minuteData ? otherReading(next.im, 150) : next.im;
        previous.imGoal = minuteData ? otherReading(next.imGoal, 100) : next.imGoal;
        previous.hr = heartRate ? otherReading(next.hr, 150) : next.hr;
        previous.hrZones = next.hrZones;
        if (heartRate) {
            previous.hrZones = next.hrZones == null ? [60, 100, 120, 140, 160] as Array<Number>
                : null;
        }
        return previous;
    }

    function otherReading(value as Number?, present as Number) as Number? {
        return value == null ? present : null;
    }

    function assertUpdatesEqualCompute(snapshot as Snapshot) as Boolean {
        var config = FaceModel.resolve(FaceConfigs.defaultConfig());
        var expected = FaceModel.compute(snapshot, config);
        var expectedStatic = FrameEquality.staticSection(expected);
        var expectedAod = FaceModel.computeAod(snapshot, config);
        var awakeParts = RefreshPlan.invalidated(CHANGE_ALL, config) & ~PART_AOD;
        for (var changes = 1; changes <= CHANGE_ALL; changes++) {
            var before = previousSnapshot(snapshot, changes);
            var updated = FaceModel.update(FaceModel.compute(before, config), snapshot, config, changes);
            for (var part = 1; part <= awakeParts; part <<= 1) {
                if ((awakeParts & part) != 0) {
                    Test.assertMessage(FrameEquality.framePartEqual(part, expected, updated),
                        "change mask " + changes + ", frame part " + part);
                }
            }
            Test.assertMessage(FrameEquality.sectionsEqual(expectedStatic,
                FrameEquality.staticSection(updated)), "static layer, change mask " + changes);

            var aod = FaceModel.updateAod(FaceModel.computeAod(before, config), snapshot, config, changes);
            Test.assertMessage(FrameEquality.aodFramesEqual(expectedAod, aod), "AOD, change mask " + changes);
        }
        return true;
    }

    (:test)
    function update_normal(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.normal());
    }

    (:test)
    function update_normal_noseconds(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.normal_noseconds());
    }

    (:test)
    function update_warn_orange(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.warn_orange());
    }

    (:test)
    function update_warn_red(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.warn_red());
    }

    (:test)
    function update_bb_0(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.bb_0());
    }

    (:test)
    function update_bb_6(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.bb_6());
    }

    (:test)
    function update_bb_10(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.bb_10());
    }

    (:test)
    function update_bb_15(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.bb_15());
    }

    (:test)
    function update_bb_20(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.bb_20());
    }

    (:test)
    function update_bb_30(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.bb_30());
    }

    (:test)
    function update_bb_42(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.bb_42());
    }

    (:test)
    function update_bb_48(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.bb_48());
    }

    (:test)
    function update_bb_56(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.bb_56());
    }

    (:test)
    function update_bb_75(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.bb_75());
    }

    (:test)
    function update_bb_90(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.bb_90());
    }

    (:test)
    function update_bb_100(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.bb_100());
    }

    (:test)
    function update_stress_65(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.stress_65());
    }

    (:test)
    function update_stress_90(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.stress_90());
    }

    (:test)
    function update_missing(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.missing());
    }

    (:test)
    function update_goal_reached(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.goal_reached());
    }

    (:test)
    function update_widest(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.widest());
    }

    (:test)
    function update_aod(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.aod());
    }

    (:test)
    function update_aod_0808(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.aod_0808());
    }

    (:test)
    function update_bb_60(logger as Test.Logger) as Boolean {
        return assertUpdatesEqualCompute(CatalogSnapshots.bb_60());
    }
}

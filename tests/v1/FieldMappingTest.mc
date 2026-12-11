import Toybox.Lang;
import Toybox.Test;

module V1 {
// A metric moved to another valid field brings its whole look with it (track
// kind, lit arcs, zone colors, icon, number text, warning colors, long-press
// page), while the field keeps its own geometry (well, rim, ring radius and
// pen, icon slot, number slot, number size). Expected values are the mint
// theme's colors; the tests that pin the design's 416x416 coordinates are in
// tests-round-416x416/v1/FieldMappingPositionTest.mc.
(:test)
module FieldMappingTest {
    const GRAY = 0x8C8C8C;

    // A face config in the mint theme with these metrics, resolved.
    function configOf(left as Metric, center as Metric, right as Metric, bottom as Metric,
            bezelRing as Metric) as ResolvedFaceConfig {
        return FaceModel.resolve(new FaceConfig("mint", left, center, right, bottom, bezelRing));
    }

    // Sample zones: lower bounds of zones 1-5, then max.
    function zones() as Array<Number> {
        return [96, 115, 134, 154, 173, 192] as Array<Number>;
    }

    function snapshotWith(metric as Metric, value as Number?) as Snapshot {
        var s = new Snapshot(8, 42);
        s.heartRateZones = zones();
        s.setValue(metric, value);
        return s;
    }

    function frameWith(config as ResolvedFaceConfig, metric as Metric, value as Number?)
            as Frame {
        return FaceModel.compute(snapshotWith(metric, value), config);
    }

    // Story 35: a negative reading of any metric shows as missing in every
    // field kind it can go to: "--" in gray with no lit arc in each round
    // field, and no lit bezel tick, no lead tick, no goal reached and "--"
    // in the bottom field for a goal metric.
    (:test)
    function negativeReadingShowsAsMissingInEveryFieldKind(logger as Test.Logger) as Boolean {
        var round = [METRIC_STRESS, METRIC_BODY_BATTERY, METRIC_HEART_RATE] as Array<Metric>;
        for (var i = 0; i < round.size(); i++) {
            var m = round[i];
            var everywhere = configOf(m, m, m, METRIC_STEPS, METRIC_STEPS);
            var frame = frameWith(everywhere, m, -1);
            var fields = [frame.leftField, frame.centerField, frame.rightField]
                as Array<FieldFrame>;
            for (var f = 0; f < fields.size(); f++) {
                Test.assertEqual("--", fields[f].number);
                Test.assertEqual(GRAY, fields[f].numberColor);
                Test.assertEqual(GRAY, fields[f].iconColor);
                Test.assertEqual(0, fields[f].arcs.size());
            }
        }

        var s = new Snapshot(8, 42);
        s.setValue(METRIC_STEPS, -5);
        s.setGoal(METRIC_STEPS, 3110);
        var goalFrame = FaceModel.compute(s, FaceModel.resolve(FaceConfigs.defaultConfig()));
        Test.assertEqual("--", goalFrame.bottomField.number);
        Test.assertEqual(GRAY, goalFrame.bottomField.numberColor);
        Test.assertEqual("/ 3.110", goalFrame.bottomField.goal);
        Test.assertEqual(0, goalFrame.bezelLit.size());
        Test.assert(goalFrame.bezelLead == null);
        Test.assert(!goalFrame.bottomGoalReached);
        return true;
    }

    // A negative goal is no goal: no "/ goal", no progress.
    (:test)
    function negativeGoalShowsAsNoGoal(logger as Test.Logger) as Boolean {
        var s = new Snapshot(8, 42);
        s.setValue(METRIC_STEPS, 1147);
        s.setGoal(METRIC_STEPS, -3110);
        var frame = FaceModel.compute(s, FaceModel.resolve(FaceConfigs.defaultConfig()));
        Test.assertEqual("1.147", frame.bottomField.number);
        Test.assertEqual("", frame.bottomField.goal);
        Test.assertEqual(0, frame.bezelLit.size());
        Test.assert(frame.bezelLead == null);
        return true;
    }

    // Q40 (stories 15-17): a round field accepts the metrics drawn as a gauge
    // or as zone segments (stress, Body Battery, heart rate); the bottom
    // field and the bezel ring accept goal metrics only (steps).
    (:test)
    function fieldKindsAcceptOnlyTheStylesTheyCanDraw(logger as Test.Logger) as Boolean {
        var fields = [FIELD_LEFT, FIELD_CENTER, FIELD_RIGHT, FIELD_BOTTOM, FIELD_BEZEL_RING]
            as Array<Field>;
        var round = [true, true, true, false] as Array<Boolean>;
        var goal = [false, false, false, true] as Array<Boolean>;
        // In Metric order: stress, Body Battery, heart rate, steps.
        var metrics = [METRIC_STRESS, METRIC_BODY_BATTERY, METRIC_HEART_RATE, METRIC_STEPS]
            as Array<Metric>;
        for (var f = 0; f < fields.size(); f++) {
            var expected = f < 3 ? round : goal;
            for (var m = 0; m < metrics.size(); m++) {
                Test.assertMessage(expected[m] == FaceModel.accepts(fields[f], metrics[m]),
                    "field " + fields[f] + ", metric " + metrics[m]);
            }
        }
        return true;
    }
}
}

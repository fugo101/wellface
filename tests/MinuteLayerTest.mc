import Toybox.Lang;
import Toybox.Test;

(:test)
module MinuteLayerTest {
    (:test)
    function onlyMinuteChangesMakeTheMinuteLayerStale(logger as Test.Logger) as Boolean {
        var config = FaceModel.resolve(FaceConfigs.defaultConfig());
        var perSecond = CHANGE_SECOND | CHANGE_PER_SECOND;
        var minute = CHANGE_CLOCK | CHANGE_MINUTE_DATA;
        Test.assert(!RefreshPlan.minuteLayerChanged(0, config));
        Test.assert(!RefreshPlan.minuteLayerChanged(CHANGE_SECOND, config));
        Test.assert(!RefreshPlan.minuteLayerChanged(CHANGE_PER_SECOND, config));
        Test.assert(!RefreshPlan.minuteLayerChanged(perSecond, config));
        Test.assert(RefreshPlan.minuteLayerChanged(CHANGE_CLOCK, config));
        Test.assert(RefreshPlan.minuteLayerChanged(CHANGE_MINUTE_DATA, config));
        Test.assert(RefreshPlan.minuteLayerChanged(minute | perSecond, config));
        return true;
    }

    (:test)
    function theStaticLayerFollowsTheLitTickCounts(logger as Test.Logger) as Boolean {
        var config = FaceModel.resolve(FaceConfigs.defaultConfig());
        var snapshot = CatalogSnapshots.normal();
        snapshot.stepsGoal = 1500;
        snapshot.steps = 500;
        var previous = FaceModel.compute(snapshot, config);
        Test.assert(RefreshPlan.staticLayerChanged(null, previous));

        snapshot.steps = 599;
        var next = FaceModel.compute(snapshot, config);
        Test.assert(!next.leftArc.number.text.equals(previous.leftArc.number.text));
        Test.assert(!RefreshPlan.staticLayerChanged(previous, next));

        snapshot.steps = 600;
        next = FaceModel.compute(snapshot, config);
        Test.assertEqual(previous.litTicks.left + 1, next.litTicks.left);
        Test.assert(RefreshPlan.staticLayerChanged(previous, next));

        snapshot.imGoal = 150;
        snapshot.im = 90;
        previous = FaceModel.compute(snapshot, config);
        snapshot.im = 100;
        next = FaceModel.compute(snapshot, config);
        Test.assertEqual(previous.litTicks.right + 1, next.litTicks.right);
        Test.assert(RefreshPlan.staticLayerChanged(previous, next));
        return true;
    }

    (:test)
    function savedLitTickCountsDetectInPlaceChanges(logger as Test.Logger) as Boolean {
        var config = FaceModel.resolve(FaceConfigs.defaultConfig());
        var snapshot = CatalogSnapshots.normal();
        snapshot.stepsGoal = 1500;
        snapshot.steps = 599;
        var frame = FaceModel.compute(snapshot, config);
        var before = new LitTicksPart(frame.litTicks.left, frame.litTicks.right);

        snapshot.steps = 600;
        var updated = FaceModel.update(frame, snapshot, config, CHANGE_MINUTE_DATA);
        Test.assert(updated == frame);
        Test.assert(RefreshPlan.staticLayerChanged(before, updated));
        Test.assert(!RefreshPlan.staticLayerChanged(frame, updated));

        before = new LitTicksPart(frame.litTicks.left, frame.litTicks.right);
        snapshot.steps = 601;
        updated = FaceModel.update(frame, snapshot, config, CHANGE_MINUTE_DATA);
        Test.assert(updated == frame);
        Test.assert(!RefreshPlan.staticLayerChanged(before, updated));
        return true;
    }
}

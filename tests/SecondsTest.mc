import Toybox.Lang;
import Toybox.Test;

(:test)
module SecondsTest {
    (:test)
    function secondOnlyUpdateTouchesOnlyTheSeconds(logger as Test.Logger) as Boolean {
        var config = FaceModel.resolve(FaceConfigs.defaultConfig());
        var sample = CatalogSnapshots.normal();
        var previous = FaceModel.compute(sample, config);
        sample.second = 7;
        var expected = FaceModel.compute(sample, config);
        // Other values wait for their own change kinds.
        sample.hour = 20;
        sample.day = 28;
        sample.steps = 10000;
        sample.im = 150;
        sample.hr = 130;
        var updated = FaceModel.update(previous, sample, config, CHANGE_SECOND);
        Test.assert(updated == previous);
        Test.assertEqual("07", updated.seconds.text);
        Test.assert(FrameEquality.framesEqual(expected, updated));
        return true;
    }

    (:test)
    function nullSecondHidesTheSecondsAndTheNextSecondRestoresThem(logger as Test.Logger)
            as Boolean {
        var config = FaceModel.resolve(FaceConfigs.defaultConfig());
        var sample = CatalogSnapshots.normal();
        var previous = FaceModel.compute(sample, config);
        sample.second = null;
        var updated = FaceModel.update(previous, sample, config, CHANGE_SECOND);
        Test.assertEqual("", updated.seconds.text);
        Test.assert(FrameEquality.framesEqual(FaceModel.compute(sample, config), updated));

        sample.second = 0;
        updated = FaceModel.update(updated, sample, config, CHANGE_SECOND);
        Test.assertEqual("00", updated.seconds.text);
        Test.assert(FrameEquality.framesEqual(FaceModel.compute(sample, config), updated));
        return true;
    }
}

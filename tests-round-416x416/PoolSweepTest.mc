import Toybox.Lang;
import Toybox.Test;

// The 416 px spec table, split at the warning and snap ranges.
(:test)
module PoolSweepTest {
    function sweep(first as Number, last as Number, snapped as Number?) as Boolean {
        var levels = GoldenValues.pool_levels();
        var config = FaceModel.resolve(new FaceConfig("mint"));
        var sample = CatalogSnapshots.normal();
        var frame = FaceModel.compute(sample, config);
        for (var bb = first; bb <= last; bb++) {
            sample.bb = bb;
            FaceModel.update(frame, sample, config, CHANGE_MINUTE_DATA);
            var pool = frame.pool;
            Test.assertEqualMessage(levels[bb], pool == null ? null : pool.clip.y, "BB " + bb);
            if (snapped != null) {
                Test.assertEqualMessage(snapped, pool == null ? null : pool.clip.y, "snap at BB " + bb);
            }
        }
        return true;
    }

    function sweepSnap(index as Number) as Boolean {
        var range = GoldenValues.pool_snap_ranges()[index];
        return sweep(range[0], range[1], range[2]);
    }

    (:test)
    function beforeBottomSnap(logger as Test.Logger) as Boolean {
        return sweep(0, GoldenValues.pool_snap_ranges()[0][0] - 1, null);
    }

    (:test)
    function belowBottomEdge(logger as Test.Logger) as Boolean {
        return sweepSnap(0);
    }

    (:test)
    function aboveBottomEdge(logger as Test.Logger) as Boolean {
        return sweepSnap(1);
    }

    (:test)
    function afterBottomSnapThroughCritical(logger as Test.Logger) as Boolean {
        return sweep(GoldenValues.pool_snap_ranges()[1][1] + 1, 14, null);
    }

    (:test)
    function lowWarning(logger as Test.Logger) as Boolean {
        return sweep(15, 24, null);
    }

    (:test)
    function normalBeforeTopSnap(logger as Test.Logger) as Boolean {
        return sweep(25, GoldenValues.pool_snap_ranges()[2][0] - 1, null);
    }

    (:test)
    function belowTopEdge(logger as Test.Logger) as Boolean {
        return sweepSnap(2);
    }

    (:test)
    function aboveTopEdge(logger as Test.Logger) as Boolean {
        return sweepSnap(3);
    }

    (:test)
    function afterTopSnapThroughFull(logger as Test.Logger) as Boolean {
        return sweep(GoldenValues.pool_snap_ranges()[3][1] + 1, 100, null);
    }
}

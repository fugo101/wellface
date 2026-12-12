import Toybox.Lang;
import Toybox.Test;

(:test)
module DrawBudgetTest {
    function describe(draws as DrawBudget) as String {
        return "D(" + draws.staticCalls + "," + draws.minuteCalls + "," + draws.secondCalls + ")";
    }

    function matches(expected as Dictionary<String, String>, frame as Frame or AodFrame,
            logger as Test.Logger) as Boolean {
        var actual = describe(FaceModel.drawBudget(frame));
        if (actual.equals(expected["adjusted"])) {
            return true;
        }
        logger.debug("GOLDEN draw budget " + actual + " (expected " + expected["adjusted"]
            + ", design counted " + expected["raw"] + ")");
        return false;
    }

    // The exporter verifies one budget per sample across the design sizes.
    // Each device checks its own computed counts against that same budget.
    (:test)
    function catalogBudgetsAgreeAcrossSizes(logger as Test.Logger) as Boolean {
        var config = FaceModel.resolve(FaceConfigs.defaultConfig());
        var awake = CatalogBudgetSamples.awake();
        for (var i = 0; i < awake.size(); i++) {
            var sample = awake[i];
            var draws = FaceModel.drawBudget(FaceModel.compute(sample[1], config));
            Test.assertEqualMessage(sample[2], describe(draws), sample[0]);
        }
        var aod = CatalogBudgetSamples.aod();
        for (var i = 0; i < aod.size(); i++) {
            var sample = aod[i];
            var draws = FaceModel.drawBudget(FaceModel.computeAod(sample[1], config));
            Test.assertEqualMessage(sample[2], describe(draws), sample[0]);
        }
        return true;
    }
}

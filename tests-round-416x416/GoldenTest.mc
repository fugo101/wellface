import Toybox.Lang;
import Toybox.Test;

// The Wellface 2 golden tests: every section of every 416x416 catalog frame
// that the model computes, in every theme, against GoldenValues
// (tools/goldengen, the design's own drawing). Tests pair golden sections
// with the frame's catalog snapshot (CatalogSnapshots). One pool test per
// frame checks the pool, waterline and readout sections together.
// Long-press targets share one grid across frames.
//
// A failing test prints each differing part as
// "GOLDEN <part>=<actual> (expected <golden>)". The golden values are never
// edited to match: change the design, the fonts or tools/goldengen and run
// scripts/gen-golden.sh, or fix the model.
(:test)
module GoldenTest {
    function config(theme as String) as ResolvedFaceConfig {
        return FaceModel.resolve(new FaceConfig(theme));
    }

    // The clock section of the frame computed for the snapshot in the theme.
    function clock(expected as Dictionary<String, String>, snapshot as Snapshot, theme as String,
            logger as Test.Logger) as Boolean {
        return matches(expected,
            FrameEquality.clockSection(FaceModel.compute(snapshot, config(theme))), logger);
    }

    // The Always On section of the frame computed for the snapshot in the
    // theme.
    function aod(expected as Dictionary<String, String>, snapshot as Snapshot, theme as String,
            logger as Test.Logger) as Boolean {
        return matches(expected,
            FrameEquality.aodSection(FaceModel.computeAod(snapshot, config(theme))), logger);
    }

    function staticLayer(expected as Dictionary<String, String>, snapshot as Snapshot, theme as String,
            logger as Test.Logger) as Boolean {
        return matches(expected, FrameEquality.staticSection(
            FaceModel.compute(snapshot, config(theme))), logger);
    }

    function goal(expected as Dictionary<String, String>, snapshot as Snapshot, theme as String,
            logger as Test.Logger) as Boolean {
        return matches(expected, FrameEquality.goalSection(
            FaceModel.compute(snapshot, config(theme))), logger);
    }

    function poolParts(snapshot as Snapshot, theme as String, logger as Test.Logger,
            expectedPool as Dictionary<String, String>, expectedWaterline as Dictionary<String, String>,
            expectedReadout as Dictionary<String, String>) as Boolean {
        var frame = FaceModel.compute(snapshot, config(theme));
        var pool = matches(expectedPool, FrameEquality.poolSection(frame), logger);
        var waterline = matches(expectedWaterline, FrameEquality.waterlineSection(frame), logger);
        var readout = matches(expectedReadout, FrameEquality.bbReadoutSection(frame), logger);
        return pool && waterline && readout;
    }

    function readouts(snapshot as Snapshot, theme as String, logger as Test.Logger,
            expectedHr as Dictionary<String, String>, expectedStress as Dictionary<String, String>,
            expectedBattery as Dictionary<String, String>, expectedDraws as Dictionary<String, String>)
            as Boolean {
        var frame = FaceModel.compute(snapshot, config(theme));
        var hr = matches(expectedHr, FrameEquality.bubbleSection(frame.leftBubble), logger);
        var stress = matches(expectedStress, FrameEquality.bubbleSection(frame.rightBubble), logger);
        var battery = matches(expectedBattery, FrameEquality.batterySection(frame.topReadout), logger);
        var draws = DrawBudgetTest.matches(expectedDraws, frame, logger);
        return hr && stress && battery && draws;
    }

    (:test)
    function long_press(logger as Test.Logger) as Boolean {
        var targets = FaceModel.longPressTargets(config("mint"));
        return matches(GoldenValues.long_press(), FrameEquality.longPressSection(targets), logger);
    }

    // Whether the section holds exactly the golden parts with the golden
    // records; logs every difference.
    function matches(expected as Dictionary<String, String>,
            actual as Dictionary<String, String>, logger as Test.Logger) as Boolean {
        var same = true;
        var parts = expected.keys();
        for (var i = 0; i < parts.size(); i++) {
            var part = parts[i];
            var record = actual[part];
            if (record == null || !record.equals(expected[part])) {
                logger.debug("GOLDEN " + part + "=" + record
                    + " (expected " + expected[part] + ")");
                same = false;
            }
        }
        parts = actual.keys();
        for (var i = 0; i < parts.size(); i++) {
            if (!expected.hasKey(parts[i])) {
                logger.debug("GOLDEN " + parts[i] + "=" + actual[parts[i]] + " (no golden part)");
                same = false;
            }
        }
        return same;
    }

    (:test)
    function pool_mint_normal(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.normal(), "mint", logger,
            GoldenValues.pool_mint_normal(), GoldenValues.waterline_mint_normal(),
            GoldenValues.bb_readout_mint_normal());
    }

    (:test)
    function pool_mint_normal_noseconds(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.normal_noseconds(), "mint", logger,
            GoldenValues.pool_mint_normal_noseconds(), GoldenValues.waterline_mint_normal_noseconds(),
            GoldenValues.bb_readout_mint_normal_noseconds());
    }

    (:test)
    function pool_mint_warn_orange(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.warn_orange(), "mint", logger,
            GoldenValues.pool_mint_warn_orange(), GoldenValues.waterline_mint_warn_orange(),
            GoldenValues.bb_readout_mint_warn_orange());
    }

    (:test)
    function pool_mint_warn_red(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.warn_red(), "mint", logger,
            GoldenValues.pool_mint_warn_red(), GoldenValues.waterline_mint_warn_red(),
            GoldenValues.bb_readout_mint_warn_red());
    }

    (:test)
    function pool_mint_bb_0(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.bb_0(), "mint", logger,
            GoldenValues.pool_mint_bb_0(), GoldenValues.waterline_mint_bb_0(),
            GoldenValues.bb_readout_mint_bb_0());
    }

    (:test)
    function pool_mint_bb_6(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.bb_6(), "mint", logger,
            GoldenValues.pool_mint_bb_6(), GoldenValues.waterline_mint_bb_6(),
            GoldenValues.bb_readout_mint_bb_6());
    }

    (:test)
    function pool_mint_bb_10(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.bb_10(), "mint", logger,
            GoldenValues.pool_mint_bb_10(), GoldenValues.waterline_mint_bb_10(),
            GoldenValues.bb_readout_mint_bb_10());
    }

    (:test)
    function pool_mint_bb_15(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.bb_15(), "mint", logger,
            GoldenValues.pool_mint_bb_15(), GoldenValues.waterline_mint_bb_15(),
            GoldenValues.bb_readout_mint_bb_15());
    }

    (:test)
    function pool_mint_bb_20(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.bb_20(), "mint", logger,
            GoldenValues.pool_mint_bb_20(), GoldenValues.waterline_mint_bb_20(),
            GoldenValues.bb_readout_mint_bb_20());
    }

    (:test)
    function pool_mint_bb_30(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.bb_30(), "mint", logger,
            GoldenValues.pool_mint_bb_30(), GoldenValues.waterline_mint_bb_30(),
            GoldenValues.bb_readout_mint_bb_30());
    }

    (:test)
    function pool_mint_bb_42(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.bb_42(), "mint", logger,
            GoldenValues.pool_mint_bb_42(), GoldenValues.waterline_mint_bb_42(),
            GoldenValues.bb_readout_mint_bb_42());
    }

    (:test)
    function pool_mint_bb_48(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.bb_48(), "mint", logger,
            GoldenValues.pool_mint_bb_48(), GoldenValues.waterline_mint_bb_48(),
            GoldenValues.bb_readout_mint_bb_48());
    }

    (:test)
    function pool_mint_bb_56(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.bb_56(), "mint", logger,
            GoldenValues.pool_mint_bb_56(), GoldenValues.waterline_mint_bb_56(),
            GoldenValues.bb_readout_mint_bb_56());
    }

    (:test)
    function pool_mint_bb_75(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.bb_75(), "mint", logger,
            GoldenValues.pool_mint_bb_75(), GoldenValues.waterline_mint_bb_75(),
            GoldenValues.bb_readout_mint_bb_75());
    }

    (:test)
    function pool_mint_bb_90(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.bb_90(), "mint", logger,
            GoldenValues.pool_mint_bb_90(), GoldenValues.waterline_mint_bb_90(),
            GoldenValues.bb_readout_mint_bb_90());
    }

    (:test)
    function pool_mint_bb_100(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.bb_100(), "mint", logger,
            GoldenValues.pool_mint_bb_100(), GoldenValues.waterline_mint_bb_100(),
            GoldenValues.bb_readout_mint_bb_100());
    }

    (:test)
    function pool_mint_stress_65(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.stress_65(), "mint", logger,
            GoldenValues.pool_mint_stress_65(), GoldenValues.waterline_mint_stress_65(),
            GoldenValues.bb_readout_mint_stress_65());
    }

    (:test)
    function pool_mint_stress_90(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.stress_90(), "mint", logger,
            GoldenValues.pool_mint_stress_90(), GoldenValues.waterline_mint_stress_90(),
            GoldenValues.bb_readout_mint_stress_90());
    }

    (:test)
    function pool_mint_missing(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.missing(), "mint", logger,
            GoldenValues.pool_mint_missing(), GoldenValues.waterline_mint_missing(),
            GoldenValues.bb_readout_mint_missing());
    }

    (:test)
    function pool_mint_goal_reached(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.goal_reached(), "mint", logger,
            GoldenValues.pool_mint_goal_reached(), GoldenValues.waterline_mint_goal_reached(),
            GoldenValues.bb_readout_mint_goal_reached());
    }

    (:test)
    function pool_mint_widest(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.widest(), "mint", logger,
            GoldenValues.pool_mint_widest(), GoldenValues.waterline_mint_widest(),
            GoldenValues.bb_readout_mint_widest());
    }

    (:test)
    function pool_volt_normal(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.normal(), "volt", logger,
            GoldenValues.pool_volt_normal(), GoldenValues.waterline_volt_normal(),
            GoldenValues.bb_readout_volt_normal());
    }

    (:test)
    function pool_volt_warn_orange(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.warn_orange(), "volt", logger,
            GoldenValues.pool_volt_warn_orange(), GoldenValues.waterline_volt_warn_orange(),
            GoldenValues.bb_readout_volt_warn_orange());
    }

    (:test)
    function pool_volt_warn_red(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.warn_red(), "volt", logger,
            GoldenValues.pool_volt_warn_red(), GoldenValues.waterline_volt_warn_red(),
            GoldenValues.bb_readout_volt_warn_red());
    }

    (:test)
    function pool_aqua_normal(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.normal(), "aqua", logger,
            GoldenValues.pool_aqua_normal(), GoldenValues.waterline_aqua_normal(),
            GoldenValues.bb_readout_aqua_normal());
    }

    (:test)
    function pool_aqua_warn_orange(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.warn_orange(), "aqua", logger,
            GoldenValues.pool_aqua_warn_orange(), GoldenValues.waterline_aqua_warn_orange(),
            GoldenValues.bb_readout_aqua_warn_orange());
    }

    (:test)
    function pool_aqua_warn_red(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.warn_red(), "aqua", logger,
            GoldenValues.pool_aqua_warn_red(), GoldenValues.waterline_aqua_warn_red(),
            GoldenValues.bb_readout_aqua_warn_red());
    }

    (:test)
    function pool_glacier_normal(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.normal(), "glacier", logger,
            GoldenValues.pool_glacier_normal(), GoldenValues.waterline_glacier_normal(),
            GoldenValues.bb_readout_glacier_normal());
    }

    (:test)
    function pool_glacier_warn_orange(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.warn_orange(), "glacier", logger,
            GoldenValues.pool_glacier_warn_orange(), GoldenValues.waterline_glacier_warn_orange(),
            GoldenValues.bb_readout_glacier_warn_orange());
    }

    (:test)
    function pool_glacier_warn_red(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.warn_red(), "glacier", logger,
            GoldenValues.pool_glacier_warn_red(), GoldenValues.waterline_glacier_warn_red(),
            GoldenValues.bb_readout_glacier_warn_red());
    }

    (:test)
    function pool_lavender_normal(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.normal(), "lavender", logger,
            GoldenValues.pool_lavender_normal(), GoldenValues.waterline_lavender_normal(),
            GoldenValues.bb_readout_lavender_normal());
    }

    (:test)
    function pool_lavender_warn_orange(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.warn_orange(), "lavender", logger,
            GoldenValues.pool_lavender_warn_orange(), GoldenValues.waterline_lavender_warn_orange(),
            GoldenValues.bb_readout_lavender_warn_orange());
    }

    (:test)
    function pool_lavender_warn_red(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.warn_red(), "lavender", logger,
            GoldenValues.pool_lavender_warn_red(), GoldenValues.waterline_lavender_warn_red(),
            GoldenValues.bb_readout_lavender_warn_red());
    }

    (:test)
    function pool_platinum_normal(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.normal(), "platinum", logger,
            GoldenValues.pool_platinum_normal(), GoldenValues.waterline_platinum_normal(),
            GoldenValues.bb_readout_platinum_normal());
    }

    (:test)
    function pool_platinum_warn_orange(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.warn_orange(), "platinum", logger,
            GoldenValues.pool_platinum_warn_orange(), GoldenValues.waterline_platinum_warn_orange(),
            GoldenValues.bb_readout_platinum_warn_orange());
    }

    (:test)
    function pool_platinum_warn_red(logger as Test.Logger) as Boolean {
        return poolParts(CatalogSnapshots.warn_red(), "platinum", logger,
            GoldenValues.pool_platinum_warn_red(), GoldenValues.waterline_platinum_warn_red(),
            GoldenValues.bb_readout_platinum_warn_red());
    }

    (:test)
    function clock_mint_normal(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_normal(), CatalogSnapshots.normal(), "mint", logger);
    }

    (:test)
    function clock_mint_normal_noseconds(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_normal_noseconds(),
            CatalogSnapshots.normal_noseconds(), "mint", logger);
    }

    (:test)
    function clock_mint_warn_orange(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_warn_orange(), CatalogSnapshots.warn_orange(),
            "mint", logger);
    }

    (:test)
    function clock_mint_warn_red(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_warn_red(), CatalogSnapshots.warn_red(),
            "mint", logger);
    }

    (:test)
    function clock_mint_bb_0(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_bb_0(), CatalogSnapshots.bb_0(), "mint", logger);
    }

    (:test)
    function clock_mint_bb_6(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_bb_6(), CatalogSnapshots.bb_6(), "mint", logger);
    }

    (:test)
    function clock_mint_bb_10(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_bb_10(), CatalogSnapshots.bb_10(), "mint", logger);
    }

    (:test)
    function clock_mint_bb_15(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_bb_15(), CatalogSnapshots.bb_15(), "mint", logger);
    }

    (:test)
    function clock_mint_bb_20(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_bb_20(), CatalogSnapshots.bb_20(), "mint", logger);
    }

    (:test)
    function clock_mint_bb_30(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_bb_30(), CatalogSnapshots.bb_30(), "mint", logger);
    }

    (:test)
    function clock_mint_bb_42(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_bb_42(), CatalogSnapshots.bb_42(), "mint", logger);
    }

    (:test)
    function clock_mint_bb_48(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_bb_48(), CatalogSnapshots.bb_48(), "mint", logger);
    }

    (:test)
    function clock_mint_bb_56(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_bb_56(), CatalogSnapshots.bb_56(), "mint", logger);
    }

    (:test)
    function clock_mint_bb_75(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_bb_75(), CatalogSnapshots.bb_75(), "mint", logger);
    }

    (:test)
    function clock_mint_bb_90(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_bb_90(), CatalogSnapshots.bb_90(), "mint", logger);
    }

    (:test)
    function clock_mint_bb_100(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_bb_100(), CatalogSnapshots.bb_100(), "mint", logger);
    }

    (:test)
    function clock_mint_stress_65(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_stress_65(), CatalogSnapshots.stress_65(),
            "mint", logger);
    }

    (:test)
    function clock_mint_stress_90(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_stress_90(), CatalogSnapshots.stress_90(),
            "mint", logger);
    }

    (:test)
    function clock_mint_missing(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_missing(), CatalogSnapshots.missing(), "mint", logger);
    }

    (:test)
    function clock_mint_goal_reached(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_goal_reached(), CatalogSnapshots.goal_reached(),
            "mint", logger);
    }

    (:test)
    function clock_mint_widest(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_mint_widest(), CatalogSnapshots.widest(), "mint", logger);
    }

    (:test)
    function clock_volt_normal(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_volt_normal(), CatalogSnapshots.normal(), "volt", logger);
    }

    (:test)
    function clock_volt_warn_orange(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_volt_warn_orange(), CatalogSnapshots.warn_orange(),
            "volt", logger);
    }

    (:test)
    function clock_volt_warn_red(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_volt_warn_red(), CatalogSnapshots.warn_red(),
            "volt", logger);
    }

    (:test)
    function clock_aqua_normal(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_aqua_normal(), CatalogSnapshots.normal(), "aqua", logger);
    }

    (:test)
    function clock_aqua_warn_orange(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_aqua_warn_orange(), CatalogSnapshots.warn_orange(),
            "aqua", logger);
    }

    (:test)
    function clock_aqua_warn_red(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_aqua_warn_red(), CatalogSnapshots.warn_red(),
            "aqua", logger);
    }

    (:test)
    function clock_glacier_normal(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_glacier_normal(), CatalogSnapshots.normal(),
            "glacier", logger);
    }

    (:test)
    function clock_glacier_warn_orange(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_glacier_warn_orange(), CatalogSnapshots.warn_orange(),
            "glacier", logger);
    }

    (:test)
    function clock_glacier_warn_red(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_glacier_warn_red(), CatalogSnapshots.warn_red(),
            "glacier", logger);
    }

    (:test)
    function clock_lavender_normal(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_lavender_normal(), CatalogSnapshots.normal(),
            "lavender", logger);
    }

    (:test)
    function clock_lavender_warn_orange(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_lavender_warn_orange(), CatalogSnapshots.warn_orange(),
            "lavender", logger);
    }

    (:test)
    function clock_lavender_warn_red(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_lavender_warn_red(), CatalogSnapshots.warn_red(),
            "lavender", logger);
    }

    (:test)
    function clock_platinum_normal(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_platinum_normal(), CatalogSnapshots.normal(),
            "platinum", logger);
    }

    (:test)
    function clock_platinum_warn_orange(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_platinum_warn_orange(), CatalogSnapshots.warn_orange(),
            "platinum", logger);
    }

    (:test)
    function clock_platinum_warn_red(logger as Test.Logger) as Boolean {
        return clock(GoldenValues.clock_platinum_warn_red(), CatalogSnapshots.warn_red(),
            "platinum", logger);
    }

    (:test)
    function aod_mint_aod(logger as Test.Logger) as Boolean {
        return aod(GoldenValues.aod_mint_aod(), CatalogSnapshots.aod(), "mint", logger);
    }

    (:test)
    function aod_mint_aod_0808(logger as Test.Logger) as Boolean {
        return aod(GoldenValues.aod_mint_aod_0808(), CatalogSnapshots.aod_0808(), "mint", logger);
    }

    (:test)
    function aod_volt_aod_0808(logger as Test.Logger) as Boolean {
        return aod(GoldenValues.aod_volt_aod_0808(), CatalogSnapshots.aod_0808(), "volt", logger);
    }

    (:test)
    function aod_aqua_aod_0808(logger as Test.Logger) as Boolean {
        return aod(GoldenValues.aod_aqua_aod_0808(), CatalogSnapshots.aod_0808(), "aqua", logger);
    }

    (:test)
    function aod_glacier_aod_0808(logger as Test.Logger) as Boolean {
        return aod(GoldenValues.aod_glacier_aod_0808(), CatalogSnapshots.aod_0808(),
            "glacier", logger);
    }

    (:test)
    function aod_lavender_aod_0808(logger as Test.Logger) as Boolean {
        return aod(GoldenValues.aod_lavender_aod_0808(), CatalogSnapshots.aod_0808(),
            "lavender", logger);
    }

    (:test)
    function aod_platinum_aod_0808(logger as Test.Logger) as Boolean {
        return aod(GoldenValues.aod_platinum_aod_0808(), CatalogSnapshots.aod_0808(),
            "platinum", logger);
    }

    (:test)
    function static_mint_normal(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_normal(),
            CatalogSnapshots.normal(), "mint", logger);
    }

    (:test)
    function static_mint_normal_noseconds(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_normal_noseconds(),
            CatalogSnapshots.normal_noseconds(), "mint", logger);
    }

    (:test)
    function static_mint_warn_orange(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_warn_orange(),
            CatalogSnapshots.warn_orange(), "mint", logger);
    }

    (:test)
    function static_mint_warn_red(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_warn_red(),
            CatalogSnapshots.warn_red(), "mint", logger);
    }

    (:test)
    function static_mint_bb_0(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_bb_0(),
            CatalogSnapshots.bb_0(), "mint", logger);
    }

    (:test)
    function static_mint_bb_6(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_bb_6(),
            CatalogSnapshots.bb_6(), "mint", logger);
    }

    (:test)
    function static_mint_bb_10(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_bb_10(),
            CatalogSnapshots.bb_10(), "mint", logger);
    }

    (:test)
    function static_mint_bb_15(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_bb_15(),
            CatalogSnapshots.bb_15(), "mint", logger);
    }

    (:test)
    function static_mint_bb_20(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_bb_20(),
            CatalogSnapshots.bb_20(), "mint", logger);
    }

    (:test)
    function static_mint_bb_30(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_bb_30(),
            CatalogSnapshots.bb_30(), "mint", logger);
    }

    (:test)
    function static_mint_bb_42(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_bb_42(),
            CatalogSnapshots.bb_42(), "mint", logger);
    }

    (:test)
    function static_mint_bb_48(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_bb_48(),
            CatalogSnapshots.bb_48(), "mint", logger);
    }

    (:test)
    function static_mint_bb_56(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_bb_56(),
            CatalogSnapshots.bb_56(), "mint", logger);
    }

    (:test)
    function static_mint_bb_75(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_bb_75(),
            CatalogSnapshots.bb_75(), "mint", logger);
    }

    (:test)
    function static_mint_bb_90(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_bb_90(),
            CatalogSnapshots.bb_90(), "mint", logger);
    }

    (:test)
    function static_mint_bb_100(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_bb_100(),
            CatalogSnapshots.bb_100(), "mint", logger);
    }

    (:test)
    function static_mint_stress_65(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_stress_65(),
            CatalogSnapshots.stress_65(), "mint", logger);
    }

    (:test)
    function static_mint_stress_90(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_stress_90(),
            CatalogSnapshots.stress_90(), "mint", logger);
    }

    (:test)
    function static_mint_missing(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_missing(),
            CatalogSnapshots.missing(), "mint", logger);
    }

    (:test)
    function static_mint_goal_reached(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_goal_reached(),
            CatalogSnapshots.goal_reached(), "mint", logger);
    }

    (:test)
    function static_mint_widest(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_mint_widest(),
            CatalogSnapshots.widest(), "mint", logger);
    }

    (:test)
    function static_volt_normal(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_volt_normal(),
            CatalogSnapshots.normal(), "volt", logger);
    }

    (:test)
    function static_volt_warn_orange(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_volt_warn_orange(),
            CatalogSnapshots.warn_orange(), "volt", logger);
    }

    (:test)
    function static_volt_warn_red(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_volt_warn_red(),
            CatalogSnapshots.warn_red(), "volt", logger);
    }

    (:test)
    function static_aqua_normal(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_aqua_normal(),
            CatalogSnapshots.normal(), "aqua", logger);
    }

    (:test)
    function static_aqua_warn_orange(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_aqua_warn_orange(),
            CatalogSnapshots.warn_orange(), "aqua", logger);
    }

    (:test)
    function static_aqua_warn_red(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_aqua_warn_red(),
            CatalogSnapshots.warn_red(), "aqua", logger);
    }

    (:test)
    function static_glacier_normal(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_glacier_normal(),
            CatalogSnapshots.normal(), "glacier", logger);
    }

    (:test)
    function static_glacier_warn_orange(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_glacier_warn_orange(),
            CatalogSnapshots.warn_orange(), "glacier", logger);
    }

    (:test)
    function static_glacier_warn_red(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_glacier_warn_red(),
            CatalogSnapshots.warn_red(), "glacier", logger);
    }

    (:test)
    function static_lavender_normal(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_lavender_normal(),
            CatalogSnapshots.normal(), "lavender", logger);
    }

    (:test)
    function static_lavender_warn_orange(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_lavender_warn_orange(),
            CatalogSnapshots.warn_orange(), "lavender", logger);
    }

    (:test)
    function static_lavender_warn_red(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_lavender_warn_red(),
            CatalogSnapshots.warn_red(), "lavender", logger);
    }

    (:test)
    function static_platinum_normal(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_platinum_normal(),
            CatalogSnapshots.normal(), "platinum", logger);
    }

    (:test)
    function static_platinum_warn_orange(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_platinum_warn_orange(),
            CatalogSnapshots.warn_orange(), "platinum", logger);
    }

    (:test)
    function static_platinum_warn_red(logger as Test.Logger) as Boolean {
        return staticLayer(GoldenValues.static_platinum_warn_red(),
            CatalogSnapshots.warn_red(), "platinum", logger);
    }

    (:test)
    function goal_mint_normal(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_normal(),
            CatalogSnapshots.normal(), "mint", logger);
    }

    (:test)
    function goal_mint_normal_noseconds(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_normal_noseconds(),
            CatalogSnapshots.normal_noseconds(), "mint", logger);
    }

    (:test)
    function goal_mint_warn_orange(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_warn_orange(),
            CatalogSnapshots.warn_orange(), "mint", logger);
    }

    (:test)
    function goal_mint_warn_red(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_warn_red(),
            CatalogSnapshots.warn_red(), "mint", logger);
    }

    (:test)
    function goal_mint_bb_0(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_bb_0(),
            CatalogSnapshots.bb_0(), "mint", logger);
    }

    (:test)
    function goal_mint_bb_6(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_bb_6(),
            CatalogSnapshots.bb_6(), "mint", logger);
    }

    (:test)
    function goal_mint_bb_10(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_bb_10(),
            CatalogSnapshots.bb_10(), "mint", logger);
    }

    (:test)
    function goal_mint_bb_15(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_bb_15(),
            CatalogSnapshots.bb_15(), "mint", logger);
    }

    (:test)
    function goal_mint_bb_20(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_bb_20(),
            CatalogSnapshots.bb_20(), "mint", logger);
    }

    (:test)
    function goal_mint_bb_30(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_bb_30(),
            CatalogSnapshots.bb_30(), "mint", logger);
    }

    (:test)
    function goal_mint_bb_42(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_bb_42(),
            CatalogSnapshots.bb_42(), "mint", logger);
    }

    (:test)
    function goal_mint_bb_48(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_bb_48(),
            CatalogSnapshots.bb_48(), "mint", logger);
    }

    (:test)
    function goal_mint_bb_56(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_bb_56(),
            CatalogSnapshots.bb_56(), "mint", logger);
    }

    (:test)
    function goal_mint_bb_75(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_bb_75(),
            CatalogSnapshots.bb_75(), "mint", logger);
    }

    (:test)
    function goal_mint_bb_90(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_bb_90(),
            CatalogSnapshots.bb_90(), "mint", logger);
    }

    (:test)
    function goal_mint_bb_100(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_bb_100(),
            CatalogSnapshots.bb_100(), "mint", logger);
    }

    (:test)
    function goal_mint_stress_65(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_stress_65(),
            CatalogSnapshots.stress_65(), "mint", logger);
    }

    (:test)
    function goal_mint_stress_90(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_stress_90(),
            CatalogSnapshots.stress_90(), "mint", logger);
    }

    (:test)
    function goal_mint_missing(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_missing(),
            CatalogSnapshots.missing(), "mint", logger);
    }

    (:test)
    function goal_mint_goal_reached(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_goal_reached(),
            CatalogSnapshots.goal_reached(), "mint", logger);
    }

    (:test)
    function goal_mint_widest(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_mint_widest(),
            CatalogSnapshots.widest(), "mint", logger);
    }

    (:test)
    function goal_volt_normal(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_volt_normal(),
            CatalogSnapshots.normal(), "volt", logger);
    }

    (:test)
    function goal_volt_warn_orange(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_volt_warn_orange(),
            CatalogSnapshots.warn_orange(), "volt", logger);
    }

    (:test)
    function goal_volt_warn_red(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_volt_warn_red(),
            CatalogSnapshots.warn_red(), "volt", logger);
    }

    (:test)
    function goal_aqua_normal(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_aqua_normal(),
            CatalogSnapshots.normal(), "aqua", logger);
    }

    (:test)
    function goal_aqua_warn_orange(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_aqua_warn_orange(),
            CatalogSnapshots.warn_orange(), "aqua", logger);
    }

    (:test)
    function goal_aqua_warn_red(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_aqua_warn_red(),
            CatalogSnapshots.warn_red(), "aqua", logger);
    }

    (:test)
    function goal_glacier_normal(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_glacier_normal(),
            CatalogSnapshots.normal(), "glacier", logger);
    }

    (:test)
    function goal_glacier_warn_orange(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_glacier_warn_orange(),
            CatalogSnapshots.warn_orange(), "glacier", logger);
    }

    (:test)
    function goal_glacier_warn_red(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_glacier_warn_red(),
            CatalogSnapshots.warn_red(), "glacier", logger);
    }

    (:test)
    function goal_lavender_normal(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_lavender_normal(),
            CatalogSnapshots.normal(), "lavender", logger);
    }

    (:test)
    function goal_lavender_warn_orange(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_lavender_warn_orange(),
            CatalogSnapshots.warn_orange(), "lavender", logger);
    }

    (:test)
    function goal_lavender_warn_red(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_lavender_warn_red(),
            CatalogSnapshots.warn_red(), "lavender", logger);
    }

    (:test)
    function goal_platinum_normal(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_platinum_normal(),
            CatalogSnapshots.normal(), "platinum", logger);
    }

    (:test)
    function goal_platinum_warn_orange(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_platinum_warn_orange(),
            CatalogSnapshots.warn_orange(), "platinum", logger);
    }

    (:test)
    function goal_platinum_warn_red(logger as Test.Logger) as Boolean {
        return goal(GoldenValues.goal_platinum_warn_red(),
            CatalogSnapshots.warn_red(), "platinum", logger);
    }
}

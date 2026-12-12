import Toybox.Lang;
import Toybox.Test;

// FaceModel's clock and goals: what the golden values cannot express. Updating a frame
// in place equals computing it again, a change of the second alone touches
// only the seconds, a missing second hides them without moving the time,
// Always On is recomputed on a clock change only, and the weekday's folding,
// short forms and English fallback. Size-independent: places come from the
// model, never from one size's numbers.
(:test)
module FaceModelTest {
    function config(theme as String) as ResolvedFaceConfig {
        return FaceModel.resolve(new FaceConfig(theme));
    }

    // The catalog snapshots the clock tests run over (both sizes have them).
    function samples() as Array<Snapshot> {
        return [CatalogSnapshots.normal(), CatalogSnapshots.normal_noseconds(),
            CatalogSnapshots.warn_red(), CatalogSnapshots.missing(), CatalogSnapshots.widest(),
            CatalogSnapshots.aod_0808()] as Array<Snapshot>;
    }

    function fromCodePoints(codePoints as Array<Number>) as String {
        var text = "";
        for (var i = 0; i < codePoints.size(); i++) {
            text += codePoints[i].toChar();
        }
        return text;
    }

    function withName(name as String?, weekday as Number) as Snapshot {
        var s = CatalogSnapshots.normal();
        s.weekdayName = name;
        s.weekday = weekday;
        return s;
    }

    // A section's record of a part, "missing" when it has none.
    function record(section as Dictionary<String, String>, part as String) as String {
        var value = section[part];
        return value != null ? value : "missing";
    }

    function assertUpdateEqualsCompute(from as Snapshot, to as Snapshot, changes as Number,
            what as String) as Void {
        var c = config("mint");
        var updated = FaceModel.update(FaceModel.compute(from, c), to, c, changes);
        var expected = FaceModel.compute(to, c);
        Test.assertMessage(FrameEquality.framesEqual(expected, updated), what + "\nexpected "
            + FrameEquality.describeFrame(expected) + "\nactual " + FrameEquality.describeFrame(updated));
    }

    (:test)
    function aClockUpdateEqualsAFullComputation(logger as Test.Logger) as Boolean {
        var all = samples();
        for (var a = 0; a < all.size(); a++) {
            for (var b = 0; b < all.size(); b++) {
                var to = samples()[a];
                var clock = all[b];
                to.hour = clock.hour;
                to.minute = clock.minute;
                to.second = clock.second;
                to.day = clock.day;
                to.month = clock.month;
                to.weekday = clock.weekday;
                to.weekdayName = clock.weekdayName;
                assertUpdateEqualsCompute(all[a], to, CHANGE_CLOCK | CHANGE_SECOND,
                    "clock and second, sample " + a + " to " + b);
            }
            // The next minute with the same second: the clock alone.
            var next = samples()[a];
            next.minute = (next.minute + 1) % 60;
            assertUpdateEqualsCompute(all[a], next, CHANGE_CLOCK, "clock, sample " + a);
        }
        return true;
    }

    (:test)
    function aSecondUpdateEqualsAFullComputation(logger as Test.Logger) as Boolean {
        var all = samples();
        var seconds = [0, 9, 10, 59, null] as Array<Number?>;
        for (var a = 0; a < all.size(); a++) {
            for (var i = 0; i < seconds.size(); i++) {
                var next = samples()[a];
                next.second = seconds[i];
                assertUpdateEqualsCompute(all[a], next, CHANGE_SECOND,
                    "second " + seconds[i] + ", sample " + a);
            }
        }
        return true;
    }

    (:test)
    function aChangeOfTheSecondAloneChangesOnlyTheSeconds(logger as Test.Logger) as Boolean {
        var c = config("mint");
        var frame = FaceModel.compute(CatalogSnapshots.normal(), c);
        var before = FrameEquality.clockSection(frame);
        var next = CatalogSnapshots.normal();
        next.second = 38;
        // A snapshot whose clock moved too: the fast path must not look.
        next.minute = 43;
        next.day = 13;
        next.steps = 100000;
        var leftNumber = frame.leftArc.number.text;
        var leftLit = frame.litTicks.left;
        var updated = FaceModel.update(frame, next, c, CHANGE_SECOND);
        Test.assert(updated == frame);
        var after = FrameEquality.clockSection(updated);
        var parts = ["time", "weekday", "date"] as Array<String>;
        for (var i = 0; i < parts.size(); i++) {
            Test.assertEqualMessage(record(before, parts[i]), record(after, parts[i]), parts[i]);
        }
        Test.assertEqual("38", updated.seconds.text);
        Test.assertEqual(frame.seconds.x, updated.seconds.x);
        Test.assertEqual(leftNumber, updated.leftArc.number.text);
        Test.assertEqual(leftLit, updated.litTicks.left);
        return true;
    }

    (:test)
    function eachGoalTickLightsAtItsBoundary(logger as Test.Logger) as Boolean {
        var c = config("mint");
        var s = CatalogSnapshots.normal();
        s.stepsGoal = 300;
        s.imGoal = 450;
        var frame = FaceModel.compute(s, c);
        // 300 / 15 = 20 steps and 450 / 15 = 30 minutes per tick.
        for (var tick = 1; tick <= 15; tick++) {
            for (var offset = -1; offset <= 1; offset++) {
                s.steps = 20 * tick + offset;
                s.im = 30 * tick + offset;
                FaceModel.update(frame, s, c, CHANGE_MINUTE_DATA);
                var expected = offset < 0 ? tick - 1 : tick;
                var label = "tick " + tick + ", offset " + offset;
                Test.assertEqualMessage(expected, frame.litTicks.left, "left " + label);
                Test.assertEqualMessage(expected, frame.litTicks.right, "right " + label);
            }
        }
        return true;
    }

    (:test)
    function goalsKeepTheNumberAndUseTheDesignsIconForMissingReadings(logger as Test.Logger)
            as Boolean {
        var c = config("mint");
        var s = CatalogSnapshots.normal();
        s.steps = 100000;
        s.stepsGoal = 0;
        s.imGoal = null;
        var frame = FaceModel.compute(s, c);
        Test.assertEqual("100.000", frame.leftArc.number.text);
        Test.assertEqual("95", frame.rightArc.number.text);
        Test.assert(frame.leftArc.icon == null);
        Test.assert(frame.rightArc.icon == null);
        Test.assertEqual(0, frame.litTicks.left);
        Test.assertEqual(0, frame.litTicks.right);

        s.steps = null;
        s.stepsGoal = 3110;
        s.im = 150;
        s.imGoal = 150;
        FaceModel.update(frame, s, c, CHANGE_MINUTE_DATA);
        var leftIcon = frame.leftArc.icon;
        var rightIcon = frame.rightArc.icon;
        Test.assertEqual("--", frame.leftArc.number.text);
        Test.assertEqual(0, frame.litTicks.left);
        Test.assertEqual(15, frame.litTicks.right);
        Test.assert(leftIcon != null && leftIcon.color == c.theme.gray);
        Test.assert(rightIcon != null && rightIcon.color == c.theme.accent);
        return true;
    }

    (:test)
    function goalsFollowTheMappedMetricAndKeepTheirPositions(logger as Test.Logger) as Boolean {
        var face = new FaceConfig("volt");
        face.setMetric(FIELD_LEFT_ARC, METRIC_INTENSITY_MINUTES);
        face.setMetric(FIELD_RIGHT_ARC, METRIC_STEPS);
        var c = FaceModel.resolve(face);
        var sample = CatalogSnapshots.normal();
        var frame = FaceModel.compute(sample, c);
        var defaultFrame = FaceModel.compute(sample, config("volt"));
        Test.assertEqual("95", frame.leftArc.number.text);
        Test.assertEqual("1.147", frame.rightArc.number.text);
        Test.assertEqual(9, frame.litTicks.left);
        Test.assertEqual(5, frame.litTicks.right);
        Test.assertEqual(defaultFrame.leftArc.number.x, frame.leftArc.number.x);
        var right = frame.rightArc.number;
        Test.assertEqual(Layout.IM_X,
            right.x + FaceModel.trackedWidth(right.text, right.font, right.tracking));
        Test.assertEqual(defaultFrame.leftArc.number.justify, frame.leftArc.number.justify);
        Test.assertEqual(defaultFrame.rightArc.number.justify, frame.rightArc.number.justify);
        var leftIcon = frame.leftArc.icon;
        var rightIcon = frame.rightArc.icon;
        Test.assert(leftIcon != null && leftIcon.kind == ICON_CHEVRON
            && leftIcon.x > frame.leftArc.number.x);
        Test.assert(rightIcon != null && rightIcon.kind == ICON_FOOTPRINT
            && rightIcon.x < frame.rightArc.number.x);
        return true;
    }

    (:test)
    function goalUpdatesEqualAFullComputation(logger as Test.Logger) as Boolean {
        var noGoal = CatalogSnapshots.normal();
        noGoal.stepsGoal = null;
        var all = [CatalogSnapshots.normal(), CatalogSnapshots.missing(),
            CatalogSnapshots.goal_reached(), CatalogSnapshots.widest(), noGoal] as Array<Snapshot>;
        for (var i = 0; i < all.size(); i++) {
            var from = CatalogSnapshots.normal();
            var to = all[i];
            from.hour = to.hour;
            from.minute = to.minute;
            from.day = to.day;
            from.month = to.month;
            from.weekday = to.weekday;
            from.weekdayName = to.weekdayName;
            from.second = to.second;
            from.hr = to.hr;
            from.hrZones = to.hrZones;
            assertUpdateEqualsCompute(from, to, CHANGE_MINUTE_DATA, "minute data, sample " + i);
            assertUpdateEqualsCompute(to, from, CHANGE_ALL, "all changes, sample " + i);
        }
        return true;
    }

    (:test)
    function poolUsesTheMappedMetricAndUnsupportedMetricsAppearMissing(logger as Test.Logger)
            as Boolean {
        var face = new FaceConfig("mint");
        var sample = CatalogSnapshots.normal();
        var present = FaceModel.compute(sample, FaceModel.resolve(face));
        Test.assertEqual("56", present.bbReadout.number.text);
        Test.assert(present.pool != null);

        var missing = FaceModel.compute(CatalogSnapshots.missing(), FaceModel.resolve(face));
        var unsupported = [METRIC_HEART_RATE, METRIC_STRESS, METRIC_STEPS,
            METRIC_INTENSITY_MINUTES] as Array<Metric>;
        for (var i = 0; i < unsupported.size(); i++) {
            face.setMetric(FIELD_POOL, unsupported[i]);
            var frame = FaceModel.compute(sample, FaceModel.resolve(face));
            Test.assert(FrameEquality.framePartEqual(PART_POOL, missing, frame));
            Test.assert(FrameEquality.framePartEqual(PART_WATERLINE, missing, frame));
            Test.assert(FrameEquality.framePartEqual(PART_BB_READOUT, missing, frame));
        }
        return true;
    }

    (:test)
    function capsuleChangesAtTheWarningBoundaries(logger as Test.Logger) as Boolean {
        var config = config("lavender");
        var theme = config.theme;
        var values = [14, 15, 24, 25] as Array<Number>;
        var ink = [theme.ink, theme.orange, theme.orange, theme.accent] as Array<Number>;
        var fills = [theme.red, theme.well, theme.well, null] as Array<Number?>;
        var outlines = [null, theme.orange, theme.orange, null] as Array<Number?>;
        var sample = CatalogSnapshots.normal();
        var frame = FaceModel.compute(sample, config);
        for (var i = 0; i < values.size(); i++) {
            sample.bb = values[i];
            FaceModel.update(frame, sample, config, CHANGE_MINUTE_DATA);
            var label = "BB " + values[i];
            var readout = frame.bbReadout;
            var fill = readout.capsuleFill;
            var outline = readout.capsuleOutline;
            Test.assertMessage(fills[i] == (fill == null ? null : fill.color), label + " fill");
            Test.assertMessage(outlines[i] == (outline == null ? null : outline.color), label + " outline");
            Test.assertEqualMessage(ink[i], readout.number.color, label + " number");
            Test.assertEqualMessage(ink[i], readout.bolt.color, label + " bolt");
        }
        return true;
    }

    (:test)
    function stressLeavesThePoolAndWaterlineAlone(logger as Test.Logger) as Boolean {
        var c = config("aqua");
        var samples = [CatalogSnapshots.normal(), CatalogSnapshots.warn_orange(),
            CatalogSnapshots.warn_red(), CatalogSnapshots.missing()] as Array<Snapshot>;
        var stresses = [null, 0, 50, 51, 75, 76, 100] as Array<Number?>;
        for (var i = 0; i < samples.size(); i++) {
            var sample = samples[i];
            var expected = FaceModel.compute(sample, c);
            var frame = FaceModel.compute(sample, c);
            for (var j = 0; j < stresses.size(); j++) {
                sample.stress = stresses[j];
                FaceModel.update(frame, sample, c, CHANGE_MINUTE_DATA);
                var label = "BB " + sample.bb + ", stress " + stresses[j];
                Test.assertMessage(FrameEquality.framePartEqual(PART_POOL, expected, frame), label);
                Test.assertMessage(FrameEquality.framePartEqual(PART_WATERLINE, expected, frame), label);
            }
        }
        return true;
    }

    (:test)
    function withoutASecondTheSecondsAreHiddenAndTheTimeStays(logger as Test.Logger) as Boolean {
        var c = config("mint");
        var awake = FrameEquality.clockSection(FaceModel.compute(CatalogSnapshots.normal(), c));
        var asleep = FrameEquality.clockSection(
            FaceModel.compute(CatalogSnapshots.normal_noseconds(), c));
        Test.assertEqual("none", record(asleep, "seconds"));
        Test.assertEqual(record(awake, "time"), record(asleep, "time"));
        Test.assertEqual(record(awake, "weekday"), record(asleep, "weekday"));
        Test.assertEqual(record(awake, "date"), record(asleep, "date"));
        // Falling asleep is a change of the second.
        var frame = FaceModel.compute(CatalogSnapshots.normal(), c);
        FaceModel.update(frame, CatalogSnapshots.normal_noseconds(), c, CHANGE_SECOND);
        Test.assertEqual("", frame.seconds.text);
        Test.assertEqual(record(awake, "time"), FrameEquality.text(frame.time));
        return true;
    }

    (:test)
    function onlyAClockChangeRecomputesTheAodFrame(logger as Test.Logger) as Boolean {
        var c = config("mint");
        var first = CatalogSnapshots.aod();
        var previous = FaceModel.computeAod(first, c);
        var others = [CHANGE_MINUTE_DATA, CHANGE_PER_SECOND, CHANGE_SECOND,
            CHANGE_MINUTE_DATA | CHANGE_PER_SECOND | CHANGE_SECOND] as Array<Number>;
        for (var i = 0; i < others.size(); i++) {
            Test.assert(FaceModel.updateAod(previous, CatalogSnapshots.aod_0808(), c, others[i])
                == previous);
        }
        var all = samples();
        for (var i = 0; i < all.size(); i++) {
            var updated = FaceModel.updateAod(previous, all[i], c, CHANGE_CLOCK);
            Test.assertEqualMessage(FrameEquality.describeAod(FaceModel.computeAod(all[i], c)),
                FrameEquality.describeAod(updated), "sample " + i);
        }
        return true;
    }

    // Always On has no seconds and no sensor value.
    (:test)
    function theAodFrameIgnoresTheSecondAndTheSensors(logger as Test.Logger) as Boolean {
        var c = config("mint");
        var expected = FrameEquality.describeAod(FaceModel.computeAod(CatalogSnapshots.aod(), c));
        var other = CatalogSnapshots.missing();
        Test.assertEqual(expected, FrameEquality.describeAod(FaceModel.computeAod(other, c)));
        return true;
    }

    (:test)
    function theDateIsDayAndMonthWithLeadingZeros(logger as Test.Logger) as Boolean {
        var s = CatalogSnapshots.normal();
        s.day = 5;
        s.month = 3;
        Test.assertEqual("05/03", FaceModel.compute(s, config("mint")).date.text);
        return true;
    }

    (:test)
    function aWeekdayNameIsFoldedToCapitals(logger as Test.Logger) as Boolean {
        // "Mié" (Spanish, Wednesday) and "Mi" + a combining acute + "e".
        var names = ["Thu", fromCodePoints([0x4D, 0x69, 0xE9]),
            fromCodePoints([0x4D, 0x69, 0x0301, 0x65])] as Array<String>;
        var expected = ["THU", "MIE", "MIE"] as Array<String>;
        for (var i = 0; i < names.size(); i++) {
            Test.assertEqual(expected[i],
                FaceModel.compute(withName(names[i], 4), config("mint")).weekday.text);
        }
        return true;
    }

    (:test)
    function vietnameseWeekdaysTakeTheirShortForms(logger as Test.Logger) as Boolean {
        for (var digit = 2; digit <= 7; digit++) {
            // "Thứ 2" ... "Thứ 7" as the watch returns them.
            var name = fromCodePoints([0x54, 0x68, 0x1EE9, 0x20, '0'.toNumber() + digit]);
            Test.assertEqual("T" + digit,
                FaceModel.compute(withName(name, digit), config("mint")).weekday.text);
        }
        // "Chủ nhật".
        var sunday = fromCodePoints([0x43, 0x68, 0x1EE7, 0x20, 0x6E, 0x68, 0x1EAD, 0x74]);
        Test.assertEqual("CN", FaceModel.compute(withName(sunday, 1), config("mint")).weekday.text);
        return true;
    }

    // A name that is missing or empty, cannot be folded (Cyrillic), holds a
    // character the Text font lacks (a space) or makes the group too wide
    // gives the English abbreviation of the weekday number.
    (:test)
    function otherNamesFallBackToEnglish(logger as Test.Logger) as Boolean {
        var names = [null, "", fromCodePoints([0x0427, 0x0442]), "Thu 8",
            "WEDNESDAYWEDNESDAY"] as Array<String?>;
        for (var i = 0; i < names.size(); i++) {
            Test.assertEqualMessage("THU",
                FaceModel.compute(withName(names[i], 5), config("mint")).weekday.text,
                "name " + i);
        }
        return true;
    }

    // Every weekday number has its English abbreviation, in Always On too.
    (:test)
    function theEnglishFallbackFollowsTheWeekdayNumber(logger as Test.Logger) as Boolean {
        var english = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"] as Array<String>;
        for (var weekday = 1; weekday <= 7; weekday++) {
            var s = withName(null, weekday);
            Test.assertEqual(english[weekday - 1],
                FaceModel.compute(s, config("mint")).weekday.text);
            Test.assertEqual(english[weekday - 1],
                FaceModel.computeAod(s, config("mint")).weekday.text);
        }
        return true;
    }

    // The face config holds the theme and the design's metric in every
    // field; resolving keeps both and falls back to Mint for an unknown
    // theme.
    (:test)
    function resolvingKeepsTheThemeAndTheFieldMetrics(logger as Test.Logger) as Boolean {
        var defaults = FaceConfigs.defaultConfig();
        Test.assertEqual("mint", defaults.themeName);
        var fields = [FIELD_LEFT_ARC, FIELD_RIGHT_ARC, FIELD_LEFT_BUBBLE, FIELD_RIGHT_BUBBLE,
            FIELD_POOL, FIELD_TOP_READOUT] as Array<Field>;
        var metrics = [METRIC_STEPS, METRIC_INTENSITY_MINUTES, METRIC_HEART_RATE, METRIC_STRESS,
            METRIC_BODY_BATTERY, METRIC_WATCH_BATTERY] as Array<Metric>;
        var resolved = FaceModel.resolve(defaults);
        for (var i = 0; i < fields.size(); i++) {
            Test.assertEqual(metrics[i], defaults.metricOf(fields[i]));
            Test.assertEqual(metrics[i], resolved.metricOf(fields[i]));
        }
        var remapped = new FaceConfig("volt");
        remapped.setMetric(FIELD_LEFT_BUBBLE, METRIC_STRESS);
        resolved = FaceModel.resolve(remapped);
        Test.assertEqual(METRIC_STRESS, resolved.metricOf(FIELD_LEFT_BUBBLE));
        Test.assertEqual(Themes.named("volt").accent, resolved.theme.accent);
        // A new config starts from the defaults again.
        Test.assertEqual(METRIC_HEART_RATE, new FaceConfig("volt").metricOf(FIELD_LEFT_BUBBLE));
        Test.assertEqual(Themes.named("mint").accent,
            FaceModel.resolve(new FaceConfig("unknown")).theme.accent);
        return true;
    }

    (:test)
    function bubbleContentFollowsTheMappedMetric(logger as Test.Logger) as Boolean {
        var config = FaceConfigs.defaultConfig();
        config.setMetric(FIELD_LEFT_BUBBLE, METRIC_STRESS);
        config.setMetric(FIELD_RIGHT_BUBBLE, METRIC_HEART_RATE);
        var snapshot = CatalogSnapshots.warn_red();
        var frame = FaceModel.compute(snapshot, FaceModel.resolve(config));
        Test.assertEqual(Layout.HR_CENTER_X, frame.leftBubble.moat.x);
        Test.assertEqual("80", frame.leftBubble.number.text);
        Test.assert(frame.leftBubble.fill != null && frame.leftBubble.track == null);
        Test.assertEqual(ICON_STRESS, frame.leftBubble.icon.kind);
        Test.assertEqual(Layout.STRESS_CENTER_X, frame.rightBubble.moat.x);
        Test.assertEqual("180", frame.rightBubble.number.text);
        Test.assertEqual(ICON_HEART, frame.rightBubble.icon.kind);
        return true;
    }

    (:test)
    function unsupportedReadoutMappingsShowTheFieldsMissingState(logger as Test.Logger) as Boolean {
        var face = FaceConfigs.defaultConfig();
        face.setMetric(FIELD_TOP_READOUT, METRIC_HEART_RATE);
        face.setMetric(FIELD_LEFT_BUBBLE, METRIC_STEPS);
        var config = FaceModel.resolve(face);
        var frame = FaceModel.compute(CatalogSnapshots.normal(), config);
        Test.assertEqual("--", frame.leftBubble.number.text);
        Test.assertEqual(0, frame.leftBubble.sweep);
        Test.assertEqual(config.theme.gray, frame.leftBubble.icon.color);
        Test.assertEqual(2, frame.topReadout.dashes.size());
        Test.assert(frame.topReadout.fill == null);
        var plan = FaceModel.readPlan(config, false);
        Test.assert(!plan.readBattery);
        Test.assertEqual(0, plan.everySecond.size());
        return true;
    }
}

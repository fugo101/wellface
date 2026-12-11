import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

module V1 {
// Text fits its box on every screen size (M10), at the widest expected
// values: the time and seconds in the time band, the date in its pill, the
// numbers in each round field's ring, the bottom field's group in its pill;
// and the fit cascades choose the first layout that fits. Widths come from
// FontCatalog, places from Layout and FaceModel, never from one size's
// numbers, so a size whose generated layout or fonts break one fails here
// with the text, its value and the limit.
(:test)
module TextFitPropertyTest {
    const MINUTES_PER_DAY = 24 * 60;

    // The weekday names as the watch returns them in English (FORMAT_MEDIUM),
    // indexed by the weekday number - 1 (1 = Sunday).
    const ENGLISH_NAMES = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"] as Array<String>;

    // ---- Inputs ----

    // The text's width in the font: the sum of its glyphs' advances, every
    // glyph asserted to be there (the oracle's own sum, not FaceModel's).
    function widthOf(text as String, font as FontEntry) as Number {
        var chars = text.toCharArray();
        var total = 0;
        for (var i = 0; i < chars.size(); i++) {
            var w = font.widths[chars[i]];
            Test.assertMessage(w != null, "U+" + chars[i].toNumber().format("%04X")
                + " is not in " + font.name);
            total += w as Number;
        }
        return total;
    }

    // Of `count` numbers from `first`, the one whose two digits are widest
    // in the date font.
    function widestTwoDigits(first as Number, count as Number) as Number {
        var font = FontCatalog.entry(FONT_DATE);
        var best = first;
        for (var n = first; n < first + count; n++) {
            if (widthOf(n.format("%02d"), font) > widthOf(best.format("%02d"), font)) {
                best = n;
            }
        }
        return best;
    }

    // The widest (or the narrowest) letter A-Z in the date font.
    function letter(widest as Boolean) as String {
        var font = FontCatalog.entry(FONT_DATE);
        var best = 'A';
        for (var c = 'A'; c <= 'Z'; c++) {
            var w = widthOf(c.toString(), font);
            var b = widthOf(best.toString(), font);
            if (widest ? w > b : w < b) {
                best = c;
            }
        }
        return best.toString();
    }

    // The widest date the English fallback can show (no name from the
    // watch): the widest abbreviation, day and month in the date font.
    function widestEnglishDate(hour as Number, minute as Number) as Snapshot {
        var font = FontCatalog.entry(FONT_DATE);
        var s = new Snapshot(hour, minute);
        var names = FaceModel.ENGLISH_WEEKDAYS;
        for (var i = 1; i < names.size(); i++) {
            if (widthOf(names[i], font) > widthOf(names[s.weekdayNumber - 1], font)) {
                s.weekdayNumber = i + 1;
            }
        }
        s.day = widestTwoDigits(1, 31);
        s.month = widestTwoDigits(1, 12);
        return s;
    }

    // The widest date that keeps its name: the widest day and month, and
    // the widest letter repeated as often as the pill allows.
    function widestKeptDate(hour as Number, minute as Number) as Snapshot {
        var s = widestEnglishDate(hour, minute);
        var wide = letter(true);
        var name = wide;
        for (var k = 0; k < 100; k++) {
            s.weekdayName = name + wide;
            if (!FaceModel.dateParts(s)[FaceModel.DATE_WEEKDAY].equals(name + wide)) {
                break;
            }
            name += wide;
        }
        s.weekdayName = name;
        Test.assertMessage(FaceModel.dateParts(s)[FaceModel.DATE_WEEKDAY].equals(name),
            "the name \"" + name + "\" is not kept");
        return s;
    }

    // The frame at minute `minute` of the day: computed for the first, then
    // moved on by a clock change, as the face does every minute.
    function clockFrame(frame as Frame?, minute as Number, config as ResolvedFaceConfig)
            as Frame {
        var s = new Snapshot(minute / 60, minute % 60);
        return frame == null ? FaceModel.compute(s, config)
            : FaceModel.update(frame, s, config, CHANGE_CLOCK);
    }

    // ---- The time and the seconds ----

    // Fails unless the text box lies in the time band and ends at or above
    // the date pill's top.
    function assertInTheBand(box as RoundedRect, band as RoundedRect, what as String) as Void {
        TestGeometry.assertBoxInside(box, band, what);
        var bottom = box.y + box.height;
        Test.assertMessage(bottom <= $.Layout.DATE_PILL_Y, what + ": its baseline " + bottom
            + " is below DATE_PILL_Y " + $.Layout.DATE_PILL_Y);
    }

    // Every time of the day V1_TIME_WIDTH wide and inside the band, and every
    // second inside it at its fixed place (the minutes and the seconds
    // loop apart: together they would be a day of seconds).
    (:test)
    function timeAndSecondsFitTheTimeBand(logger as Test.Logger) as Boolean {
        var config = TestConfigs.mintDefault();
        var band = FaceModel.staticLayer(config).timeBand;
        var timeFont = FontCatalog.entry(FONT_V1_TIME);
        var frame = null;
        for (var m = 0; m < MINUTES_PER_DAY; m++) {
            frame = clockFrame(frame, m, config);
            Test.assertMessage(frame.timeWidth == $.Layout.V1_TIME_WIDTH, "time " + frame.time
                + " is " + frame.timeWidth + " px wide, not V1_TIME_WIDTH " + $.Layout.V1_TIME_WIDTH);
            assertInTheBand(TestGeometry.textBox(frame.timeX, frame.timeY, frame.timeWidth,
                timeFont), band, "time " + frame.time);
        }
        var secondsFont = FontCatalog.entry(FaceModel.SECONDS_FONT);
        for (var second = 0; second < FaceModel.SECONDS.size(); second++) {
            var s = new Snapshot(8, 42);
            s.second = second;
            frame = FaceModel.update(frame, s, config, CHANGE_SECOND);
            assertInTheBand(TestGeometry.textBox(frame.secondsX, frame.secondsY,
                widthOf(frame.seconds, secondsFont), secondsFont), band,
                "seconds " + frame.seconds);
        }
        return true;
    }

    // The seconds start exactly SECONDS_GAP px after the minutes' right
    // edge, at every time of the day.
    (:test)
    function secondsStartSecondsGapAfterTheMinutes(logger as Test.Logger) as Boolean {
        var config = TestConfigs.mintDefault();
        var frame = null;
        for (var m = 0; m < MINUTES_PER_DAY; m++) {
            frame = clockFrame(frame, m, config);
            var expected = frame.timeX + frame.timeWidth + $.Layout.SECONDS_GAP;
            Test.assertMessage(frame.secondsX == expected, "at " + frame.time
                + " the seconds start at x " + frame.secondsX + ", not the minutes' right edge "
                + (frame.timeX + frame.timeWidth) + " + SECONDS_GAP " + $.Layout.SECONDS_GAP);
        }
        return true;
    }

    // ---- The date ----

    // Fails unless the pill's width is within its limits and the date's
    // box lies in the pill, and in Always On in the outline's inner edge.
    function assertDateFits(s as Snapshot, config as ResolvedFaceConfig) as Void {
        var font = FontCatalog.entry(FONT_DATE);
        var frame = FaceModel.compute(s, config);
        var what = "date \"" + frame.date + "\"";
        var width = frame.datePill.width;
        Test.assertMessage(width >= $.Layout.DATE_PILL_MIN_WIDTH
            && width <= $.Layout.DATE_PILL_MAX_WIDTH, what + ": its pill is " + width
            + " px wide, not within DATE_PILL_MIN_WIDTH " + $.Layout.DATE_PILL_MIN_WIDTH
            + " to DATE_PILL_MAX_WIDTH " + $.Layout.DATE_PILL_MAX_WIDTH);
        TestGeometry.assertBoxInside(TestGeometry.textBox(frame.dateX, frame.dateY,
            frame.dateWidth, font), frame.datePill, what);
        var aod = FaceModel.computeAod(s, config);
        TestGeometry.assertBoxInside(TestGeometry.textBox(aod.dateX, aod.dateY,
            FaceModel.dateTextWidth(aod.date), font), aod.datePillInner, "Always On " + what);
    }

    // Every English weekday with the widest day and month, and the widest
    // date that keeps its name.
    (:test)
    function theWidestDateFitsItsPill(logger as Test.Logger) as Boolean {
        var config = TestConfigs.mintDefault();
        for (var weekday = 1; weekday <= ENGLISH_NAMES.size(); weekday++) {
            var s = widestEnglishDate(8, 42);
            s.weekdayNumber = weekday;
            s.weekdayName = ENGLISH_NAMES[weekday - 1];
            assertDateFits(s, config);
        }
        assertDateFits(widestKeptDate(8, 42), config);
        return true;
    }

    // The watch's name is kept exactly when its pill, max(DATE_PILL_MIN_WIDTH,
    // text width less the last letter spacing + 2 x DATE_PILL_PAD), fits
    // DATE_PILL_MAX_WIDTH; otherwise the English abbreviation is shown. The
    // names repeat the widest and the narrowest letter 1 to 20 times.
    (:test)
    function theDateKeepsANameExactlyWhileItFits(logger as Test.Logger) as Boolean {
        var config = TestConfigs.mintDefault();
        var font = FontCatalog.entry(FONT_DATE);
        var letters = [letter(true), letter(false)] as Array<String>;
        var kept = 0;
        var fellBack = 0;
        for (var l = 0; l < letters.size(); l++) {
            var name = "";
            for (var k = 1; k <= 20; k++) {
                name += letters[l];
                var s = widestEnglishDate(8, 42);
                s.weekdayName = name;
                var text = name + " " + s.day.format("%02d") + "/" + s.month.format("%02d");
                var pill = widthOf(text, font) - font.letterSpacing + 2 * $.Layout.DATE_PILL_PAD;
                pill = pill > $.Layout.DATE_PILL_MIN_WIDTH ? pill : $.Layout.DATE_PILL_MIN_WIDTH;
                var frame = FaceModel.compute(s, config);
                var what = "name \"" + name + "\" (pill " + pill + " against DATE_PILL_MAX_WIDTH "
                    + $.Layout.DATE_PILL_MAX_WIDTH + ")";
                if (pill <= $.Layout.DATE_PILL_MAX_WIDTH) {
                    kept++;
                    Test.assertMessage(frame.weekday.equals(name) && frame.datePill.width == pill,
                        what + " shows \"" + frame.weekday + "\" in a pill "
                        + frame.datePill.width + " px wide");
                } else {
                    fellBack++;
                    var english = FaceModel.ENGLISH_WEEKDAYS[s.weekdayNumber - 1];
                    Test.assertMessage(frame.weekday.equals(english),
                        what + " shows \"" + frame.weekday + "\", not \"" + english + "\"");
                }
                Test.assertMessage(frame.datePill.width <= $.Layout.DATE_PILL_MAX_WIDTH,
                    what + ": the pill is " + frame.datePill.width + " px wide");
            }
        }
        // Both outcomes were seen (the test's own check).
        Test.assertMessage(kept > 0 && fellBack > 0,
            "names kept " + kept + ", fallen back " + fellBack);
        return true;
    }

    // ---- The round fields ----

    // The largest value a round field is tested with: the same ranges as
    // GlyphCoverageTest (stress and Body Battery 100, heart rate 250).
    function maxValue(metric as Metric) as Number {
        return metric == METRIC_HEART_RATE ? 250 : 100;
    }

    // Fails unless the number fits inside the ring's inner edge (radius
    // rIn): no wider than the chord through its caps' middle, centered on
    // the field, its caps below the icon's box and its baseline inside rIn;
    // and its box's four corners within the ring's outer edge (the design's
    // own baseline corners already reach into the ring band, so the outer
    // edge is the bound there). On the master layout the tightest case is
    // the design's own: "200" in the center field, 93 px against a 93.2 px
    // chord.
    function assertNumberFits(field as RoundField, content as FieldFrame, what as String)
            as Void {
        var font = FontCatalog.entry(content.numberFont);
        var rIn = field.ringRadius - field.ringPen / 2.0d;
        var baseline = content.numberY + font.base;
        var capTop = baseline - font.capHeight;
        var dy = (baseline - font.capHeight / 2.0d - field.y).abs();
        var chord = dy < rIn ? 2 * Math.sqrt(rIn * rIn - dy * dy).toDouble() : 0.0d;
        what = what + " \"" + content.number + "\"";
        Test.assertMessage(content.numberWidth <= chord + TestGeometry.EPSILON,
            what + " is " + content.numberWidth + " px wide, wider than the ring's chord "
            + chord.format("%.3f") + " (inner radius " + rIn.format("%.1f") + ", "
            + dy.format("%.1f") + " below the center)");
        var x = field.x - content.numberWidth / 2;
        Test.assertMessage(content.numberX == x,
            what + " starts at x " + content.numberX + ", not centered at " + x);
        var iconBottom = content.iconY + $.Layout.ICON_SIZE;
        Test.assertMessage(capTop >= iconBottom,
            what + ": its caps start at y " + capTop + ", above the icon's bottom " + iconBottom);
        Test.assertMessage(baseline <= field.y + rIn + TestGeometry.EPSILON,
            what + ": its baseline " + baseline + " is below the ring's inner edge "
            + (field.y + rIn).format("%.1f"));
        var rOut = field.ringRadius + field.ringPen / 2.0d;
        var box = TestGeometry.textBox(content.numberX, content.numberY, content.numberWidth,
            font);
        var xs = [box.x, box.x + box.width] as Array<Number>;
        var ys = [box.y, box.y + box.height] as Array<Number>;
        for (var i = 0; i < xs.size(); i++) {
            for (var j = 0; j < ys.size(); j++) {
                var offsetX = (xs[i] - field.x).toDouble();
                var offsetY = (ys[j] - field.y).toDouble();
                var r = Math.sqrt(offsetX * offsetX + offsetY * offsetY).toDouble();
                Test.assertMessage(r <= rOut + TestGeometry.EPSILON,
                    what + ": its box's corner (" + xs[i] + ", " + ys[j] + ") is "
                    + r.format("%.1f") + " from the field's center, past the ring's outer edge "
                    + rOut.format("%.1f"));
            }
        }
    }

    // Each round field with each metric it accepts, missing and from 0 up
    // to the metric's largest value.
    (:test)
    function roundFieldNumbersFitInsideTheirRing(logger as Test.Logger) as Boolean {
        var theme = Themes.mint();
        var round = Layout.ROUND_FIELDS;
        for (var f = 0; f < round.size(); f++) {
            var field = Layout.roundField(round[f]);
            var metrics = FaceModel.acceptedMetrics(round[f]);
            for (var m = 0; m < metrics.size(); m++) {
                var metric = metrics[m];
                for (var v = -1; v <= maxValue(metric); v++) {
                    var s = new Snapshot(8, 42);
                    s.heartRateZones = [1, 1, 1, 1, 1] as Array<Number>;
                    s.setValue(metric, v < 0 ? null : v);
                    assertNumberFits(field, FaceModel.roundField(field, metric, s, theme),
                        "field " + round[f] + ", metric " + metric);
                }
            }
        }
        return true;
    }

    // ---- The bottom field ----

    // The steps and goals the bottom field is tested with: missing and
    // GlyphCoverageTest's values (0 included).
    function bottomValues() as Array<Number?> {
        var values = [null] as Array<Number?>;
        var steps = GlyphCoverageTest.stepValues();
        for (var i = 0; i < steps.size(); i++) {
            values.add(steps[i]);
        }
        return values;
    }

    // Fails unless [left, right] lies within the centered group's bounds.
    function assertInTheGroup(left as Number, right as Number, what as String) as Void {
        Test.assertMessage(
            left >= $.Layout.BOTTOM_GROUP_LEFT && right <= $.Layout.BOTTOM_GROUP_RIGHT,
            what + " spans x " + left + " to " + right + ", not within BOTTOM_GROUP_LEFT "
            + $.Layout.BOTTOM_GROUP_LEFT + " to BOTTOM_GROUP_RIGHT " + $.Layout.BOTTOM_GROUP_RIGHT);
    }

    // Every box inside the pill, and the group at its anchors or within its
    // centered bounds.
    (:test)
    function bottomFieldTextFitsItsPill(logger as Test.Logger) as Boolean {
        var theme = Themes.mint();
        var icons = FontCatalog.entry(FONT_ICONS);
        var goalFont = FontCatalog.entry(FONT_GOAL);
        var values = bottomValues();
        for (var g = 0; g < values.size(); g++) {
            for (var v = 0; v < values.size(); v++) {
                var value = values[v];
                var goal = values[g];
                var c = FaceModel.bottomField(METRIC_STEPS, value, goal, theme);
                var what = "steps " + value + " of " + goal + ":";
                var pill = c.pill;
                var hasIcon = c.icon.length() > 0;
                var hasGoal = c.goal.length() > 0;
                var goalWidth = widthOf(c.goal, goalFont);
                if (hasIcon) {
                    TestGeometry.assertBoxInside(TestGeometry.textBox(c.iconX, c.iconY,
                        widthOf(c.icon, icons), icons), pill, what + " the icon");
                }
                TestGeometry.assertBoxInside(TestGeometry.textBox(c.numberX, c.numberY,
                    c.numberWidth, FontCatalog.entry(c.numberFont)), pill,
                    what + " the number \"" + c.number + "\"");
                if (hasGoal) {
                    TestGeometry.assertBoxInside(TestGeometry.textBox(c.goalX, c.goalY,
                        goalWidth, goalFont), pill, what + " the goal \"" + c.goal + "\"");
                }
                var numberRight = c.numberX + c.numberWidth;
                if (FaceModel.goalReached(value, goal)) {
                    assertInTheGroup(c.iconX, numberRight, what + " the reached group");
                } else if (hasIcon) {
                    Test.assertMessage(c.numberX >= $.Layout.BOTTOM_NUMBER_MIN_LEFT,
                        what + " the number starts at x " + c.numberX
                        + ", before BOTTOM_NUMBER_MIN_LEFT " + $.Layout.BOTTOM_NUMBER_MIN_LEFT);
                    Test.assertMessage(numberRight == $.Layout.BOTTOM_NUMBER_RIGHT,
                        what + " the number ends at x " + numberRight
                        + ", not BOTTOM_NUMBER_RIGHT " + $.Layout.BOTTOM_NUMBER_RIGHT);
                    if (hasGoal) {
                        Test.assertMessage(c.goalX == $.Layout.BOTTOM_GOAL_LEFT,
                            what + " the goal starts at x " + c.goalX
                            + ", not BOTTOM_GOAL_LEFT " + $.Layout.BOTTOM_GOAL_LEFT);
                        Test.assertMessage(c.goalX + goalWidth <= $.Layout.BOTTOM_GOAL_MAX_RIGHT,
                            what + " the goal ends at x " + (c.goalX + goalWidth)
                            + ", after BOTTOM_GOAL_MAX_RIGHT " + $.Layout.BOTTOM_GOAL_MAX_RIGHT);
                    }
                } else {
                    assertInTheGroup(c.numberX, hasGoal ? c.goalX + goalWidth : numberRight,
                        what + " the centered group");
                }
            }
        }
        return true;
    }

    // Goal reached: the 22 px number if the icon, gap and number fit the
    // group's width, else the 18 px one. Goal not reached: anchored at
    // 22 px, else anchored at 18 px, else the icon hidden with the goal,
    // else the goal dropped too. The oracle measures with FontCatalog.
    (:test)
    function bottomFieldCascadeChoosesTheFirstLayoutThatFits(logger as Test.Logger)
            as Boolean {
        var theme = Themes.mint();
        var small = FontCatalog.entry(FONT_NUMBER_SMALL);
        var xsmall = FontCatalog.entry(FONT_NUMBER_XSMALL);
        var goalFont = FontCatalog.entry(FONT_GOAL);
        var room = $.Layout.BOTTOM_GROUP_RIGHT - $.Layout.BOTTOM_GROUP_LEFT;
        var values = bottomValues();
        for (var g = 0; g < values.size(); g++) {
            for (var v = 0; v < values.size(); v++) {
                var value = values[v];
                var goal = values[g];
                var number = value != null ? Metrics.format(METRIC_STEPS, value) : "--";
                var goalText = goal != null && goal > 0
                    ? "/ " + Metrics.format(METRIC_STEPS, goal) : "";
                var goalWidth = widthOf(goalText, goalFont);
                var font = FONT_NUMBER_XSMALL;
                var icon = true;
                var showGoal = false;
                if (value != null && goal != null && goal > 0 && value >= goal) {
                    if ($.Layout.ICON_SIZE + $.Layout.BOTTOM_REACHED_GAP + widthOf(number, small)
                            <= room) {
                        font = FONT_NUMBER_SMALL;
                    }
                } else {
                    var goalFits = goalText.length() == 0
                        || $.Layout.BOTTOM_GOAL_LEFT + goalWidth <= $.Layout.BOTTOM_GOAL_MAX_RIGHT;
                    showGoal = goalText.length() > 0;
                    if (goalFits && $.Layout.BOTTOM_NUMBER_RIGHT - widthOf(number, small)
                            >= $.Layout.BOTTOM_NUMBER_MIN_LEFT) {
                        font = FONT_NUMBER_SMALL;
                    } else if (!(goalFits && $.Layout.BOTTOM_NUMBER_RIGHT
                            - widthOf(number, xsmall) >= $.Layout.BOTTOM_NUMBER_MIN_LEFT)) {
                        icon = false;
                        showGoal = showGoal && widthOf(number, xsmall) + $.Layout.BOTTOM_GOAL_LEFT
                            - $.Layout.BOTTOM_NUMBER_RIGHT + goalWidth <= room;
                    }
                }
                var c = FaceModel.bottomField(METRIC_STEPS, value, goal, theme);
                if (c.numberFont != font || (c.icon.length() > 0) != icon
                        || (c.goal.length() > 0) != showGoal) {
                    Test.assertMessage(false, "steps " + value + " of " + goal
                        + ": expected the " + FontCatalog.entry(font).name + " number, "
                        + (icon ? "the icon" : "no icon") + " and "
                        + (showGoal ? "the goal" : "no goal") + "; got the "
                        + FontCatalog.entry(c.numberFont).name + " number, "
                        + (c.icon.length() > 0 ? "the icon" : "no icon") + " and goal \""
                        + c.goal + "\"");
                }
            }
        }
        return true;
    }
}
}

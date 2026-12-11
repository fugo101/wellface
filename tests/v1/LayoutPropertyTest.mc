import Toybox.Lang;
import Toybox.Test;

module V1 {
// Layout properties that hold on every screen size (M10): every drawn shape
// stays on the screen and, except the bezel ticks and the edge mask, inside
// the background disc; the wells with their rims do not overlap, nor do
// the long-press targets; the font cells are the layout's. The geometry
// comes from Layout, FontCatalog and FaceModel, never from one size's
// numbers, so a size whose generated layout breaks one fails here with the
// shape, its value and the limit.
(:test)
module LayoutPropertyTest {
    // ---- Inputs ----

    // Every value missing; values 1, 99 and 100 with every zone lit, the
    // battery full and the goal reached; the widest English date and the
    // widest date that keeps its name. All at 08:42:00.
    function snapshots() as Array<Snapshot> {
        var all = [new Snapshot(8, 42)] as Array<Snapshot>;
        var values = [1, 99, 100] as Array<Number>;
        for (var v = 0; v < values.size(); v++) {
            var s = new Snapshot(8, 42);
            s.battery = 100;
            s.heartRateZones = [1, 1, 1, 1, 1] as Array<Number>;
            for (var m = 0; m < Metrics.ALL.size(); m++) {
                var metric = Metrics.ALL[m];
                s.setValue(metric, values[v]);
                if (Metrics.isGoalMetric(metric)) {
                    s.setGoal(metric, values[v]);
                }
            }
            all.add(s);
        }
        all.add(TextFitPropertyTest.widestEnglishDate(8, 42));
        all.add(TextFitPropertyTest.widestKeptDate(8, 42));
        return all;
    }

    // ---- Inside the screen and the disc ----

    // The static layer's shapes in [0, W] x [0, H]; all but the edge mask
    // and the bezel ticks within V1_DISC_RADIUS; the edge mask, a ring over
    // the disc's edge, within W / 2.
    (:test)
    function everyStaticShapeLiesInsideTheScreenAndTheDisc(logger as Test.Logger)
            as Boolean {
        var configs = TestConfigs.accepted();
        for (var c = 0; c < configs.size(); c++) {
            var layer = FaceModel.staticLayer(configs[c]);
            var what = "config " + c + ": static";
            var shapes = new TestGeometry.Shapes();
            shapes.add("timeBandRim", layer.timeBandRim);
            shapes.add("timeBandWell", layer.timeBandWell);
            shapes.add("timeBand", layer.timeBand);
            shapes.add("bottomFieldRim", layer.bottomFieldRim);
            shapes.add("batteryWell", layer.batteryWell);
            shapes.addAll("batteryCaps", layer.batteryCaps);
            shapes.addAll("batteryTrack", layer.batteryTrack);
            shapes.addAll("fieldRims", layer.fieldRims);
            shapes.addAll("fieldWells", layer.fieldWells);
            shapes.addAll("fieldTracks", layer.fieldTracks);
            shapes.addAll("fieldTrackCaps", layer.fieldTrackCaps);
            TestGeometry.assertWithin(shapes, $.Layout.V1_DISC_RADIUS, "V1_DISC_RADIUS", what);
            var edge = new TestGeometry.Shapes();
            edge.add("edgeMask", layer.edgeMask);
            TestGeometry.assertWithin(edge, $.Layout.SCREEN_WIDTH / 2.0d, "W / 2", what);
            shapes.add("edgeMask", layer.edgeMask);
            shapes.addAll("bezelTicks", layer.bezelTicks);
            TestGeometry.assertOnTheScreen(shapes, what);
        }
        return true;
    }

    // A round field's drawn shapes and text boxes.
    function addField(shapes as TestGeometry.Shapes, name as String, field as FieldFrame)
            as Void {
        shapes.addAll(name + " arcs", field.arcs);
        shapes.addAll(name + " caps", field.caps);
        var dot = field.dot;
        if (dot != null) {
            shapes.add(name + " dot", dot);
        }
        shapes.add(name + " icon", TestGeometry.textBox(field.iconX, field.iconY,
            FaceModel.textWidth(field.icon, FontCatalog.entry(FONT_ICONS)),
            FontCatalog.entry(FONT_ICONS)));
        shapes.add(name + " number \"" + field.number + "\"", TestGeometry.textBox(
            field.numberX, field.numberY, field.numberWidth, FontCatalog.entry(field.numberFont)));
    }

    // Every shape and text box of the frame lies within V1_DISC_RADIUS (and so
    // on the screen): each field's arcs, caps and dot, the lit battery
    // segments, the date pill, the bottom field's pill; the time, seconds,
    // date, icons, numbers and goal.
    (:test)
    function everyFrameShapeLiesInsideTheDisc(logger as Test.Logger) as Boolean {
        var configs = TestConfigs.accepted();
        var snapshots = snapshots();
        var timeFont = FontCatalog.entry(FONT_V1_TIME);
        var dateFont = FontCatalog.entry(FONT_DATE);
        for (var c = 0; c < configs.size(); c++) {
            for (var s = 0; s < snapshots.size(); s++) {
                var frame = FaceModel.compute(snapshots[s], configs[c]);
                var shapes = new TestGeometry.Shapes();
                addField(shapes, "leftField", frame.leftField);
                addField(shapes, "centerField", frame.centerField);
                addField(shapes, "rightField", frame.rightField);
                shapes.addAll("batteryLit", frame.batteryLit);
                shapes.add("datePill", frame.datePill);
                shapes.add("time", TestGeometry.textBox(frame.timeX, frame.timeY,
                    frame.timeWidth, timeFont));
                shapes.add("seconds", TestGeometry.textBox(frame.secondsX, frame.secondsY,
                    FaceModel.textWidth(frame.seconds, FontCatalog.entry(FaceModel.SECONDS_FONT)),
                    FontCatalog.entry(FaceModel.SECONDS_FONT)));
                shapes.add("date \"" + frame.date + "\"", TestGeometry.textBox(frame.dateX,
                    frame.dateY, frame.dateWidth, dateFont));
                var bottom = frame.bottomField;
                shapes.add("bottomField pill", bottom.pill);
                if (bottom.icon.length() > 0) {
                    var icons = FontCatalog.entry(FONT_ICONS);
                    shapes.add("bottomField icon", TestGeometry.textBox(bottom.iconX,
                        bottom.iconY, FaceModel.textWidth(bottom.icon, icons), icons));
                }
                shapes.add("bottomField number \"" + bottom.number + "\"",
                    TestGeometry.textBox(bottom.numberX, bottom.numberY, bottom.numberWidth,
                        FontCatalog.entry(bottom.numberFont)));
                if (bottom.goal.length() > 0) {
                    var goalFont = FontCatalog.entry(FONT_GOAL);
                    shapes.add("bottomField goal \"" + bottom.goal + "\"",
                        TestGeometry.textBox(bottom.goalX, bottom.goalY,
                            FaceModel.textWidth(bottom.goal, goalFont), goalFont));
                }
                TestGeometry.assertWithin(shapes, $.Layout.V1_DISC_RADIUS, "V1_DISC_RADIUS",
                    "config " + c + ", snapshot " + s + ":");
            }
        }
        return true;
    }

    // The Always On frame at every burn-in offset, with the widest dates:
    // the pill, its inner edge, the time and the date within V1_DISC_RADIUS.
    (:test)
    function everyAodShapeLiesInsideTheDisc(logger as Test.Logger) as Boolean {
        var config = TestConfigs.mintDefault();
        var timeFont = FontCatalog.entry(FONT_V1_TIME);
        var dateFont = FontCatalog.entry(FONT_DATE);
        for (var minute = 0; minute < $.Layout.V1_AOD_OFFSETS.size(); minute++) {
            var dates = [TextFitPropertyTest.widestEnglishDate(8, minute),
                TextFitPropertyTest.widestKeptDate(8, minute)] as Array<Snapshot>;
            for (var d = 0; d < dates.size(); d++) {
                var aod = FaceModel.computeAod(dates[d], config);
                var shapes = new TestGeometry.Shapes();
                shapes.add("datePill", aod.datePill);
                shapes.add("datePillInner", aod.datePillInner);
                shapes.add("time", TestGeometry.textBox(aod.timeX, aod.timeY,
                    FaceModel.textWidth(aod.time, timeFont), timeFont));
                shapes.add("date \"" + aod.date + "\"", TestGeometry.textBox(aod.dateX,
                    aod.dateY, FaceModel.dateTextWidth(aod.date), dateFont));
                TestGeometry.assertWithin(shapes, $.Layout.V1_DISC_RADIUS, "V1_DISC_RADIUS",
                    "AOD minute " + minute + ":");
            }
        }
        return true;
    }

    // ---- The bezel ring ----

    // Fails unless both ends lie within W / 2 + 1 of the center and every
    // stroke corner on the screen. By design the ticks reach the screen's
    // edge: tick 1's outer end and the flat ends of the quarter ticks lie
    // a little past W / 2.
    function assertTick(line as Line, what as String) as Void {
        var limit = $.Layout.SCREEN_WIDTH / 2.0d + 1;
        var ends = [[line.x1, line.y1], [line.x2, line.y2]] as Array<[Number, Number]>;
        for (var i = 0; i < ends.size(); i++) {
            var r = TestGeometry.fromCenter(ends[i][0], ends[i][1]);
            Test.assertMessage(r <= limit + TestGeometry.EPSILON,
                what + " end (" + ends[i][0] + ", " + ends[i][1] + ") at r " + r.format("%.3f")
                + " > W / 2 + 1 = " + limit);
        }
        var shapes = new TestGeometry.Shapes();
        shapes.add(what, line);
        TestGeometry.assertOnTheScreen(shapes, "bezel");
    }

    // The unlit ticks, and the lit ticks and the lead tick for every count
    // n = 1..BEZEL_TICKS (values 1..BEZEL_TICKS of a goal of BEZEL_TICKS + 1
    // give n = value), then the goal reached.
    (:test)
    function bezelTickEndsReachAtMostOnePixelPastTheEdge(logger as Test.Logger) as Boolean {
        var config = TestConfigs.mintDefault();
        var unlit = FaceModel.staticLayer(config).bezelTicks;
        Test.assertMessage(unlit.size() == $.Layout.BEZEL_TICKS,
            "" + unlit.size() + " unlit ticks, not BEZEL_TICKS " + $.Layout.BEZEL_TICKS);
        for (var i = 0; i < unlit.size(); i++) {
            assertTick(unlit[i], "unlit tick " + i);
        }
        var metric = config.metricOf(FIELD_BEZEL_RING);
        var goal = $.Layout.BEZEL_TICKS + 1;
        var snapshot = new Snapshot(8, 42);
        snapshot.setGoal(metric, goal);
        snapshot.setValue(metric, 0);
        var frame = FaceModel.compute(snapshot, config);
        for (var n = 1; n <= $.Layout.BEZEL_TICKS; n++) {
            snapshot.setValue(metric, n);
            frame = FaceModel.update(frame, snapshot, config, CHANGE_MINUTE_DATA);
            Test.assertMessage(frame.bezelLit.size() == n - 1,
                "" + frame.bezelLit.size() + " comet ticks at n " + n + ", not " + (n - 1));
            var lead = frame.bezelLead;
            Test.assertMessage(lead != null, "no lead tick at n " + n);
            assertTick(lead as Line, "lead tick at n " + n);
            for (var i = 0; i < frame.bezelLit.size(); i++) {
                assertTick(frame.bezelLit[i], "lit tick " + i + " at n " + n);
            }
        }
        snapshot.setValue(metric, goal);
        frame = FaceModel.update(frame, snapshot, config, CHANGE_MINUTE_DATA);
        Test.assertMessage(frame.bezelLit.size() == $.Layout.BEZEL_TICKS && frame.bezelLead == null,
            "" + frame.bezelLit.size() + " lit ticks with the goal reached, not BEZEL_TICKS "
            + $.Layout.BEZEL_TICKS);
        for (var i = 0; i < frame.bezelLit.size(); i++) {
            assertTick(frame.bezelLit[i], "lit tick " + i + " with the goal reached");
        }
        return true;
    }

    // ---- No overlaps ----

    // Fails unless every pair of shapes but the `skip` pairs is apart.
    function assertApart(shapes as TestGeometry.Shapes, skip as Array<[Number, Number]>,
            what as String) as Void {
        for (var i = 0; i < shapes.items.size(); i++) {
            for (var j = i + 1; j < shapes.items.size(); j++) {
                var skipped = false;
                for (var k = 0; k < skip.size(); k++) {
                    skipped = skipped || (skip[k][0] == i && skip[k][1] == j);
                }
                if (skipped) {
                    continue;
                }
                var g = TestGeometry.gap(shapes.items[i], shapes.items[j]);
                Test.assertMessage(g > 0, what + " " + shapes.names[i] + " and "
                    + shapes.names[j] + " are " + g.format("%.3f") + " px apart, not > 0");
            }
        }
    }

    // The time band, the round fields and the bottom pill, each with its
    // rim, and the battery well with its round caps. The date pill overlaps
    // the time band by design.
    (:test)
    function wellsWithTheirRimsDoNotOverlap(logger as Test.Logger) as Boolean {
        var layer = FaceModel.staticLayer(TestConfigs.mintDefault());
        var shapes = new TestGeometry.Shapes();
        shapes.add("timeBandRim", layer.timeBandRim);
        shapes.addAll("fieldRims", layer.fieldRims);
        shapes.add("bottomFieldRim", layer.bottomFieldRim);
        var well = shapes.items.size();
        shapes.add("batteryWell", layer.batteryWell);
        shapes.addAll("batteryCaps", layer.batteryCaps);
        // The battery well and its own caps are one shape.
        var skip = [] as Array<[Number, Number]>;
        for (var i = well + 1; i < shapes.items.size(); i++) {
            skip.add([well, i]);
        }
        assertApart(shapes, skip, "wells");
        return true;
    }

    // The round fields' targets (their wells) and the bottom field's padded
    // pill are apart, and FaceModel finds each target exactly: its center
    // and its four extreme whole-pixel points hit it, the points 1 px
    // beyond those hit nothing.
    (:test)
    function longPressTargetsDoNotOverlap(logger as Test.Logger) as Boolean {
        var config = TestConfigs.mintDefault();
        var shapes = new TestGeometry.Shapes();
        var fields = [] as Array<Field>;
        var round = Layout.ROUND_FIELDS;
        for (var i = 0; i < round.size(); i++) {
            var f = Layout.roundField(round[i]);
            shapes.add("field " + round[i] + " target",
                new Circle(f.x, f.y, f.radius + $.Layout.WELL, 0));
            fields.add(round[i]);
        }
        shapes.add("bottom hold", new RoundedRect($.Layout.BOTTOM_HOLD_X, $.Layout.BOTTOM_HOLD_Y,
            $.Layout.BOTTOM_HOLD_W, $.Layout.BOTTOM_HOLD_H, $.Layout.BOTTOM_HOLD_RADIUS, 0));
        fields.add(FIELD_BOTTOM);
        assertApart(shapes, [] as Array<[Number, Number]>, "long-press targets");

        for (var i = 0; i < shapes.items.size(); i++) {
            var cx;
            var cy;
            var left;
            var top;
            var right;
            var bottom;
            var shape = shapes.items[i];
            if (shape instanceof Circle) {
                cx = shape.x;
                cy = shape.y;
                left = shape.x - shape.radius;
                right = shape.x + shape.radius;
                top = shape.y - shape.radius;
                bottom = shape.y + shape.radius;
            } else {
                var rect = shape as RoundedRect;
                // On the straight part of each side.
                cx = rect.x + rect.width / 2;
                cy = rect.y + rect.radius;
                left = rect.x;
                right = rect.x + rect.width;
                top = rect.y;
                bottom = rect.y + rect.height;
            }
            var hits = [[cx, cy], [left, cy], [right, cy], [cx, top], [cx, bottom]]
                as Array<[Number, Number]>;
            for (var p = 0; p < hits.size(); p++) {
                var target = FaceModel.longPressTarget(hits[p][0], hits[p][1], config);
                Test.assertMessage(target != null && target.field == fields[i],
                    "(" + hits[p][0] + ", " + hits[p][1] + ") does not hit " + shapes.names[i]);
            }
            var misses = [[left - 1, cy], [right + 1, cy], [cx, top - 1], [cx, bottom + 1]]
                as Array<[Number, Number]>;
            for (var p = 0; p < misses.size(); p++) {
                Test.assertMessage(
                    FaceModel.longPressTarget(misses[p][0], misses[p][1], config) == null,
                    "(" + misses[p][0] + ", " + misses[p][1] + "), 1 px beyond "
                    + shapes.names[i] + ", hits a target");
            }
        }
        return true;
    }

    // ---- The fonts follow the layout ----

    // The glyph cells the layout places text by are the generated fonts'
    // own: every icon ICON_SIZE wide, every time digit V1_TIME_DIGIT_ADVANCE
    // and the colon V1_TIME_COLON_ADVANCE. A layout value changed without
    // regenerating the fonts fails here.
    (:test)
    function theFontCellsMatchTheLayout(logger as Test.Logger) as Boolean {
        var icons = FontCatalog.entry(FONT_ICONS);
        var glyphs = icons.glyphs.toCharArray();
        for (var i = 0; i < glyphs.size(); i++) {
            var width = icons.widths[glyphs[i]];
            Test.assertMessage(width == $.Layout.ICON_SIZE,
                "icon U+" + glyphs[i].toNumber().format("%04X") + " is " + width
                + " px wide, not ICON_SIZE " + $.Layout.ICON_SIZE);
        }
        var time = FontCatalog.entry(FONT_V1_TIME);
        var digits = "0123456789".toCharArray();
        for (var i = 0; i < digits.size(); i++) {
            var width = time.widths[digits[i]];
            Test.assertMessage(width == $.Layout.V1_TIME_DIGIT_ADVANCE,
                "time digit " + digits[i] + " is " + width + " px wide, not V1_TIME_DIGIT_ADVANCE "
                + $.Layout.V1_TIME_DIGIT_ADVANCE);
        }
        var colon = time.widths[':'];
        Test.assertMessage(colon == $.Layout.V1_TIME_COLON_ADVANCE,
            "the time colon is " + colon + " px wide, not V1_TIME_COLON_ADVANCE "
            + $.Layout.V1_TIME_COLON_ADVANCE);
        return true;
    }
}
}

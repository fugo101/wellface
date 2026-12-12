"""The golden exporter (tools/goldengen/generate.py) against the design.

Needs the design fonts (scripts/get-design-fonts.sh) and the .venv's
fontTools, since the exporter runs design/wellface-2/generate.py. The
expected values here are worked by hand from the design's rules and the
generated fonts' tables, never taken from the exporter's output.
"""

import importlib.util
import re
import sys
import unittest
from dataclasses import replace
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
DESIGN_FONTS = ROOT / "design" / "wellface-2" / "fonts"
HAVE_DESIGN = all((DESIGN_FONTS / name).is_file() for name in (
    "SairaExtraCondensed-SemiBold.ttf", "SairaSemiCondensed-SemiBold.ttf"))

if HAVE_DESIGN:
    _spec = importlib.util.spec_from_file_location("goldengen_generate", HERE / "generate.py")
    exporter = importlib.util.module_from_spec(_spec)
    sys.modules[_spec.name] = exporter
    _spec.loader.exec_module(exporter)
    design = exporter.design


@unittest.skipUnless(HAVE_DESIGN, "no design fonts: run scripts/get-design-fonts.sh")
class Rounding(unittest.TestCase):
    def setUp(self):
        self.fonts = exporter.bitmap_fonts()
        text_size = design.layout(exporter.SIZE).text_size
        self.text = design.Text("weekday", "THU", design.SMALL, text_size, 154, 86,
                                "start", 2, paint="#FFFFFF")

    def test_rounds_a_half_pixel_up(self):
        # Python's round() would give 206 (half to even).
        part = exporter.text_part(replace(self.text, x=206.5), self.fonts)
        self.assertEqual(part, "T(207,59,L,Text,2,FFFFFF,THU)")

    def test_rounds_below_a_half_down(self):
        part = exporter.text_part(replace(self.text, x=206.49), self.fonts)
        self.assertEqual(part, "T(206,59,L,Text,2,FFFFFF,THU)")

    def test_moves_the_baseline_to_the_line_top_by_the_fonts_base(self):
        # The Text bitmap's base is 27 (text.fnt): baseline 86 is top 59.
        part = exporter.text_part(replace(self.text, y=100), self.fonts)
        self.assertEqual(part, "T(154,73,L,Text,2,FFFFFF,THU)")


@unittest.skipUnless(HAVE_DESIGN, "no design fonts: run scripts/get-design-fonts.sh")
class Substitution(unittest.TestCase):
    def test_measure_uses_the_bitmap_advances_inside_the_context_only(self):
        text_size = design.layout(exporter.SIZE).text_size
        vector = design.measure(design.SMALL, "THU", text_size, 2)[0]
        with exporter.bitmap_measure(exporter.bitmap_fonts()):
            # T 12, H 15, U 15 (FontCatalog's Text widths) and 2 x 2 tracking.
            self.assertEqual(design.measure(design.SMALL, "THU", text_size, 2)[0], 46)
        self.assertEqual(design.measure(design.SMALL, "THU", text_size, 2)[0], vector)
        self.assertNotEqual(vector, 46)

    def test_every_text_moves_at_most_one_pixel_and_each_move_has_a_design_sync_row(self):
        rows = design_sync_rows()
        differences = exporter.substitution_differences()
        for difference in differences:
            with self.subTest(difference=difference):
                (vx, vy), (bx, by) = difference.vector, difference.bitmap
                self.assertLessEqual(max(abs(vx - bx), abs(vy - by)), 1)
                self.assertTrue(any(
                    f"`{difference.value}`" in row and f"x {vx}" in row and f"x {bx}" in row
                    for row in rows
                ), f"no Wellface 2 row in docs/design-sync.md for {difference}")

    def test_the_clock_and_always_on_texts_keep_the_design_position(self):
        moved = {d.role for d in exporter.substitution_differences()}
        self.assertFalse(moved & {"time", "seconds", "weekday", "date"})


def design_sync_rows():
    text = (ROOT / "docs" / "design-sync.md").read_text(encoding="utf-8")
    section = re.search(r"^## Wellface 2\n(.*?)(?=^## |\Z)", text, re.S | re.M)
    if section is None:
        return []
    return [line for line in section.group(1).splitlines() if line.startswith("|")]


@unittest.skipUnless(HAVE_DESIGN, "no design fonts: run scripts/get-design-fonts.sh")
class Sections(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.fonts = exporter.bitmap_fonts()
        cls.catalog = design.frame_catalog()

    def test_clock_of_the_default_frame(self):
        # Mint accent 8EE3B8; seconds at accent x 0.75 = 6BAA8A. Time: the
        # Time bitmap's base 191 over baseline 264. Seconds: x 360, the Small
        # base 22 over baseline 166. Date: THU 12+15+15 and 12/11 8+13+9+8+8,
        # each with 2 px tracking (46 and 54) and an 8 px gap, centered on
        # 208, so it starts at 208 - 108 / 2 = 154; the Text base 27 over 86.
        clock = exporter.clock_section(self.catalog["416/mint/normal.svg"], self.fonts)
        self.assertEqual(clock, {
            "time": "T(208,73,C,Time,0,8EE3B8,08:42)",
            "seconds": "T(360,144,L,Small,0,6BAA8A,37)",
            "weekday": "T(154,59,L,Text,2,8EE3B8,THU)",
            "date": "T(208,59,L,Text,2,FFFFFF,12/11)",
        })

    def test_clock_without_a_second_has_no_seconds_and_keeps_the_time(self):
        clock = exporter.clock_section(self.catalog["416/mint/normal-noseconds.svg"], self.fonts)
        self.assertIsNone(clock["seconds"])
        self.assertEqual(clock["time"], "T(208,73,C,Time,0,8EE3B8,08:42)")

    def test_static_layer_of_the_default_frame(self):
        # The two fills and the 3 px lip share the center (208, 208).
        # The first left tick is at 292 degrees; the last right tick is at
        # 12 degrees. Inset the SVG's radii 192 and 200 by half the 4 px pen
        # before rounding, to allow for Connect IQ's round caps.
        static = exporter.static_section(self.catalog["416/mint/normal.svg"], self.fonts)
        self.assertEqual(static["ring-background"], "C(208,208,208,0,1C2D25)")
        self.assertEqual(static["well"], "C(208,208,184,0,0A100D)")
        self.assertEqual(static["lip"], "C(208,208,186,3,406653)")
        self.assertEqual(static["steps-ticks-0"], "L(28,135,24,134,4,4E7D65)")
        self.assertEqual(static["im-ticks-14"], "L(248,18,249,14,4,4E7D65)")

        # floor(15 * 1147 / 3110) = 5 left and floor(15 * 95 / 150) = 9 right.
        # The left angles are 292 to 308 degrees, the right 68 to 36, in
        # 4-degree steps. At each end of those runs, round (208 + r*sin(a),
        # 208 - r*cos(a)) for r = 192 and 200 after the cap inset.
        self.assertEqual(static["steps-lit-ticks-0"], "L(30,136,23,133,4,8EE3B8)")
        self.assertEqual(static["steps-lit-ticks-4"], "L(57,90,50,85,4,8EE3B8)")
        self.assertEqual(static["im-lit-ticks-0"], "L(386,136,393,133,4,8EE3B8)")
        self.assertEqual(static["im-lit-ticks-8"], "L(321,53,326,46,4,8EE3B8)")
        for part, count in (("steps", 5), ("im", 9)):
            for index in range(count, 15):
                self.assertIsNone(static[f"{part}-lit-ticks-{index}"])
        self.assertEqual(len(static), 63)

    def test_goals_of_the_default_frame(self):
        # The Text base is 27. In the bitmap, 1.147 advances 8+6+8+13+12,
        # and 95 advances 14+13. Leave 13 px for the icon gap (y 117).
        # 1147 / 3110 lights 5 ticks and 95 / 150 lights 9, both in progress.
        goals = exporter.goal_section(self.catalog["416/mint/normal.svg"], self.fonts)
        self.assertEqual(goals, {
            "steps": "T(70,99,L,Text,0,FFFFFF,1.147)",
            "steps-icon": "I(footprint,130,117,8C8C8C)",
            "steps-lit": "N(5)",
            "im": "T(319,99,L,Text,0,FFFFFF,95)",
            "im-icon": "I(chevron,306,117,8C8C8C)",
            "im-lit": "N(9)",
        })

    def test_right_goal_uses_the_bitmap_start_for_warning_and_missing_text(self):
        # The right edge stays at 346 in advance coordinates.
        for frame, start, value in (("warn-red", 319, "40"), ("missing", 330, "--")):
            with self.subTest(frame=frame):
                snapshot = self.catalog[f"416/mint/{frame}.svg"]
                goal = exporter.goal_section(snapshot, self.fonts)
                self.assertEqual(goal["im"], f"T({start},99,L,Text,0,FFFFFF,{value})")

    def test_pool_of_the_default_frame(self):
        # BB 56 gives 325.28 before rounding to 326. The clip runs to 416.
        # The mint pool fills the well circle with accent x 0.36.
        pool = exporter.pool_section(self.catalog["416/mint/normal.svg"], self.fonts)
        self.assertEqual(pool, {
            "pool": "C(208,208,184,0,335242)",
            "pool-clip": "B(0,326,416,90)",
        })

    def test_heart_rate_of_the_default_frame(self):
        # Zone 1 covers one fifth of a turn, or 720 tenths of a degree.
        # The number sits on baseline 304 + 17 with the 27 px Text base.
        snapshot = self.catalog["416/mint/normal.svg"]
        self.assertEqual(exporter.hr_section(snapshot, self.fonts), {
            "moat": "C(118,304,32,0,0A100D)",
            "track": "C(118,304,28,3,4E7D65)",
            "progress": "A(118,304,28,3,720,B4B4B4)",
            "fill": None,
            "icon": "I(heart,118,294,B4B4B4)",
            "number": "T(118,294,C,Text,0,FFFFFF,62)",
        })

    def test_critical_stress_uses_a_disc_and_black_ink(self):
        snapshot = self.catalog["416/mint/warn-red.svg"]
        self.assertEqual(exporter.stress_section(snapshot, self.fonts), {
            "moat": "C(298,304,32,0,0A100D)",
            "track": None,
            "progress": None,
            "fill": "C(298,304,25,0,FF4D4D)",
            "icon": "I(stress,298,294,000000)",
            "number": "T(298,294,C,Text,0,000000,80)",
        })

    def test_battery_uses_bitmap_ink_and_the_rounded_fill(self):
        # Bitmap 7, 8 advance 9 + 11, % ends at ink column 14. The
        # outline starts at 179.5 before rounding and the fill spans 11 px.
        snapshot = self.catalog["416/mint/normal.svg"]
        self.assertEqual(exporter.battery_section(snapshot, self.fonts), {
            "icon": "I(battery,189,44,8C8C8C)",
            "fill": "R(182,42,11,5,0,0,8C8C8C)",
            "number": "T(204,28,L,Small,0,8C8C8C,78%)",
            "dash-0": None,
            "dash-1": None,
        })

    def test_normal_budget_uses_the_renderer_primitives(self):
        path = "416/mint/normal.svg"
        self.assertEqual(exporter.draw_budget_section(path, self.catalog[path]), {
            "raw": "D(33,53,8)",
            "adjusted": "D(48,21,6)",
        })

    def test_widest_budget_uses_all_thirty_lit_ticks(self):
        path = "416/mint/widest.svg"
        self.assertEqual(exporter.draw_budget_section(path, self.catalog[path]), {
            "raw": "D(33,70,8)",
            "adjusted": "D(64,22,6)",
        })

    def test_orange_warning_waterline_and_readout(self):
        # BB 20 rounds to 366. The well chord limits the band to x 118–298.
        # The reserved box at x 166–250 excludes x 160–256 with the gap.
        # The 44 px bitmap advance plus the 16 px bolt cell and gap puts
        # the group at x 178. The number's baseline 372 minus base 45 is 327.
        snapshot = self.catalog["416/mint/warn-orange.svg"]
        self.assertEqual(exporter.waterline_section(snapshot, self.fonts), {
            "waterline-0": "R(118,365,42,3,0,0,FF8A3D)",
            "waterline-1": "R(256,365,42,3,0,0,FF8A3D)",
        })
        self.assertEqual(exporter.bb_readout_section(snapshot, self.fonts), {
            "bb": "T(194,327,L,BodyBattery,0,FF8A3D,20)",
            "bb-bolt": "I(bolt,183,358,FF8A3D)",
            "bb-capsule-box": "B(166,336,84,44)",
            "bb-capsule-fill": "R(166,336,84,44,22,0,0A100D)",
            "bb-capsule-outline": "R(167,337,82,42,21,2,FF8A3D)",
        })

    def test_goal_presence_controls_icon_presence_even_when_value_is_missing(self):
        snapshot = replace(design.Snapshot(), steps=None, im_goal=0)
        goals = exporter.goal_section(snapshot, self.fonts)
        self.assertEqual(goals["steps"], "T(70,99,L,Text,0,FFFFFF,--)")
        self.assertEqual(goals["steps-icon"], "I(footprint,99,117,8C8C8C)")
        self.assertEqual(goals["steps-lit"], "N(0)")
        self.assertEqual(goals["im"], "T(319,99,L,Text,0,FFFFFF,95)")
        self.assertIsNone(goals["im-icon"])
        self.assertEqual(goals["im-lit"], "N(0)")

    def test_always_on_at_0808_shifts_time_and_date_by_the_path(self):
        # Minute 8 x 60 + 8 = 488, 488 mod 32 = 8: offset (0, 4) in the
        # spec's path. Mint AOD ink: accent x 0.38 / luma(accent) = 436B57.
        aod = exporter.aod_section(self.catalog["416/mint/aod-0808.svg"], self.fonts)
        self.assertEqual(aod, {
            "time": "T(208,77,C,Time,0,436B57,08:08)",
            "weekday": "T(154,63,L,Text,2,436B57,THU)",
            "date": "T(208,63,L,Text,2,436B57,12/11)",
            "offset": "P(0,4)",
        })

    def test_every_416_catalog_frame_has_its_section_functions(self):
        names = set(re.findall(r"function (\w+)\(\)", exporter.render()))
        awake = aod = 0
        for path, snapshot in self.catalog.items():
            if snapshot.size != exporter.SIZE:
                continue
            section = "aod" if snapshot.mode == "aod" else "clock"
            awake += section == "clock"
            aod += section == "aod"
            self.assertIn(exporter.grammar.function_name(section, path), names)
            if section == "clock":
                for awake_section in ("static", "goal", "pool", "waterline", "bb_readout",
                                      "hr", "stress", "battery"):
                    self.assertIn(exporter.grammar.function_name(awake_section, path), names)
            self.assertIn(exporter.grammar.function_name("draw_budget", path), names)
        # Mint: 21 awake frames and 2 AOD frames; five other themes: 3 and 1.
        self.assertEqual((awake, aod), (21 + 5 * 3, 2 + 5))
        self.assertIn("long_press", names)
        self.assertIn("pool_levels", names)
        self.assertIn("pool_snap_ranges", names)
        thresholds = {name for name, *_ in exporter.threshold_cases()}
        self.assertTrue(thresholds <= names)
        self.assertEqual(len(names), 10 * awake + 2 * aod + 3 + len(thresholds))


@unittest.skipUnless(HAVE_DESIGN, "no design fonts: run scripts/get-design-fonts.sh")
class DrawBudgetRules(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.normal = exporter.recorded_drawing(design.Snapshot()).calls
        cls.missing = exporter.recorded_drawing(design.frame_catalog()["416/mint/missing.svg"]).calls
        cls.aod = exporter.recorded_drawing(design.frame_catalog()["416/mint/aod.svg"]).calls

    def test_lit_ticks_move_fourteen_lines_into_static(self):
        tiers = {"static": 33, "minute": 53, "second": 8}
        exporter.draw_budget.move_lit_ticks(tiers, self.normal)
        self.assertEqual(tiers, {"static": 47, "minute": 39, "second": 8})

    def test_awake_circle_has_a_clear_before_it(self):
        tiers = {"static": 33, "minute": 0, "second": 0}
        exporter.draw_budget.clear_background(tiers, self.normal, True)
        self.assertEqual(tiers["static"], 34)

    def test_aod_clear_replaces_the_background_fill(self):
        tiers = {"static": 1, "minute": 3, "second": 0}
        exporter.draw_budget.clear_background(tiers, self.aod, False)
        self.assertEqual(tiers, {"static": 1, "minute": 3, "second": 0})

    def assert_icon_reduces(self, role, tier, expected_delta, calls):
        tiers = {"static": 0, "minute": 0, "second": 0}
        exporter.draw_budget.reduce_icon(tiers, calls, role)
        expected = {"static": 0, "minute": 0, "second": 0}
        expected[tier] = expected_delta
        self.assertEqual(tiers, expected)

    def test_footprint_replaces_two_soles_and_two_heels(self):
        self.assert_icon_reduces("steps-icon", "minute", -3, self.normal)
        self.assert_icon_reduces("steps-icon", "minute", 0, {**self.normal, "steps-icon": []})

    def test_chevron_replaces_four_lines(self):
        self.assert_icon_reduces("im-icon", "minute", -3, self.normal)
        self.assert_icon_reduces("im-icon", "minute", 0, {**self.normal, "im-icon": []})

    def test_bolt_replaces_one_polygon(self):
        self.assert_icon_reduces("bb-bolt", "minute", 0, self.normal)

    def test_stress_glyph_replaces_the_wave_or_missing_line(self):
        self.assert_icon_reduces("stress-icon", "minute", -11, self.normal)
        self.assert_icon_reduces("stress-icon", "minute", 0, self.missing)

    def test_heart_replaces_two_lobes_and_one_tip(self):
        self.assert_icon_reduces("hr-icon", "second", -2, self.normal)

    def test_battery_outline_glyph_leaves_both_label_states_intact(self):
        for calls in (self.normal, self.missing):
            tiers = {"static": 0, "minute": 4, "second": 0}
            exporter.draw_budget.reduce_battery_outline(tiers, calls)
            self.assertEqual(tiers["minute"], 3)

    def test_time_and_tracked_date_each_stay_one_text_call_per_part(self):
        exporter.draw_budget.check_text_calls(self.normal)
        exporter.draw_budget.check_text_calls(self.aod)
        for role in ("time", "weekday", "date"):
            with self.subTest(role=role), self.assertRaises(ValueError):
                exporter.draw_budget.check_text_calls({**self.normal, role: ["drawText"] * 2})

    def test_clip_restore_is_counted_and_buffer_copies_are_excluded(self):
        exporter.draw_budget.check_clip_and_copies(self.normal)
        exporter.draw_budget.check_clip_and_copies(self.missing)
        with self.assertRaises(ValueError):
            exporter.draw_budget.check_clip_and_copies({"pool": ["setClip", "fillCircle"]})
        with self.assertRaises(ValueError):
            exporter.draw_budget.check_clip_and_copies({"buffer-copy": ["drawBitmap"]})

    def test_rejects_an_unexplained_change_in_the_icon_primitives(self):
        with self.assertRaises(ValueError):
            exporter.draw_budget.reduce_icon(
                {"minute": 0}, {"stress-icon": ["drawLine"] * 11}, "stress-icon",
            )

    def test_design_draw_counts_are_size_independent_for_the_catalog(self):
        for name, (snapshot, _) in exporter.catalog_samples().items():
            with self.subTest(name=name):
                master = exporter.recorded_drawing(snapshot).call_totals()
                for size in design.SIZES:
                    self.assertEqual(master, exporter.recorded_drawing(
                        replace(snapshot, size=size)).call_totals())


@unittest.skipUnless(HAVE_DESIGN, "no design fonts: run scripts/get-design-fonts.sh")
class Snapshots(unittest.TestCase):
    def test_the_default_sample_as_the_monkey_c_snapshot(self):
        # The design's default Snapshot: 08:42:37 on THU 12/11 (Thursday is
        # weekday 5, counting Sunday as 1), battery 78, BB 56, stress 27,
        # heart rate 62 in zone 1 (60 <= 62 < 100), steps 1147 of 3110,
        # intensity minutes 95 of 150.
        normal = design.Snapshot()
        self.assertEqual(exporter.snapshot_function("normal", normal, ["416/mint/normal.svg"]), (
            "    // 416: mint\n"
            "    function normal() as Snapshot {\n"
            "        var s = new Snapshot(8, 42);\n"
            "        s.second = 37;\n"
            "        s.day = 12;\n"
            "        s.month = 11;\n"
            "        s.weekday = 5;\n"
            "        s.weekdayName = \"THU\";\n"
            "        s.battery = 78;\n"
            "        s.bb = 56;\n"
            "        s.stress = 27;\n"
            "        s.hr = 62;\n"
            "        s.hrZones = [60, 100, 120, 140, 160] as Array<Number>;\n"
            "        s.steps = 1147;\n"
            "        s.stepsGoal = 3110;\n"
            "        s.im = 95;\n"
            "        s.imGoal = 150;\n"
            "        return s;\n"
            "    }\n"
        ))

    def test_a_missing_value_is_null_and_always_on_is_named(self):
        aod = replace(design.Snapshot(), seconds=None, hr=None, hr_zone=None, mode="aod")
        function = exporter.snapshot_function("aod-0808", aod, ["416/mint/aod-0808.svg",
                                                                "360/mint/aod-0808.svg"])
        self.assertIn("    // 416: mint; 360: mint (Always On)\n", function)
        self.assertIn("function aod_0808() as Snapshot {", function)
        self.assertIn("s.second = null;", function)
        self.assertIn("s.hr = null;", function)
        self.assertIn("s.hrZones = null;", function)

    def test_holds_every_sample_of_both_sizes_once(self):
        samples = exporter.catalog_samples()
        names = {Path(path).stem for path in design.frame_catalog()}
        self.assertEqual(set(samples), names)
        # bb-60 is drawn at 360x360 only.
        self.assertEqual(samples["bb-60"][1], ["360/mint/bb-60.svg"])
        source = exporter.render_snapshots()
        self.assertEqual(len(re.findall(r"function \w+\(\) as Snapshot", source)), len(names))

    def test_pairs_every_budget_sample_with_a_shared_adjusted_count(self):
        source = exporter.render_snapshots()
        entries = re.findall(r'\["([a-z0-9-]+)", CatalogSnapshots\.(\w+)\(\), "(D\([0-9,]+\))"\]',
                             source)
        self.assertEqual([name for name, _, _ in entries], [
            name for mode in ("awake", "aod")
            for name, (snapshot, _) in exporter.catalog_samples().items() if snapshot.mode == mode
        ])
        self.assertTrue(all(function == name.replace("-", "_") for name, function, _ in entries))
        self.assertIn(("normal", "normal", "D(48,21,6)"), entries)
        self.assertIn(("aod-0808", "aod_0808", "D(1,3,0)"), entries)

    def test_every_catalog_heart_rate_is_in_the_designs_zone(self):
        for name, (snapshot, _) in exporter.catalog_samples().items():
            with self.subTest(name=name):
                zones = exporter.heart_rate_zones(snapshot)
                if snapshot.hr_zone is None:
                    self.assertIsNone(zones)
                else:
                    self.assertEqual(sum(b <= snapshot.hr for b in zones), snapshot.hr_zone)

    def test_stops_when_the_sample_zones_miss_the_designs_zone(self):
        with self.assertRaises(SystemExit):
            exporter.heart_rate_zones(replace(design.Snapshot(), hr=62, hr_zone=3))


@unittest.skipUnless(HAVE_DESIGN, "no design fonts: run scripts/get-design-fonts.sh")
class Output(unittest.TestCase):
    def test_two_runs_give_the_same_bytes(self):
        self.assertEqual(exporter.render(), exporter.render())

    def test_is_a_generated_test_module_with_unix_line_endings(self):
        source = exporter.render()
        self.assertTrue(source.startswith("// Generated by tools/goldengen/generate.py"))
        self.assertIn("Do not edit by hand", source)
        self.assertIn("scripts/gen-golden.sh", source)
        self.assertIn("(:test)\nmodule GoldenValues {\n", source)
        self.assertNotIn("\r", source)
        self.assertTrue(source.endswith("}\n"))

    def test_the_snapshots_are_generated_too_and_not_a_test_module(self):
        source = exporter.render_snapshots()
        self.assertEqual(source, exporter.render_snapshots())
        self.assertTrue(source.startswith("// Generated by tools/goldengen/generate.py"))
        self.assertIn("scripts/gen-golden.sh", source)
        # The capture build compiles it too, and drops (:test) code.
        self.assertIn("(:wellface2)\nmodule CatalogSnapshots {\n", source)
        self.assertIn("(:test :wellface2)\nmodule CatalogBudgetSamples {\n", source)
        self.assertNotIn("\r", source)
        self.assertTrue(source.endswith("}\n"))


if __name__ == "__main__":
    unittest.main()

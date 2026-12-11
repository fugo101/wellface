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
        # Mint: 21 awake frames and 2 AOD frames; five other themes: 3 and 1.
        self.assertEqual((awake, aod), (21 + 5 * 3, 2 + 5))
        self.assertEqual(len(names), awake + aod)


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


if __name__ == "__main__":
    unittest.main()

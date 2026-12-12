"""The golden description grammar (tools/goldengen/grammar.py)."""

import importlib.util
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
_spec = importlib.util.spec_from_file_location("goldengen_grammar", HERE / "grammar.py")
grammar = importlib.util.module_from_spec(_spec)
sys.modules[_spec.name] = grammar
_spec.loader.exec_module(grammar)


class TextRecord(unittest.TestCase):
    def test_lists_position_justification_font_tracking_color_and_string(self):
        record = grammar.text(208, 73, "middle", "Time", 0, "#8EE3B8", "08:42")
        self.assertEqual(record, "T(208,73,C,Time,0,8EE3B8,08:42)")

    def test_names_the_justification_by_its_side(self):
        self.assertEqual(grammar.text(1, 2, "start", "Text", 2, "#FFFFFF", "THU"),
                         "T(1,2,L,Text,2,FFFFFF,THU)")
        self.assertEqual(grammar.text(1, 2, "end", "Text", 0, "#FFFFFF", "95"),
                         "T(1,2,R,Text,0,FFFFFF,95)")

    def test_writes_colors_as_six_upper_case_hex_digits(self):
        self.assertEqual(grammar.text(0, 0, "start", "Small", 0, "#6baa8a", "37"),
                         "T(0,0,L,Small,0,6BAA8A,37)")

    def test_rejects_a_string_that_would_break_the_record(self):
        for value in ("1,2", "a|b", "(x", "y)", 'say "hi"', "a\\b", ""):
            with self.subTest(value=value), self.assertRaises(ValueError):
                grammar.text(0, 0, "start", "Text", 0, "#FFFFFF", value)

    def test_rejects_a_fractional_position(self):
        with self.assertRaises(TypeError):
            grammar.text(207.5, 73, "start", "Text", 0, "#FFFFFF", "THU")


class PointRecord(unittest.TestCase):
    def test_keeps_the_sign(self):
        self.assertEqual(grammar.point(-4, 0), "P(-4,0)")


class RectangleRecords(unittest.TestCase):
    def test_box_lists_only_position_and_size(self):
        self.assertEqual(grammar.box(0, 326, 416, 90), "B(0,326,416,90)")

    def test_rectangle_adds_corner_pen_and_color(self):
        self.assertEqual(grammar.rectangle(167, 337, 82, 42, 21, 2, "#ff8a3d"),
                         "R(167,337,82,42,21,2,FF8A3D)")


class HitTargetRecord(unittest.TestCase):
    def test_lists_center_radius_and_complication_type(self):
        self.assertEqual(grammar.hit_target(20, 30, 10, 1), "H(20,30,10,1)")


class ArcRecord(unittest.TestCase):
    def test_keeps_the_clockwise_sweep_in_tenths_of_a_degree(self):
        self.assertEqual(grammar.arc(298, 304, 28, 3, 972, "#8EE3B8"),
                         "A(298,304,28,3,972,8EE3B8)")


class DrawBudgetRecord(unittest.TestCase):
    def test_lists_static_minute_and_second_counts(self):
        self.assertEqual(grammar.draws(48, 21, 6), "D(48,21,6)")


class MonkeyFunction(unittest.TestCase):
    def test_returns_the_parts_sorted_by_name_with_absent_parts_as_none(self):
        source = grammar.monkey_function(
            "clock_mint_normal", "416/mint/normal.svg",
            {"time": "T(208,73,C,Time,0,8EE3B8,08:42)", "seconds": None, "date": "T(1,2,L,Text,2,FFFFFF,12/11)"},
        )
        self.assertEqual(source, (
            "    // 416/mint/normal.svg\n"
            "    function clock_mint_normal() as Dictionary<String, String> {\n"
            "        return {\n"
            '            "date" => "T(1,2,L,Text,2,FFFFFF,12/11)",\n'
            '            "seconds" => "none",\n'
            '            "time" => "T(208,73,C,Time,0,8EE3B8,08:42)"\n'
            "        } as Dictionary<String, String>;\n"
            "    }\n"
        ))

    def test_rejects_a_name_that_is_no_identifier(self):
        with self.assertRaises(ValueError):
            grammar.monkey_function("clock_mint_bb-0", "416/mint/bb-0.svg", {"time": None})


class FunctionName(unittest.TestCase):
    def test_joins_section_theme_and_frame_with_underscores(self):
        self.assertEqual(grammar.function_name("aod", "416/volt/aod-0808.svg"), "aod_volt_aod_0808")


if __name__ == "__main__":
    unittest.main()

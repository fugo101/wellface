"""Unit tests for layoutmc.py.

Run: python3 -I -m unittest discover -s tools/layoutgen -p 'test_*.py'
"""

from __future__ import annotations

import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("layoutmc", ROOT / "tools" / "layoutgen" / "layoutmc.py")
layoutmc = importlib.util.module_from_spec(_spec)
# Registered first: its dataclass looks its module up while it is built.
sys.modules["layoutmc"] = layoutmc
_spec.loader.exec_module(layoutmc)


def layout(body: str, before: str = "") -> str:
    return f"{before}\nmodule Layout {{\n{body}\n}}\n"


def values(body: str, before: str = "", strict: bool = True) -> dict:
    return layoutmc.values(layoutmc.parse(layout(body, before), strict=strict))


class Evaluation(unittest.TestCase):
    def test_odd_divisor_truncates(self):
        v = values("const W = 189; // @len\nconst H = W / 2;")
        self.assertEqual(v["H"], 94)

    def test_negative_division_truncates_toward_zero(self):
        v = values("const A = -7; // @angle\nconst H = A / 2;")
        self.assertEqual(v["H"], -3)
        self.assertEqual(layoutmc.truncating_divide(7, -2), -3)
        self.assertEqual(layoutmc.truncating_divide(-8, 2), -4)

    def test_negative_literal(self):
        consts = layoutmc.parse(layout("const FIRST = -34; // @angle"))
        self.assertEqual(consts["FIRST"].value, -34)
        self.assertEqual(consts["FIRST"].tag, "angle")
        self.assertFalse(consts["FIRST"].formula)

    def test_formula_precedence_and_parentheses(self):
        v = values("const A = 194; // @len\nconst B = 208; // @len\n"
                   "const M = (A + B) / 2;\nconst P = B - A;\nconst Q = A + B / 2 - B;")
        self.assertEqual((v["M"], v["P"], v["Q"]), (201, 14, 90))

    def test_division_by_zero_fails(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, "division by zero"):
            values("const Z = 0; // @len\nconst A = 4; // @len\nconst B = A / Z;")

    def test_out_of_range_fails(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, "32-bit"):
            values("const A = 2147483647; // @len\nconst B = A + A;")


class Tags(unittest.TestCase):
    def test_untagged_literal_fails_strict(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, r"Layout\.mc:4: BAND_Y: a literal needs a tag"):
            layoutmc.parse(layout("const A = 1; // @len\nconst BAND_Y = 78;"))

    def test_untagged_literal_passes_non_strict(self):
        self.assertEqual(values("const BAND_Y = 78;", strict=False), {"BAND_Y": 78})

    def test_tag_on_formula_fails(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, "B: a formula has no tag"):
            values("const A = 1; // @len\nconst B = A / 2; // @len")

    def test_unknown_tag_fails(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, "unknown tag @size"):
            values("const A = 1; // @size")

    def test_stray_tag_fails(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, "Layout.mc:3: a tag outside"):
            values("// @x\nconst A = 1; // @x")

    def test_stray_tag_outside_module_fails(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, "a tag outside"):
            values("const A = 1; // @x", before="// @len")

    def test_malformed_tag_fails(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, "only `// @tag`"):
            values("const A = 1; // @x the left edge")

    def test_tag_in_prose_is_not_a_tag(self):
        v = values("// Each literal ends with a tag such as `@x`.\nconst A = 1; // @x")
        self.assertEqual(v, {"A": 1})


class InlineNumbers(unittest.TestCase):
    def test_inline_numbers_fail(self):
        for formula in ("A - 10", "A * 2", "A / 3", "-A", "A + -2", "(A) / (2)", "2 / 2 + A"):
            with self.subTest(formula=formula), \
                    self.assertRaises(layoutmc.LayoutError):
                values(f"const A = 10; // @len\nconst B = {formula};")

    def test_halving_two_passes(self):
        self.assertEqual(values("const A = 11; // @len\nconst B = A / 2;")["B"], 5)

    def test_inline_numbers_pass_non_strict(self):
        v = values("const A = 10;\nconst B = A - 10;\nconst C = A * 2;", strict=False)
        self.assertEqual((v["B"], v["C"]), (0, 20))

    def test_literal_arithmetic_fails_strict(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, "a literal must be"):
            values("const A = 4 + 2; // @len")


class Names(unittest.TestCase):
    def test_undefined_name_fails(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, "undefined name NOPE"):
            values("const A = NOPE;")

    def test_forward_reference_fails(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, "undefined name B"):
            values("const A = B;\nconst B = 1; // @len")

    def test_duplicate_fails(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, "A: declared twice"):
            values("const A = 1; // @len\nconst A = 2; // @len")

    def test_enum_clash_fails(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, "clashes with an enum member"):
            values("const LEFT = 1; // @x", before="enum Side { LEFT, RIGHT }")


class Arrays(unittest.TestCase):
    def test_nested_literal_array(self):
        consts = layoutmc.parse(layout(
            "const OFFSETS = [ // @px\n    [-4, -4], [1, -1],\n    [4, 4]\n"
            "] as Array<Array<Number> >;"))
        self.assertEqual(consts["OFFSETS"].value, [[-4, -4], [1, -1], [4, 4]])
        self.assertEqual(consts["OFFSETS"].tag, "px")

    def test_enum_array_is_a_formula(self):
        consts = layoutmc.parse(layout(
            "const FIELDS = [FIELD_A, FIELD_B]\n    as Array<Field>;",
            before="enum Field {\n    FIELD_A,\n    // a comment\n    FIELD_B\n}"))
        self.assertEqual(consts["FIELDS"].value, [0, 1])
        self.assertIsNone(consts["FIELDS"].tag)
        self.assertTrue(consts["FIELDS"].formula)

    def test_arithmetic_on_an_array_fails(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, "array"):
            values("const A = [1, 2]; // @px\nconst B = 2; // @px\nconst C = A + B;")


class Lexing(unittest.TestCase):
    def test_comments_vars_and_bodies_are_ignored(self):
        body = (
            "// A comment with ; and / and \"quotes\" and the design's own.\n"
            "const A = 6; // @px (not a tag: see the header) -- wrong\n")
        with self.assertRaises(layoutmc.LayoutError):
            values(body)
        body = (
            "// A comment with ; and / and \"quotes\" and the design's own; const X = 1;\n"
            "const A = 6; // @px\n"
            "var _cache as Array<Number>? = null;\n"
            "function f(i as Number) as Number {\n"
            "    var x = i % 15 == 0 ? 0.5d : 1e-6d; if (x) { return 1; }\n"
            "    return A / 3;\n"
            "}\n"
            "(:test)\n"
            "function g() as Void {}\n"
            "const B = A / 2;")
        self.assertEqual(values(body), {"A": 6, "B": 3})

    def test_const_in_a_body_fails(self):
        with self.assertRaisesRegex(layoutmc.LayoutError, "only supported directly"):
            values("function f() as Void {\n    const A = 1;\n}")

    def test_block_comment_and_strings_fail(self):
        for bad in ("/* x */ const A = 1; // @px", "var s = \"x\";", "var c = 'x';"):
            with self.subTest(bad=bad), self.assertRaises(layoutmc.LayoutError):
                values(bad)


class RealLayout(unittest.TestCase):
    def test_size_layout_loads_strict(self):
        consts = layoutmc.load_size(ROOT, "416x416")
        v = layoutmc.values(consts)
        self.assertEqual(v["CENTER_X"], 208)
        self.assertEqual(v["V1_SECONDS_X"], 309)
        self.assertEqual(v["EDGE_MASK_RADIUS"], 201)
        self.assertEqual(v["EDGE_MASK_PEN"], 14)
        self.assertEqual(v["BOTTOM_Y"], 336)
        self.assertEqual(v["BATTERY_FIRST"], -34)
        self.assertEqual(consts["BATTERY_FIRST"].tag, "angle")
        for name in ("CONTOUR_PEAK_X", "CONTOUR_PEAK_Y", "CONTOUR_SPACING", "CONTOUR_PEN",
                     "CONTOUR_MAJOR_PEN", "ICON_SIZE", "V1_TIME_DIGIT_ADVANCE",
                     "V1_TIME_COLON_ADVANCE", "V1_TIME_DIGIT_HEIGHT"):
            self.assertIn(name, v)

    def test_shared_layout_holds_no_size_constant(self):
        consts = layoutmc.load(ROOT / "source" / "v1" / "Layout.mc")
        self.assertEqual(list(consts), ["FIELDS", "ROUND_FIELDS"])
        self.assertEqual(consts["FIELDS"].value, [0, 1, 2, 3, 4])
        self.assertEqual(consts["ROUND_FIELDS"].value, [0, 1, 2])
        for c in consts.values():
            self.assertIsNone(c.tag)

    def test_every_size_layout_loads_strict(self):
        paths = sorted(ROOT.glob("source-round-*/Layout.mc"))
        self.assertTrue(paths)
        for path in paths:
            with self.subTest(path=path.parent.name):
                layoutmc.load_size(ROOT, path.parent.name.removeprefix("source-round-"))

    def test_load_size_checks_the_size(self):
        for bad in ("416", "0x416"):
            with self.subTest(size=bad), self.assertRaises(layoutmc.LayoutError):
                layoutmc.load_size(ROOT, bad)
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp) / "source-round-360x360"
            folder.mkdir()
            (folder / "Layout.mc").write_text(
                layout("const SCREEN_WIDTH = 416; // @len\nconst SCREEN_HEIGHT = 416; // @len"),
                encoding="utf-8")
            with self.assertRaisesRegex(layoutmc.LayoutError, "not 360x360"):
                layoutmc.load_size(tmp, "360x360")
            with self.assertRaisesRegex(layoutmc.LayoutError, "not found"):
                layoutmc.load_size(tmp, "390x390")

if __name__ == "__main__":
    unittest.main()

"""Unit tests for the layout generator (generate.py, scaling.py, overrides.py).

Run: python3 -I -m unittest discover -s tools/layoutgen -p 'test_*.py'
(Python 3.11 or later). Standard library only: no fontTools, no network.
Each test writes into a temporary root holding a copy of the master.
"""

from __future__ import annotations

import contextlib
import importlib.util
import io
import os
import re
import shutil
import sys
import tempfile
import unittest
from fractions import Fraction
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent


def _load(name: str, path: Path):
    if name in sys.modules:
        return sys.modules[name]
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


layoutgen = _load("layoutgen", HERE / "generate.py")
layoutmc = layoutgen.layoutmc
scaling = layoutgen.scaling
overrides = layoutgen.overrides

F360 = Fraction(360, 416)
MASTER = ROOT / "source-round-416x416" / "Layout.mc"


class TempRoot(unittest.TestCase):
    """A temporary root with a copy of the master and an overrides folder."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        (self.root / "source-round-416x416").mkdir()
        shutil.copyfile(MASTER, self.root / "source-round-416x416" / "Layout.mc")
        (self.root / "tools" / "layoutgen" / "overrides").mkdir(parents=True)

    def write_overrides(self, text: str, size: str = "360x360") -> None:
        overrides.path_for(self.root, size).write_text(text, encoding="utf-8")

    def edit_master(self, old: str, new: str) -> None:
        path = self.root / "source-round-416x416" / "Layout.mc"
        text = path.read_text(encoding="utf-8")
        self.assertIn(old, text)
        path.write_text(text.replace(old, new, 1), encoding="utf-8")

    def generate(self, size: str = "360x360"):
        return layoutgen.generate(self.root, size)

    def values(self, size: str = "360x360") -> dict:
        return layoutmc.values(layoutmc.parse(self.generate(size).text))

    def main(self, size: str = "360x360") -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = layoutgen.main(["generate.py", size], root=self.root)
        return code, out.getvalue(), err.getvalue()


class RoundHalfUp(unittest.TestCase):
    def test_ties_round_up_unlike_round(self):
        self.assertEqual(scaling.round_half_up(Fraction(45, 2)), 23)
        self.assertEqual(scaling.round_half_up(Fraction(225, 2)), 113)
        # Python's round() rounds a tie to even: the rule layoutgen avoids.
        self.assertEqual((round(Fraction(45, 2)), round(Fraction(225, 2))), (22, 112))

    def test_below_and_above_a_half(self):
        self.assertEqual(scaling.round_half_up(Fraction(449, 20)), 22)  # 22.45
        self.assertEqual(scaling.round_half_up(Fraction(451, 20)), 23)  # 22.55

    def test_exact_values(self):
        self.assertEqual(scaling.round_half_up(Fraction(44, 2)), 22)
        self.assertEqual(scaling.round_half_up(7), 7)

    def test_a_float_or_bool_raises(self):
        for bad in (22.5, True, "22"):
            with self.subTest(bad=bad), self.assertRaises(TypeError):
                scaling.round_half_up(bad)

    def test_exact_arithmetic_not_a_rounded_factor(self):
        # 63 x 45/52 = 54.52 -> 55; the rounded factor 0.865 gives 54.495 -> 54.
        self.assertEqual(scaling.scale_length(63, F360), 55)
        self.assertEqual(round(63 * 0.865), 54)

    def test_negative_length_fails(self):
        with self.assertRaises(ValueError):
            scaling.scale_length(-5, F360)

    def test_mirrored_offsets_stay_mirrored(self):
        # d = -26 and +26 from the center: 22.5 -> 23 on both sides.
        left = scaling.scale_position(208 - 26, 208, 180, F360)
        right = scaling.scale_position(208 + 26, 208, 180, F360)
        self.assertEqual((left, right), (157, 203))
        self.assertEqual(left + right, 2 * 180)
        # Rounding the absolute coordinates would not mirror: 157.5 and 202.5.
        absolute = (scaling.round_half_up(182 * F360), scaling.round_half_up(234 * F360))
        self.assertNotEqual(sum(absolute), 2 * 180)


class Rules(TempRoot):
    def test_each_rule_on_the_master_at_360(self):
        master = layoutmc.values(layoutmc.load(MASTER))
        v = self.values()
        self.assertEqual(v["TIME_SIZE"], 145)  # @len
        self.assertEqual((v["SCREEN_WIDTH"], v["SCREEN_HEIGHT"]), (360, 360))
        self.assertEqual(v["DATE_BASELINE_Y"], 74)  # @y
        self.assertEqual(v["LIP_PEN"], 3)  # @px
        self.assertEqual(v["TURN"], 360)  # @angle
        self.assertEqual(v["TICK_COUNT"], 15)  # @count
        self.assertEqual(v["AOD_OFFSETS"], master["AOD_OFFSETS"])

    def test_ties_move_away_from_the_center(self):
        self.edit_master("const STEPS_X = 70;", "const STEPS_X = 182;")
        self.edit_master("const IM_X = 346;", "const IM_X = 234;")
        v = self.values()
        self.assertEqual((v["STEPS_X"], v["IM_X"]), (157, 203))

    def test_mirrored_pair(self):
        v = self.values()
        self.assertEqual((v["STEPS_X"], v["IM_X"]), (61, 299))
        self.assertEqual(v["STEPS_X"] + v["IM_X"], 2 * v["CENTER_X"])

    def test_formulas_are_kept(self):
        result = self.generate()
        line = "    const CENTER_X = SCREEN_WIDTH / 2;"
        self.assertIn(line + "\n", result.text)
        const = layoutmc.parse(result.text)["CENTER_X"]
        self.assertTrue(const.formula)
        self.assertEqual(const.value, 180)

    def test_only_scaled_literal_lines_change(self):
        result = self.generate()
        header, _, body = result.text.partition("\n\n")
        self.assertTrue(all(line.startswith("// ") for line in header.split("\n")))
        self.assertTrue(body.startswith("import Toybox.Lang;"))
        master_lines = MASTER.read_text(encoding="utf-8").split("\n")
        body_lines = body.split("\n")
        self.assertEqual(len(body_lines), len(master_lines))
        consts = layoutmc.load(MASTER)
        scaled_lines = {c.line for c in consts.values() if c.tag in ("len", "x", "y")}
        changed = {i + 1 for i, (a, b) in enumerate(zip(master_lines, body_lines)) if a != b}
        self.assertLessEqual(changed, scaled_lines)
        self.assertEqual(len(changed), 67)
        self.assertEqual(result.scaled_count, len(scaled_lines))

    def test_output_loads_strictly(self):
        code, out, _ = self.main()
        self.assertEqual(code, 0)
        self.assertIn("360x360: wrote source-round-360x360/Layout.mc", out)
        layoutmc.load_size(self.root, "360x360")


class OverrideFiles(TempRoot):
    def test_no_file_means_none(self):
        self.assertIn("\n// Overrides: none.\n", self.generate().text)

    def test_overrides_are_applied_and_listed(self):
        self.write_overrides(
            '[layout]\nTEXT_SIZE = { value = 20, reason = "the readout fits" }')
        result = self.generate()
        self.assertEqual(layoutmc.values(layoutmc.parse(result.text))["TEXT_SIZE"], 20)
        self.assertIn("// Overrides (tools/layoutgen/overrides/round-360x360.toml):\n"
                      "// - TEXT_SIZE = 20 (scaled 21): the readout fits\n",
                      result.text)


class Errors(TempRoot):
    def assert_override_fails(self, toml: str, pattern: str):
        self.write_overrides(toml)
        with self.assertRaisesRegex(overrides.OverrideError, pattern):
            self.generate()

    def test_bad_entries(self):
        where = r"tools/layoutgen/overrides/round-360x360\.toml: "
        cases = {
            "unknown constant": ('[layout]\nFOO = { value = 1, reason = "r" }',
                                 r"\[layout\] FOO: unknown constant FOO"),
            "formula": ('[layout]\nCENTER_X = { value = 180, reason = "r" }',
                        r"CENTER_X: CENTER_X is a formula \(= SCREEN_WIDTH / 2\); "
                        r"override its inputs"),
            "array": ('[layout]\nAOD_OFFSETS = { value = 1, reason = "r" }',
                      r"AOD_OFFSETS: AOD_OFFSETS is an array: array overrides are not supported"),
            "screen": ('[layout]\nSCREEN_WIDTH = { value = 361, reason = "r" }',
                       r"\[layout\] SCREEN_WIDTH: .*never overridden"),
            "missing reason": ("[layout]\nTEXT_SIZE = { value = 75 }", r"TEXT_SIZE: the reason is missing"),
            "empty reason": ('[layout]\nTEXT_SIZE = { value = 75, reason = "  " }',
                             r"TEXT_SIZE: the reason must be a non-empty string"),
            "multi-line reason": ('[layout]\nTEXT_SIZE = { value = 75, reason = "a\\nb" }',
                                  r"TEXT_SIZE: the reason must be one line"),
            "bool value": ('[layout]\nTEXT_SIZE = { value = true, reason = "r" }',
                           r"TEXT_SIZE: the value must be an integer"),
            "string value": ('[layout]\nTEXT_SIZE = { value = "75", reason = "r" }',
                             r"TEXT_SIZE: the value must be an integer"),
            "missing value": ('[layout]\nTEXT_SIZE = { reason = "r" }', r"TEXT_SIZE: the value is missing"),
            "unknown table": ('[colors]\nA = { value = 1, reason = "r" }', r"\[colors\]: unknown table"),
            "unknown entry key": ('[layout]\nTEXT_SIZE = { value = 75, reason = "r", note = "n" }',
                                  r"TEXT_SIZE: unknown key 'note'"),
            "not a table": ("[layout]\nTEXT_SIZE = 75", r"TEXT_SIZE: an entry is a table"),
            "toml syntax": ("[layout\n", r""),
        }
        for what, (toml, pattern) in cases.items():
            with self.subTest(what):
                self.assert_override_fails(toml, where + r"(\[\w+\] )?" + pattern)

    def test_stale_layout_override(self):
        self.write_overrides('[layout]\nTEXT_SIZE = { value = 21, reason = "r" }')
        with self.assertRaisesRegex(overrides.OverrideError,
                                    r"TEXT_SIZE: stale override: TEXT_SIZE scales to 21"):
            self.generate()

    def test_an_override_file_for_the_master_fails(self):
        self.write_overrides('[layout]\nTEXT_SIZE = { value = 75, reason = "r" }', size="416x416")
        with self.assertRaisesRegex(overrides.OverrideError, r"never adjusted \(M2\)"):
            self.generate("416x416")

    def test_bad_targets(self):
        cases = {"416x416": r"the master is hand-written", "360x390": r"round screens only",
                 "360": r"a size is <W>x<H>", "0x0": r"a size is <W>x<H>",
                 "360x360x1": r"a size is <W>x<H>"}
        for size, pattern in cases.items():
            with self.subTest(size), self.assertRaisesRegex(layoutmc.LayoutError, pattern):
                self.generate(size)
        code, _, err = self.main("416x416")
        self.assertEqual(code, 2)
        self.assertIn("error: 416x416: the master is hand-written", err)

    def test_negative_length_in_the_master_fails(self):
        self.edit_master("const DATE_GAP = 8; // @len", "const DATE_GAP = -8; // @len")
        with self.assertRaisesRegex(layoutmc.LayoutError, r"DATE_GAP: a @len literal must not be negative"):
            self.generate()

    def test_scaled_array_fails(self):
        self.edit_master("const AOD_OFFSETS = [ // @px", "const AOD_OFFSETS = [ // @len")
        with self.assertRaisesRegex(layoutmc.LayoutError, r"AOD_OFFSETS: an array tagged @len is not supported"):
            self.generate()


class Idempotence(TempRoot):
    def test_a_second_run_changes_nothing(self):
        code, _, _ = self.main()
        self.assertEqual(code, 0)
        path = self.root / "source-round-360x360" / "Layout.mc"
        first = path.read_bytes()
        os.utime(path, ns=(1_000_000_000_000_000_000, 1_000_000_000_000_000_000))
        code, out, _ = self.main()
        self.assertEqual(code, 0)
        self.assertIn("360x360: unchanged", out)
        self.assertEqual(path.read_bytes(), first)
        self.assertEqual(path.stat().st_mtime_ns, 1_000_000_000_000_000_000)

    def test_no_date_or_version_in_the_output(self):
        text = self.generate().text
        self.assertIsNone(re.search(r"\b20\d\d-\d\d-\d\d\b|Python \d", text))


class Warnings(TempRoot):
    def test_a_halved_sum_warns(self):
        self.edit_master("const LIT_TICK_INNER_RADIUS = 190; // @len",
                         "const LIT_TICK_INNER_RADIUS = 190; // @len\n"
                         "    const LIP_MIDPOINT = (WELL_RADIUS + LIT_TICK_INNER_RADIUS) / 2;")
        warnings = self.generate().warnings
        self.assertTrue(any(w.startswith("warning: LIP_MIDPOINT = ")
                            and "323 / 2 truncates" in w for w in warnings), warnings)

    def test_warnings_go_to_stderr_not_failure(self):
        code, _, err = self.main("361x361")
        self.assertEqual(code, 0)
        self.assertIn("warning: CENTER_X", err)


if __name__ == "__main__":
    unittest.main()

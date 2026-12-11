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
fontroles = layoutgen.fontroles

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

    def test_font_tie(self):
        self.assertEqual(scaling.scale_font(26, F360), 23)  # 22.5 -> 23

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
        # @len, scaled
        self.assertEqual(v["BAND_H"], 76)
        self.assertEqual((v["SCREEN_WIDTH"], v["SCREEN_HEIGHT"]), (360, 360))
        # @x / @y, scaled from the center
        self.assertEqual(v["LEFT_FIELD_Y"], 218)
        # copied: @px, @angle, @count, arrays
        self.assertEqual(v["WELL"], 6)
        self.assertEqual(v["BATTERY_FIRST"], -34)
        self.assertEqual(v["BEZEL_TICKS"], 60)
        self.assertEqual(v["V1_AOD_OFFSETS"], master["V1_AOD_OFFSETS"])

    def test_ties_move_away_from_the_center(self):
        v = self.values()
        self.assertEqual(v["BAND_Y"], 67)                  # 130 above: 112.5 -> 113
        self.assertEqual(v["BOTTOM_GOAL_MAX_RIGHT"], 248)  # 78 right: 67.5 -> 68

    def test_mirrored_pair(self):
        v = self.values()
        self.assertEqual((v["LEFT_FIELD_X"], v["RIGHT_FIELD_X"]), (76, 284))
        self.assertEqual(v["LEFT_FIELD_X"] + v["RIGHT_FIELD_X"], 2 * v["CENTER_X"])

    def test_formulas_are_kept(self):
        result = self.generate()
        line = "    const LEFT_RING_RADIUS = LEFT_FIELD_RADIUS - LEFT_RING_PEN / 2;"
        self.assertIn(line + "\n", result.text)
        const = layoutmc.parse(result.text)["LEFT_RING_RADIUS"]
        self.assertTrue(const.formula)
        self.assertEqual(const.value, 30)  # 33 - 6 / 2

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
        self.assertEqual(len(changed), 113)
        self.assertEqual(result.scaled_count, len(scaled_lines))

    def test_output_loads_strictly(self):
        code, out, _ = self.main()
        self.assertEqual(code, 0)
        self.assertIn("360x360: wrote source-round-360x360/Layout.mc", out)
        layoutmc.load_size(self.root, "360x360")


class OverrideFiles(TempRoot):
    def test_no_file_means_none(self):
        self.assertIn("\n// Overrides: none.\n", self.generate().text)
        self.assertEqual(layoutgen.font_sizes(self.root, "360x360")["NumberMedium"], 23)

    def test_overrides_are_applied_and_listed(self):
        self.write_overrides(
            "[layout]\n"
            'BATTERY_INSET = { value = 23, reason = "the bar clears the band rim" }\n'
            "[fonts]\n"
            'NumberMedium = { value = 22, reason = "three digits fit the ring" }\n')
        result = self.generate()
        self.assertEqual(layoutmc.values(layoutmc.parse(result.text))["BATTERY_INSET"], 23)
        self.assertIn("// Overrides (tools/layoutgen/overrides/round-360x360.toml):\n"
                      "// - BATTERY_INSET = 23 (scaled 24): the bar clears the band rim\n"
                      "// - font NumberMedium = 22 px (scaled 23 px): three digits fit the ring\n",
                      result.text)
        sizes = layoutgen.font_sizes(self.root, "360x360")
        self.assertEqual(sizes["NumberMedium"], 22)
        self.assertEqual(sizes["NumberLarge"], 42)  # 48 x 45/52 = 41.5 -> 42

    def test_master_font_sizes(self):
        self.assertEqual(layoutgen.font_sizes(self.root, "416x416"), fontroles.FONT_SIZES)


class Errors(TempRoot):
    def assert_override_fails(self, toml: str, pattern: str):
        self.write_overrides(toml)
        with self.assertRaisesRegex(overrides.OverrideError, pattern):
            self.generate()
        # The fonts' path checks the same file.
        with self.assertRaisesRegex(overrides.OverrideError, pattern):
            layoutgen.font_sizes(self.root, "360x360")

    def test_bad_entries(self):
        where = r"tools/layoutgen/overrides/round-360x360\.toml: "
        cases = {
            "unknown constant": ('[layout]\nFOO = { value = 1, reason = "r" }',
                                 r"\[layout\] FOO: unknown constant FOO"),
            "unknown role": ('[fonts]\nHuge = { value = 40, reason = "r" }',
                             r"\[fonts\] Huge: unknown role Huge"),
            "icons": ('[fonts]\nIcons = { value = 20, reason = "r" }',
                      r"\[fonts\] Icons: .*override ICON_SIZE in \[layout\]"),
            "formula": ('[layout]\nLEFT_RING_RADIUS = { value = 30, reason = "r" }',
                        r"LEFT_RING_RADIUS: LEFT_RING_RADIUS is a formula \(= LEFT_FIELD_RADIUS - LEFT_RING_PEN / 2\); "
                        r"override its inputs"),
            "array": ('[layout]\nV1_AOD_OFFSETS = { value = 1, reason = "r" }',
                      r"V1_AOD_OFFSETS: V1_AOD_OFFSETS is an array: array overrides are not supported"),
            "screen": ('[layout]\nSCREEN_WIDTH = { value = 361, reason = "r" }',
                       r"\[layout\] SCREEN_WIDTH: .*never overridden"),
            "missing reason": ("[layout]\nBAND_H = { value = 75 }", r"BAND_H: the reason is missing"),
            "empty reason": ('[layout]\nBAND_H = { value = 75, reason = "  " }',
                             r"BAND_H: the reason must be a non-empty string"),
            "multi-line reason": ('[layout]\nBAND_H = { value = 75, reason = "a\\nb" }',
                                  r"BAND_H: the reason must be one line"),
            "bool value": ('[layout]\nBAND_H = { value = true, reason = "r" }',
                           r"BAND_H: the value must be an integer"),
            "string value": ('[layout]\nBAND_H = { value = "75", reason = "r" }',
                             r"BAND_H: the value must be an integer"),
            "missing value": ('[layout]\nBAND_H = { reason = "r" }', r"BAND_H: the value is missing"),
            "unknown table": ('[colors]\nA = { value = 1, reason = "r" }', r"\[colors\]: unknown table"),
            "unknown entry key": ('[layout]\nBAND_H = { value = 75, reason = "r", note = "n" }',
                                  r"BAND_H: unknown key 'note'"),
            "not a table": ("[layout]\nBAND_H = 75", r"BAND_H: an entry is a table"),
            "font size": ('[fonts]\nGoal = { value = 0, reason = "r" }', r"Goal: a font size must be"),
            "stale font": ('[fonts]\nNumberMedium = { value = 23, reason = "r" }',
                           r"NumberMedium: stale override: NumberMedium scales to 23 px already"),
            "toml syntax": ("[layout\n", r""),
        }
        for what, (toml, pattern) in cases.items():
            with self.subTest(what):
                self.assert_override_fails(toml, where + r"(\[\w+\] )?" + pattern)

    def test_stale_layout_override(self):
        self.write_overrides('[layout]\nBATTERY_INSET = { value = 24, reason = "r" }')
        with self.assertRaisesRegex(overrides.OverrideError,
                                    r"BATTERY_INSET: stale override: BATTERY_INSET scales to 24"):
            self.generate()

    def test_an_override_file_for_the_master_fails(self):
        self.write_overrides('[layout]\nBAND_H = { value = 75, reason = "r" }', size="416x416")
        with self.assertRaisesRegex(overrides.OverrideError, r"never adjusted \(M2\)"):
            layoutgen.font_sizes(self.root, "416x416")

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
        self.edit_master("const BOTTOM_GOAL_GAP = 5; // @len", "const BOTTOM_GOAL_GAP = -5; // @len")
        with self.assertRaisesRegex(layoutmc.LayoutError, r"BOTTOM_GOAL_GAP: a @len literal must not be negative"):
            self.generate()

    def test_scaled_array_fails(self):
        self.edit_master("const V1_AOD_OFFSETS = [ // @px", "const V1_AOD_OFFSETS = [ // @len")
        with self.assertRaisesRegex(layoutmc.LayoutError, r"V1_AOD_OFFSETS: an array tagged @len is not supported"):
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
    def test_odd_icon_size_halved_warns(self):
        warnings = self.generate().warnings
        self.assertTrue(any(w.startswith("warning: LEFT_ICON_X = ") and "21 / 2 truncates" in w
                            for w in warnings), warnings)
        self.assertTrue(any(w.startswith("warning: BAND_X = ") and "249 / 2" in w for w in warnings))
        self.assertTrue(any(w.startswith("warning: BOTTOM_RADIUS = ") and "35 / 2" in w
                            for w in warnings))

    def test_a_halved_sum_warns(self):
        # At 390, V1_DISC_INSET 14 -> 13.125 -> 13: (182 + 195) / 2 truncates.
        warnings = self.generate("390x390").warnings
        self.assertTrue(any(w.startswith("warning: EDGE_MASK_RADIUS = ") and "377 / 2" in w
                            for w in warnings), warnings)

    def test_warnings_go_to_stderr_not_failure(self):
        code, _, err = self.main()
        self.assertEqual(code, 0)
        self.assertIn("warning: LEFT_ICON_X", err)


if __name__ == "__main__":
    unittest.main()

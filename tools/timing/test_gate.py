import contextlib
import io
import tempfile
import unittest
from pathlib import Path

import gate
from summary import read

FIXTURES = Path(__file__).with_name("fixtures")
B0 = [FIXTURES / "gate-b0-1.log", FIXTURES / "gate-b0-2.log"]
# A real A/A self-test (the same PRG as B0 and branch, fr265, 5 loads per
# run), round 1: it once printed "fail (wake)" from one branch run.
AA_B0 = [FIXTURES / "gate-aa-b0-1.log", FIXTURES / "gate-aa-b0-2.log"]
AA_BRANCH = [FIXTURES / "gate-aa-branch.log"]


def fixtures(*names: str) -> list[Path]:
    return [FIXTURES / name for name in names]


def rows_for(*branch: str, b0: list[Path] = B0) -> dict[str, gate.Row]:
    rows = gate.compare([read(p) for p in b0], [read(p) for p in fixtures(*branch)])
    return {row.kind: row for row in rows}


def run_main(*branch: str) -> tuple[int, str]:
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        status = gate.main(["--b0", *map(str, B0), "--branch", *map(str, fixtures(*branch))])
    return status, out.getvalue()


class VerdictTest(unittest.TestCase):
    def test_the_per_second_update_is_held_to_the_limit_alone(self):
        # Inside the band and a single run, yet over 10%: a strict kind fails.
        self.assertEqual(gate.verdict("update", 10.5, [120], 130), "fail")
        self.assertEqual(gate.verdict("update+frame", 10.5, [120], 130), "fail")

    def test_other_kinds_need_every_branch_run_above_the_band(self):
        self.assertEqual(gate.verdict("minute", 10.5, [131, 140], 130), "fail")
        self.assertEqual(gate.verdict("minute", 10.5, [131, 120], 130), "near")
        self.assertEqual(gate.verdict("minute", 10.5, [120, 120], 130), "near")

    def test_other_kinds_with_one_branch_run_are_at_most_near(self):
        self.assertEqual(gate.verdict("minute", 60.0, [200], 130), "near")
        self.assertEqual(gate.verdict("wake", 60.0, [52], 33), "near")

    def test_near_starts_three_points_under_the_limit(self):
        self.assertEqual(gate.verdict("update", 7.0, [100], 100), "pass")
        self.assertEqual(gate.verdict("update", 7.1, [100], 100), "near")
        self.assertEqual(gate.verdict("update", 10.0, [100], 100), "near")
        self.assertEqual(gate.verdict("update", 10.1, [100], 100), "fail")
        self.assertEqual(gate.verdict("minute", 7.1, [100, 100], 100), "near")

    def test_faster_passes(self):
        self.assertEqual(gate.verdict("update", -20.0, [80], 100), "pass")

    def test_change_from_a_zero_median(self):
        self.assertEqual(gate.change_percent(0, 0), 0.0)
        self.assertEqual(gate.change_percent(0, 1), float("inf"))
        self.assertEqual(gate.change_percent(50, 55), 10.0)


class CompareTest(unittest.TestCase):
    def test_pooled_median_and_band_of_the_b0_runs(self):
        row = rows_for("gate-branch-pass.log")["minute"]

        self.assertEqual((row.b0_n, row.b0_median), (6, 115.0))
        self.assertEqual((row.band_low, row.band_high), (100.0, 130.0))
        self.assertEqual((row.branch_n, row.branch_median), (3, 114.0))
        self.assertEqual(row.branch_run_medians, [114.0])

    def test_pass(self):
        rows = rows_for("gate-branch-pass.log")

        self.assertEqual({r.verdict for r in rows.values()}, {"pass"})
        self.assertEqual(rows["update"].b0_median, 102.0)

    def test_one_branch_run_over_the_band_is_near_for_a_non_strict_kind(self):
        rows = rows_for("gate-branch-fail.log")

        self.assertEqual(rows["update"].verdict, "fail")
        self.assertEqual(rows["update+frame"].verdict, "fail")
        self.assertEqual(rows["minute"].verdict, "near")
        self.assertEqual(rows["aod"].verdict, "pass")

    def test_two_branch_runs_over_the_limit_and_the_band_fail(self):
        rows = rows_for("gate-branch-fail.log", "gate-branch-fail.log")

        self.assertEqual(rows["minute"].branch_run_medians, [140.0, 140.0])
        self.assertEqual(rows["minute"].verdict, "fail")
        self.assertEqual(rows["update"].verdict, "fail")
        self.assertEqual(rows["aod"].verdict, "pass")

    def test_one_run_above_and_one_inside_the_band_is_not_a_fail(self):
        rows = rows_for("gate-branch-fail.log", "gate-branch-near.log")

        self.assertGreater(rows["minute"].change, gate.LIMIT)
        self.assertEqual(rows["minute"].verdict, "near")
        rows = rows_for("gate-branch-fail.log", "gate-branch-pass.log")
        self.assertEqual(rows["minute"].verdict, "near")

    def test_near_inside_the_band_or_close_to_the_limit(self):
        rows = rows_for("gate-branch-near.log")

        self.assertGreater(rows["minute"].change, gate.LIMIT)
        self.assertEqual(rows["minute"].verdict, "near")
        self.assertEqual(rows["update"].verdict, "near")
        self.assertEqual(rows["aod"].verdict, "pass")

    def test_strict_kinds_are_judged_on_the_pooled_median(self):
        # One fast and one slow branch run: the pool decides, not each run
        # (the slow run alone is +14.7%, the fast one +1.0%).
        rows = rows_for("gate-branch-fail.log", "gate-branch-pass.log")

        self.assertEqual(rows["update"].branch_run_medians, [117.0, 103.0])
        self.assertEqual(rows["update"].branch_median, 114.5)
        self.assertEqual(rows["update"].verdict, "fail")

    def test_a_kind_missing_on_either_side_is_left_out(self):
        rows = rows_for("gate-branch-pass.log")

        self.assertNotIn("wake", rows)
        self.assertNotIn("first", rows)


class SelfTestTest(unittest.TestCase):
    def test_an_a_a_round_one_is_not_a_fail(self):
        # The same PRG on both sides: wake read 52.0 against a band of
        # 32.0..33.0 in one run. One branch run cannot fail such a kind.
        rows = rows_for("gate-aa-branch.log", b0=AA_B0)

        self.assertEqual(rows["wake"].verdict, "near")
        self.assertEqual((rows["wake"].band_low, rows["wake"].band_high), (32.0, 33.0))
        self.assertEqual(rows["wake"].branch_run_medians, [52.0])
        self.assertNotIn("fail", {r.verdict for r in rows.values()})

    def test_the_main_exit_code_is_near(self):
        out = io.StringIO()
        argv = ["--b0", *map(str, AA_B0), "--branch", *map(str, AA_BRANCH)]
        with contextlib.redirect_stdout(out):
            status = gate.main(argv)

        self.assertEqual(status, 3)
        self.assertTrue(out.getvalue().rstrip().splitlines()[-1].startswith("gate: near ("))


class MainTest(unittest.TestCase):
    def test_exit_codes(self):
        self.assertEqual(run_main("gate-branch-pass.log")[0], 0)
        self.assertEqual(run_main("gate-branch-near.log")[0], 3)
        self.assertEqual(run_main("gate-branch-fail.log")[0], 1)

    def test_a_confirmed_non_strict_fail_is_named(self):
        status, text = run_main("gate-branch-fail.log", "gate-branch-fail.log")

        self.assertEqual(status, 1)
        self.assertIn("minute", text)
        self.assertTrue(text.rstrip().splitlines()[-1].startswith("gate: fail (update"))
        self.assertIn("minute", text.rstrip().splitlines()[-1])

    def test_the_table_lists_each_branch_run(self):
        _, text = run_main("gate-branch-fail.log", "gate-branch-pass.log")

        self.assertIn("117.0, 103.0", text)

    def test_no_kind_in_common(self):
        with tempfile.TemporaryDirectory() as tmp:
            empty = Path(tmp) / "empty.log"
            empty.write_text("no timing lines here\n")
            with contextlib.redirect_stderr(io.StringIO()):
                status = gate.main(["--b0", str(B0[0]), "--branch", str(empty)])
        self.assertEqual(status, 2)


if __name__ == "__main__":
    unittest.main()

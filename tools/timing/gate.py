"""Compares a branch's timing logs with the baseline B0's (Q74).

Usage: gate.py --b0 <B0 log> [<B0 log> ...] --branch <branch log> [<branch log> ...]

The logs come from scripts/timing-sim.sh; scripts/timing-gate.sh runs B0, the
branch and B0 again in one session (round 1), and when that is not a pass the
branch and B0 once more (round 2), and calls this over every log it has. Give
one log per run, B0 logs after --b0 and branch logs after --branch. Per kind
(the kinds of summary.py that both sides have readings for) it prints the B0
readings' count and pooled median, the B0 band (the lowest and highest median
of the single B0 runs, the noise of the session), the branch's count, pooled
median and the median of each branch run, the change of the pooled medians in
percent and a verdict:

  fail  the per-second update (kind update or update+frame, the STRICT kinds)
        is more than 10% slower by pooled median; any other kind is more than
        10% slower by pooled median, every branch run's median is above the
        top of the B0 band, and there are at least 2 branch runs (a rerun
        confirmed it)
  near  not a fail, but more than 7% slower by pooled median, or a kind that
        is more than 10% slower and not confirmed (one branch run, or a
        branch run inside the band): run another round
  pass  otherwise

Exit codes: 0 every kind passes, 1 a kind fails, 3 no kind fails but a kind
is near, 2 bad usage or no kind in common.
"""

from __future__ import annotations

import argparse
import statistics
import sys
from dataclasses import dataclass
from pathlib import Path

# Run as `python3 -I`, the script's own folder is not on the path.
sys.path.insert(0, str(Path(__file__).resolve().parent))

from summary import KINDS, SPLIT, Log, read  # noqa: E402

LIMIT = 10.0   # percent slower by median
NEAR = 3.0     # points under the limit that still ask for another round
# The kinds held to the limit alone, with no allowance for the band: the
# per-second update (Q74's noise rule).
STRICT = {"update", "update+frame"}
# The compared kinds in the order summary.py prints them.
COMPARED = KINDS[:1] + SPLIT + KINDS[1:]


@dataclass
class Row:
    kind: str
    b0_n: int
    b0_median: float
    band_low: float
    band_high: float
    branch_n: int
    branch_median: float          # pooled over the branch runs
    branch_run_medians: list[float]
    change: float   # percent, branch against the pooled B0 median
    verdict: str


def change_percent(base: float, other: float) -> float:
    if base == 0:
        return 0.0 if other == 0 else float("inf")
    return (other - base) / base * 100


def verdict(kind: str, change: float, branch_run_medians: list[float], band_high: float) -> str:
    if change > LIMIT:
        if kind in STRICT:
            return "fail"
        # Any other kind fails only when a rerun confirms it: at least two
        # branch runs, all of them above the top of the B0 band.
        if len(branch_run_medians) >= 2 and all(m > band_high for m in branch_run_medians):
            return "fail"
        return "near"
    if change > LIMIT - NEAR:
        return "near"
    return "pass"


def compare(b0_runs: list[Log], branch_runs: list[Log]) -> list[Row]:
    rows = []
    for kind in COMPARED:
        pooled = [v for run in b0_runs for v in run.readings.get(kind, [])]
        branch_pooled = [v for run in branch_runs for v in run.readings.get(kind, [])]
        if not pooled or not branch_pooled:
            continue
        medians = [statistics.median(run.readings[kind]) for run in b0_runs if run.readings.get(kind)]
        branch_medians = [statistics.median(run.readings[kind])
                          for run in branch_runs if run.readings.get(kind)]
        b0_median = statistics.median(pooled)
        branch_median = statistics.median(branch_pooled)
        change = change_percent(b0_median, branch_median)
        rows.append(Row(kind, len(pooled), b0_median, min(medians), max(medians),
                        len(branch_pooled), branch_median, branch_medians, change,
                        verdict(kind, change, branch_medians, max(medians))))
    return rows


def format_rows(rows: list[Row]) -> str:
    runs = [", ".join(f"{m:.1f}" for m in r.branch_run_medians) for r in rows]
    width = max([len("br runs")] + [len(x) for x in runs])
    lines = [f"{'kind':<14} {'B0 n':>5} {'B0 med':>7} {'B0 band':>14} "
             f"{'br n':>5} {'br med':>7} {'br runs':<{width}} {'change':>8}  verdict"]
    for r, run_text in zip(rows, runs):
        band = f"{r.band_low:.1f}..{r.band_high:.1f}"
        lines.append(f"{r.kind:<14} {r.b0_n:>5} {r.b0_median:>7.1f} {band:>14} "
                     f"{r.branch_n:>5} {r.branch_median:>7.1f} {run_text:<{width}} "
                     f"{r.change:>+7.1f}%  {r.verdict}")
    return "\n".join(lines)


def overall(rows: list[Row]) -> tuple[int, str]:
    failed = [r.kind for r in rows if r.verdict == "fail"]
    near = [r.kind for r in rows if r.verdict == "near"]
    if failed:
        return 1, "gate: fail (" + ", ".join(failed) + ")"
    if near:
        return 3, "gate: near (" + ", ".join(near) + ")"
    return 0, "gate: pass"


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Q74's timing gate: the branch's runs against B0's runs.")
    parser.add_argument("--b0", required=True, nargs="+", type=Path, help="B0 timing logs, one per run")
    parser.add_argument("--branch", required=True, nargs="+", type=Path,
                        help="the branch's timing logs, one per run")
    args = parser.parse_args(argv)
    rows = compare([read(p) for p in args.b0], [read(p) for p in args.branch])
    if not rows:
        print("error: no timing kind has readings in both the B0 logs and the branch logs",
              file=sys.stderr)
        return 2
    print(format_rows(rows))
    status, line = overall(rows)
    print(line)
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

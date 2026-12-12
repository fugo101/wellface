"""Check the Wellface 2 draw counts for a complete capture set on one device."""

from __future__ import annotations

import argparse
import re
import runpy
from pathlib import Path

SCENARIOS = runpy.run_path(str(Path(__file__).with_name("scenarios.py")))
GOLDEN = SCENARIOS["ROOT"] / "tests-round-416x416" / "GoldenValues.mc"
Counts = tuple[int, int, int]
REPORT = re.compile(r"capture: draws static=(\d+) minute=(\d+) second=(\d+)\n"
                    r"capture: budget static=(\d+) minute=(\d+) second=(\d+)\n?")


def compare_counts(report: str, adjusted: Counts | None) -> list[str]:
    match = REPORT.fullmatch(report)
    if match is None:
        return ["expected one renderer tally followed by one FaceModel budget"]
    static, minute, second, model_static, model_minute, model_second = map(int, match.groups())
    actual = (static, minute, second)
    model = (model_static, model_minute, model_second)
    errors = []
    if actual != model:
        errors.append(f"renderer {actual} differs from FaceModel {model}")
    if adjusted is not None and actual != adjusted:
        errors.append(f"renderer {actual} differs from goldengen {adjusted}")
    return errors


def adjusted_goldens() -> dict[str, Counts]:
    # gen-golden.sh already checks the raw spec totals and applies the Q74 rules.
    entries = re.findall(
        r'function draw_budget_(\w+)\(\)[^\n]+\{\s*return\s*\{\s*'
        r'"adjusted"\s*=>\s*"D\((\d+),(\d+),(\d+)\)"',
        GOLDEN.read_text(),
    )
    return {key: (int(static), int(minute), int(second)) for key, static, minute, second in entries}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("device", choices=SCENARIOS["DEVICE_SIZES"])
    args = parser.parse_args()
    frames = SCENARIOS["capture_set"](SCENARIOS["read_spec"](), args.device)
    master = SCENARIOS["DEVICE_SIZES"][args.device] == 416
    goldens = adjusted_goldens() if master else {}
    failed = 0
    for theme, frame, _ in frames:
        capture = args.out / args.device / theme / f"{frame}.draws"
        key = f"{theme}_{frame.replace('-', '_')}"
        try:
            expected = goldens[key] if master else None
            errors = compare_counts(capture.read_text(), expected)
        except KeyError:
            errors = ["adjusted goldengen budget is missing"]
        except OSError as error:
            errors = [error.strerror]
        if errors:
            print(f"{capture}: {'; '.join(errors)}")
            failed += 1
    print(f"{args.device}: {len(frames) - failed}/{len(frames)} draw budgets match")
    return int(failed > 0 or not frames)


if __name__ == "__main__":
    raise SystemExit(main())

"""Compares every constant of two Layout.mc files.

    python3 -I tools/layoutgen/compare_layouts.py OLD NEW

Reads OLD with the tag rules off (it may predate them) and NEW with them on,
then prints one row per OLD constant (old value, new value, same or DIFF),
the constants NEW adds with their tags, and the ones it removes. Exits 1 on
any DIFF or removed constant. Standard library only.
"""

from __future__ import annotations

import importlib.util
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("layoutmc", ROOT / "tools" / "layoutgen" / "layoutmc.py")
layoutmc = importlib.util.module_from_spec(_spec)
# Registered first: its dataclass looks its module up while it is built.
sys.modules["layoutmc"] = layoutmc
_spec.loader.exec_module(layoutmc)


def main(argv: list[str]) -> int:
    if len(argv) != 3:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    old = layoutmc.load(argv[1], strict=False)
    new = layoutmc.load(argv[2], strict=True)
    width = max(len(n) for n in [*old, *new])

    def show(value) -> str:
        return str(value).replace(" ", "")

    diffs = 0
    print(f"{'constant':<{width}}  {'old':>8}  {'new':>8}  result  new form")
    for name, c in old.items():
        if name not in new:
            continue
        n = new[name]
        same = c.value == n.value
        diffs += not same
        form = f"= {n.expr}" if n.formula else f"@{n.tag}"
        if isinstance(c.value, list):
            print(f"{name:<{width}}  {'(array)':>8}  {'(array)':>8}  "
                  f"{'same' if same else 'DIFF':<6}  {form if n.formula else '@' + n.tag}")
            if not same:
                print(f"    old {show(c.value)}\n    new {show(n.value)}")
        else:
            print(f"{name:<{width}}  {c.value:>8}  {n.value:>8}  {'same' if same else 'DIFF':<6}  {form}")

    added = [n for n in new.values() if n.name not in old]
    removed = [name for name in old if name not in new]
    print(f"\nNew constants ({len(added)}):")
    for n in added:
        form = f"= {n.expr}" if n.formula else f"@{n.tag}"
        print(f"  {n.name:<{width}}  {show(n.value):>8}  {form}")
    print(f"\nRemoved constants ({len(removed)}):")
    for name in removed:
        print(f"  {name}")

    kept = len(old) - len(removed)
    formulas = sum(1 for n in new.values() if n.formula)
    print(f"\n{kept} of {len(old)} old constants compared: {kept - diffs} same, {diffs} DIFF; "
          f"{len(removed)} removed, {len(added)} added. "
          f"New file: {len(new)} constants, {formulas} formulas, {len(new) - formulas} tagged literals.")
    return 1 if diffs or removed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

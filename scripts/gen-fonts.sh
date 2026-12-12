#!/usr/bin/env bash
# Usage: scripts/gen-fonts.sh [<W>x<H>...]
# Regenerates the bitmap fonts and glyph-width tables for the given sizes,
# or for every source-round-<W>x<H>/Layout.mc when no size is given.
# Verifies the pinned Saira sources and uses the pinned Python dependencies.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PYTHON="${PYTHON:-python3.15}"
VENV="$ROOT/.venv"
REQS="$ROOT/tools/fontgen/requirements.txt"

die() { echo "error: $*" >&2; exit 2; }

# Every size in the tree.
tree_sizes=()
shopt -s nullglob
for layout in "$ROOT"/source-round-*x*/Layout.mc; do
    dir="${layout%/Layout.mc}"
    tree_sizes+=("${dir##*/source-round-}")
done
shopt -u nullglob

sizes=()
for size in "$@"; do
    [[ $size =~ ^[1-9][0-9]*x[1-9][0-9]*$ ]] || die "a size is <W>x<H>, for example 416x416: $size"
    [[ -f "$ROOT/source-round-$size/Layout.mc" ]] \
        || die "source-round-$size/Layout.mc not found (scripts/gen-size.sh $size creates it)"
    sizes+=("$size")
done
if [[ ${#sizes[@]} -eq 0 ]]; then
    sizes=("${tree_sizes[@]+"${tree_sizes[@]}"}")
fi
[[ ${#sizes[@]} -gt 0 ]] || die "no source-round-<W>x<H>/Layout.mc found"
"$ROOT/scripts/get-design-fonts.sh"

if [[ ! -x "$VENV/bin/python" ]]; then
    command -v "$PYTHON" >/dev/null || die "$PYTHON not found (set PYTHON=...)"
    "$PYTHON" -m venv "$VENV"
    "$VENV/bin/python" -m pip install --quiet --upgrade pip
fi
# Every run, so the venv follows the pins in requirements.txt.
"$VENV/bin/python" -m pip install --quiet -r "$REQS"

for size in "${sizes[@]}"; do
    "$VENV/bin/python" -I "$ROOT/tools/fontgen/generate.py" "$size"
done

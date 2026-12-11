#!/usr/bin/env bash
# Usage: scripts/gen-contours.sh [<W>x<H>...]
# Regenerates the contour texture's pieces (tools/contourgen/generate.py) for
# the given screen sizes, or with no argument for every size in the tree
# (each source-round-<W>x<H>/Layout.mc): resources-round-<W>x<H>/contours/
# contours.json and contours.xml, from the design's contour lines and that
# Layout.mc's field geometry and contour parameters (CONTOUR_*), and
# source-round-<W>x<H>/ContourCounts.mc, the table's last line and segment
# count. Run it after any change to the wells, rims, the background disc or
# the CONTOUR_* values (scripts/gen-size.sh runs it for you).
# tests/v1/ContourTest.mc fails until it is run. Standard library only, no network.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PYTHON="${PYTHON:-python3.15}"
command -v "$PYTHON" >/dev/null || { echo "error: $PYTHON not found (set PYTHON=...)" >&2; exit 2; }

sizes=()
if [[ $# -gt 0 ]]; then
    for size in "$@"; do
        [[ $size =~ ^[1-9][0-9]*x[1-9][0-9]*$ ]] \
            || { echo "error: a size is <W>x<H>, for example 416x416: $size" >&2; exit 2; }
        [[ -f "$ROOT/source-round-$size/Layout.mc" ]] \
            || { echo "error: source-round-$size/Layout.mc not found (scripts/gen-size.sh $size creates it)" >&2; exit 2; }
        sizes+=("$size")
    done
else
    shopt -s nullglob
    for layout in "$ROOT"/source-round-*x*/Layout.mc; do
        dir="${layout%/Layout.mc}"
        sizes+=("${dir##*/source-round-}")
    done
    shopt -u nullglob
fi
[[ ${#sizes[@]} -gt 0 ]] || { echo "error: no source-round-<W>x<H>/Layout.mc found" >&2; exit 2; }

for size in "${sizes[@]+"${sizes[@]}"}"; do
    "$PYTHON" -I "$ROOT/tools/contourgen/generate.py" "$size"
done

#!/usr/bin/env bash
# Regenerates the contour texture's pieces (tools/contourgen/generate.py) for
# every screen size in the tree: for each source-round-<W>x<H>/Layout.mc,
# resources-round-<W>x<H>/contours/contours.json and contours.xml, from the
# design's contour lines and that Layout.mc's field geometry and contour
# parameters (CONTOUR_*), and source-round-<W>x<H>/ContourCounts.mc, the
# table's last line and segment count. Run it after any change to the wells,
# rims, the background disc or the CONTOUR_* values; tests/ContourTest.mc
# fails until it is run. Standard library only, no network.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PYTHON="${PYTHON:-python3.15}"
command -v "$PYTHON" >/dev/null || { echo "error: $PYTHON not found (set PYTHON=...)" >&2; exit 2; }

shopt -s nullglob
found=0
for layout in "$ROOT"/source-round-*x*/Layout.mc; do
    dir="${layout%/Layout.mc}"
    size="${dir##*/source-round-}"
    "$PYTHON" -I "$ROOT/tools/contourgen/generate.py" "$size"
    found=$((found + 1))
done
[[ $found -gt 0 ]] || { echo "error: no source-round-<W>x<H>/Layout.mc found" >&2; exit 2; }

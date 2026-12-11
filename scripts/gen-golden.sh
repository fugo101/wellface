#!/usr/bin/env bash
# Usage: scripts/gen-golden.sh [--out <file>] [--snapshots-out <file>]
# Regenerates the Wellface 2 golden values, tests-round-416x416/GoldenValues.mc,
# with the golden exporter (tools/goldengen/generate.py): it runs the design,
# design/wellface-2/generate.py, for every 416x416 catalog frame with only its
# measure() swapped for the generated bitmap fonts' advances, and writes one
# function per section and frame (grammar: tools/goldengen/README.md). It also
# writes catalog/CatalogSnapshots.mc, the catalog's snapshots at both sizes,
# which only the test and capture builds compile. Run it after a change to the
# design, to the bitmap fonts or to tools/goldengen/, and commit the output;
# scripts/check-generated.sh fails until you do. --out and --snapshots-out
# write the files elsewhere (scripts/check-generated.sh uses them).
#
# Fetches the design fonts first when they are missing
# (scripts/get-design-fonts.sh, which then needs the network), and creates the
# gitignored .venv with the pinned fontTools and Pillow
# (tools/fontgen/requirements.txt) when there is none, like
# scripts/gen-fonts.sh. Two runs give the same bytes.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PYTHON="${PYTHON:-python3.15}"
VENV="$ROOT/.venv"

die() { echo "error: $*" >&2; exit 2; }

"$ROOT/scripts/get-design-fonts.sh" >/dev/null

if [[ ! -x "$VENV/bin/python" ]]; then
    command -v "$PYTHON" >/dev/null || die "$PYTHON not found (set PYTHON=...)"
    "$PYTHON" -m venv "$VENV"
    "$VENV/bin/python" -m pip install --quiet --upgrade pip
    "$VENV/bin/python" -m pip install --quiet -r "$ROOT/tools/fontgen/requirements.txt"
fi

"$VENV/bin/python" -I "$ROOT/tools/goldengen/generate.py" "$@"

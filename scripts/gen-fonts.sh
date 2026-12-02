#!/usr/bin/env bash
# Regenerates the bitmap fonts and glyph-width tables (tools/fontgen/generate.py)
# for every screen size in the tree: for each source-round-<W>x<H>/Layout.mc,
# resources-round-<W>x<H>/fonts/ and source-round-<W>x<H>/FontCatalog.mc, plus
# the OFL texts in licenses/. Downloads the source fonts fresh from Google
# Fonts (once per size), so it needs the network; set GOOGLE_FONTS_COMMIT to
# read every size from the same google/fonts commit.
# Creates the gitignored .venv on first run and keeps it on the pinned requirements.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PYTHON="${PYTHON:-python3.15}"
VENV="$ROOT/.venv"
REQS="$ROOT/tools/fontgen/requirements.txt"

if [[ ! -x "$VENV/bin/python" ]]; then
    command -v "$PYTHON" >/dev/null || { echo "error: $PYTHON not found (set PYTHON=...)" >&2; exit 2; }
    "$PYTHON" -m venv "$VENV"
    "$VENV/bin/python" -m pip install --quiet --upgrade pip
fi
# Every run, so the venv follows the pins in requirements.txt.
"$VENV/bin/python" -m pip install --quiet -r "$REQS"

shopt -s nullglob
found=0
for layout in "$ROOT"/source-round-*x*/Layout.mc; do
    dir="${layout%/Layout.mc}"
    size="${dir##*/source-round-}"
    "$VENV/bin/python" -I "$ROOT/tools/fontgen/generate.py" "$size"
    found=$((found + 1))
done
[[ $found -gt 0 ]] || { echo "error: no source-round-<W>x<H>/Layout.mc found" >&2; exit 2; }

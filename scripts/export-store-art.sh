#!/usr/bin/env bash
# Usage: scripts/export-store-art.sh
# Capture the generated Store SVGs in headless Chrome and write checked,
# optimized PNGs to docs/images/store/ and the separate README theme strip.
# Needs Chrome and .venv with Pillow.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ART="$ROOT/design/wellface-2/out"
STORE="$ART/store"
DEST="$ROOT/docs/images/store"
PYTHON="$ROOT/.venv/bin/python"
FINISH="$ROOT/tools/storeart/finish.py"

die() { echo "error: $*" >&2; exit 1; }

[[ $# -eq 0 ]] || die "usage: scripts/export-store-art.sh"
[[ -x "$PYTHON" ]] || die "missing .venv/bin/python (run scripts/gen-golden.sh)"
[[ -f "$STORE/anchors.json" ]] || die "missing Store art (run .venv/bin/python design/wellface-2/generate.py)"
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
if [[ ! -x "$chrome" ]]; then
    chrome="$(command -v google-chrome || command -v chromium)" || die "Google Chrome or Chromium is required"
fi

shopt -s nullglob
images=("$STORE"/*.svg)
[[ ${#images[@]} -eq 7 ]] || die "expected seven generated Store SVGs in $STORE"
themes="$ART/readme/themes.svg"
[[ -f "$themes" ]] || die "missing generated README theme strip at $themes"
work="$(mktemp -d)"
trap 'rm -rf "${work:?}"' EXIT
mkdir "$work/store"

# Finish the whole set before copying it into the public image directory.
for svg in "${images[@]}" "$themes"; do
    name="$(basename "$svg" .svg)"
    read -r width height < <("$PYTHON" -I "$FINISH" size "$svg") || die "$name has no verified dimensions"
    url="$("$PYTHON" -I -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).as_uri())' "$svg")"
    if ! "$chrome" --headless=new --user-data-dir="$work/profile" --no-first-run \
        --screenshot="$work/$name.png" --window-size="$width,$height" --hide-scrollbars \
        --force-device-scale-factor=1 "$url" >"$work/chrome.log" 2>&1; then
        cat "$work/chrome.log" >&2
        die "Chrome failed to render $name.svg"
    fi
    output="$work/store/$name.png"
    if [[ "$svg" == "$themes" ]]; then
        output="$work/wellface-themes.png"
    fi
    "$PYTHON" -I "$FINISH" finish "$work/$name.png" "$output" "$STORE/anchors.json"
done

mkdir -p "$DEST"
cp "$work"/store/*.png "$DEST/"
cp "$work/wellface-themes.png" "$ROOT/docs/images/wellface-themes.png"
# Clear the superseded export path when updating a previously rendered set.
rm -f "$DEST/themes.png"

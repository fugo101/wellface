#!/usr/bin/env bash
# Usage: scripts/check-generated.sh
# Regenerates layouts in a temporary tree and checks them against this tree.
# Also compares layout constants against the design spec. With the pinned
# design fonts and .venv, it compares every bitmap font, its declarations
# and metrics (PNG pages by pixels), the golden values and catalog snapshots
# byte for byte.
# Exit 1 for differences, 2 for a generator failure.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PYTHON="${PYTHON:-python3.15}"
MASTER=416x416

die() { echo "error: $*" >&2; exit 2; }

command -v "$PYTHON" >/dev/null || die "$PYTHON not found (set PYTHON=...)"
[[ -f "$ROOT/source-round-$MASTER/Layout.mc" ]] || die "source-round-$MASTER/Layout.mc (the master) not found"

sizes=()
shopt -s nullglob
for layout in "$ROOT"/source-round-*x*/Layout.mc; do
    dir="${layout%/Layout.mc}"
    sizes+=("${dir##*/source-round-}")
done
shopt -u nullglob

work="$(mktemp -d)"
trap 'rm -rf "${work:?}"' EXIT
mkdir -p "$work/tools" "$work/source-round-$MASTER"
cp -R "$ROOT/tools/layoutgen" "$work/tools/"
cp "$ROOT/source-round-$MASTER/Layout.mc" "$work/source-round-$MASTER/"

# run <what> <command...>: runs a generator quietly; on failure prints its
# output and exits 2.
run() {
    local what="$1"
    shift
    if ! "$@" >"$work/log" 2>&1; then
        cat "$work/log" >&2
        die "$what failed"
    fi
}
for size in "${sizes[@]+"${sizes[@]}"}"; do
    [[ $size == "$MASTER" ]] || run "layoutgen $size" "$PYTHON" -I "$work/tools/layoutgen/generate.py" "$size"
done
status=0
for size in "${sizes[@]+"${sizes[@]}"}"; do
    [[ $size != "$MASTER" ]] || continue
    file="source-round-$size/Layout.mc"
    if ! cmp -s "$work/$file" "$ROOT/$file"; then
        echo "$file differs or is missing: regenerate with scripts/gen-size.sh $size" >&2
        status=1
    fi
done
if [[ $status -eq 0 ]]; then
    echo "generated layouts are up to date for ${sizes[*]+"${sizes[*]}"}"
fi

# The Wellface 2 golden values and catalog snapshots: goldengen runs the
# design, which needs the design fonts (scripts/get-design-fonts.sh, network)
# and fontTools (the .venv), so without either this check is skipped, with a
# line that says so.
golden=tests-round-$MASTER/GoldenValues.mc
snapshots=catalog/CatalogSnapshots.mc
design_fonts="$ROOT/design/wellface-2/fonts"
golden_python="$ROOT/.venv/bin/python"
if [[ ! -f "$design_fonts/SairaExtraCondensed-SemiBold.ttf" || ! -f "$design_fonts/SairaSemiCondensed-SemiBold.ttf" ]]; then
    echo "skip: fonts, $golden and $snapshots not checked (no design fonts: run scripts/get-design-fonts.sh)"
elif [[ ! -x "$golden_python" ]]; then
    echo "skip: fonts, $golden and $snapshots not checked (no .venv: run scripts/gen-golden.sh once)"
else
    # same_font_file <generated> <checked-in>: PNG pages are compared by size,
    # mode, palette and pixels, because the zlib bundled with Pillow differs
    # between macOS and Linux and compresses the same pixels to different
    # bytes. Every other file is compared byte for byte.
    same_font_file() {
        [[ -e "$2" ]] || return 1
        if [[ "$1" == *.png ]]; then
            "$golden_python" -I -c '
import sys
from PIL import Image
a, b = (Image.open(p) for p in sys.argv[1:])
same = (a.size, a.mode, a.getpalette()) == (b.size, b.mode, b.getpalette()) and a.tobytes() == b.tobytes()
sys.exit(0 if same else 1)' "$1" "$2"
        else
            cmp -s "$1" "$2"
        fi
    }
    for size in "${sizes[@]+"${sizes[@]}"}"; do
        run "fonts $size" "$golden_python" -I "$ROOT/tools/fontgen/generate.py" "$size" "$work"
        for path in "$work/resources-round-$size/fonts/"* "$work/resources-wellface2/round-$size/"* \
                    "$work/source-round-$size/"{FontCatalog,Wellface2Fonts}.mc "$work/licenses/OFL-Saira.txt"; do
            file="${path#"$work/"}"
            if ! same_font_file "$path" "$ROOT/$file"; then
                echo "$file differs or is missing: regenerate with scripts/gen-fonts.sh $size" >&2
                status=1
            fi
        done
    done
    echo "checked bitmap fonts, declarations and metrics"
    run "goldengen" "$golden_python" -I "$ROOT/tools/goldengen/generate.py" \
        --out "$work/$golden" --snapshots-out "$work/$snapshots"
    for file in "$golden" "$snapshots"; do
        if cmp -s "$work/$file" "$ROOT/$file"; then
            echo "$file is up to date"
        else
            if [[ -e "$ROOT/$file" ]]; then
                echo "$file differs from what tools/goldengen writes: regenerate with scripts/gen-golden.sh" >&2
            else
                echo "$file is missing (tools/goldengen writes it): regenerate with scripts/gen-golden.sh" >&2
            fi
            status=1
        fi
    done
fi
if ! "$PYTHON" -I "$ROOT/tools/layoutgen/check_spec.py"; then
    status=1
fi
exit "$status"

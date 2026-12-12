#!/usr/bin/env bash
# Usage: scripts/check-generated.sh
# Checks that the generated layouts and contours in the tree are exactly what
# their generators write (decision M15); the Lint job runs it. Every size is
# found from the tree (each source-round-<W>x<H>/Layout.mc): layoutgen is
# rerun for every size but 416x416 (the hand-written master), contourgen for
# every size. The Wellface 2 icon and tracked date fonts are checked with the
# local design fonts and .venv; the Google Fonts downloads are left out.
# The Wellface 2 constants at both sizes are also checked against spec.json.
# The Wellface 2 golden values (tests-round-416x416/GoldenValues.mc) and the
# catalog snapshots (catalog/CatalogSnapshots.mc) are rerun with
# tools/goldengen when the design fonts and the .venv are there (it then uses
# the .venv's fontTools); otherwise a "skip:" line says so.
#
# It regenerates into a temporary copy (the generators, the master and the
# override files), then compares the copy's output with the tree, so the
# working tree is never touched and a hand edit of an untracked generated
# file is caught too (git diff would miss it). Exit 0 when everything
# matches, 1 when a file differs or is missing or the spec check fails, 2 when
# a generator fails. Standard library only (but goldengen), no network.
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
mkdir -p "$work/tools/fontgen" "$work/source-round-$MASTER"
cp -R "$ROOT/tools/layoutgen" "$ROOT/tools/contourgen" "$work/tools/"
cp "$ROOT/tools/fontgen/roles.py" "$work/tools/fontgen/"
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
for size in "${sizes[@]+"${sizes[@]}"}"; do
    run "contourgen $size" "$PYTHON" -I "$work/tools/contourgen/generate.py" "$size"
done

status=0
# differs <file> <generator> <size>
differs() {
    if [[ -e "$ROOT/$1" ]]; then
        echo "$1 differs from what $2 writes: regenerate with scripts/gen-size.sh $3" >&2
    else
        echo "$1 is missing ($2 writes it): regenerate with scripts/gen-size.sh $3" >&2
    fi
    status=1
}
shopt -s nullglob
for size in "${sizes[@]+"${sizes[@]}"}"; do
    files=("source-round-$size/ContourCounts.mc")
    [[ $size == "$MASTER" ]] || files+=("source-round-$size/Layout.mc")
    for file in "${files[@]}"; do
        case "$file" in
            */Layout.mc) generator=tools/layoutgen ;;
            *) generator=tools/contourgen ;;
        esac
        cmp -s "$work/$file" "$ROOT/$file" || differs "$file" "$generator" "$size"
    done
    contours="resources-round-$size/contours"
    for path in "$work/$contours"/*; do
        file="$contours/${path##*/}"
        cmp -s "$path" "$ROOT/$file" || differs "$file" tools/contourgen "$size"
    done
    if [[ -d "$ROOT/$contours" ]]; then
        for path in "$ROOT/$contours"/*; do
            if [[ ! -e "$work/$contours/${path##*/}" ]]; then
                echo "$contours/${path##*/} is not written by tools/contourgen: remove it" >&2
                status=1
            fi
        done
    fi
done
if [[ $status -eq 0 ]]; then
    echo "generated files are up to date for ${sizes[*]+"${sizes[*]}"}"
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
    echo "skip: $golden and $snapshots not checked (no design fonts: run scripts/get-design-fonts.sh)"
elif [[ ! -x "$golden_python" ]]; then
    echo "skip: $golden and $snapshots not checked (no .venv: run scripts/gen-golden.sh once)"
else
    for size in "${sizes[@]+"${sizes[@]}"}"; do
        run "Wellface 2 fonts $size" "$golden_python" -I "$ROOT/tools/fontgen/generate.py" \
            --wellface2-extras "$size" "$work"
        for path in "$work/resources-wellface2/round-$size/"* "$work/source-round-$size/Wellface2Fonts.mc"; do
            file="${path#"$work/"}"
            if ! cmp -s "$path" "$ROOT/$file"; then
                echo "$file differs or is missing: regenerate with scripts/gen-fonts.sh --wellface2-extras" >&2
                status=1
            fi
        done
    done
    echo "checked Wellface 2 icon and tracked date fonts"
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

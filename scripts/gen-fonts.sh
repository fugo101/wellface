#!/usr/bin/env bash
# Usage: scripts/gen-fonts.sh [--wellface2-extras] [<W>x<H>...]
# Regenerates the bitmap fonts and glyph-width tables (tools/fontgen/generate.py)
# for the given screen sizes, or with no argument for every size in the tree
# (each source-round-<W>x<H>/Layout.mc): resources-round-<W>x<H>/fonts/ and
# source-round-<W>x<H>/FontCatalog.mc, plus the OFL texts in licenses/ and
# tools/fontgen/FONTS_COMMIT, the google/fonts commit the run read. Downloads
# the source fonts from Google Fonts, so it needs the network.
#
# The font commit: with GOOGLE_FONTS_COMMIT set, every size reads that
# commit. Unset, the first size reads the latest google/fonts `main` (Q31)
# and every other size reads the commit it recorded in FONTS_COMMIT. Every
# size must stay on one commit, so a run over only some sizes needs
# GOOGLE_FONTS_COMMIT set to the commit in FONTS_COMMIT (scripts/gen-size.sh
# sets it); moving to another commit is a run with no argument, in its own PR.
# Wellface 2 uses design/wellface-2/FONTS_COMMIT.
# --wellface2-extras regenerates the icon and tracked date fonts only, using
# the local design fonts and the existing .venv.
# Creates the gitignored .venv on first run and keeps it on the pinned requirements.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PYTHON="${PYTHON:-python3.15}"
VENV="$ROOT/.venv"
REQS="$ROOT/tools/fontgen/requirements.txt"
COMMIT_FILE="$ROOT/tools/fontgen/FONTS_COMMIT"

die() { echo "error: $*" >&2; exit 2; }

extras=0
if [[ "${1:-}" == --wellface2-extras ]]; then
    extras=1
    shift
fi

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
if [[ $extras -eq 1 ]]; then
    [[ -x "$VENV/bin/python" ]] || die "run scripts/gen-fonts.sh once to create .venv"
    "$ROOT/scripts/get-design-fonts.sh"
    for size in "${sizes[@]}"; do
        "$VENV/bin/python" -I "$ROOT/tools/fontgen/generate.py" --wellface2-extras "$size" "$ROOT"
    done
    exit 0
fi

# A run over only some sizes keeps the recorded font commit.
some_only=0
for tree_size in "${tree_sizes[@]+"${tree_sizes[@]}"}"; do
    case " ${sizes[*]} " in
        *" $tree_size "*) ;;
        *) some_only=1 ;;
    esac
done
if [[ $some_only -eq 1 ]]; then
    pinned=""
    [[ ! -f "$COMMIT_FILE" ]] || read -r pinned <"$COMMIT_FILE" || true
    [[ -n "${GOOGLE_FONTS_COMMIT:-}" ]] \
        || die "regenerating only some sizes keeps their font commit: set GOOGLE_FONTS_COMMIT to the SHA in tools/fontgen/FONTS_COMMIT, or use scripts/gen-size.sh <W>x<H>, which does"
    [[ $GOOGLE_FONTS_COMMIT == "$pinned" ]] \
        || die "moving the font commit regenerates every size: run scripts/gen-fonts.sh with no argument"
fi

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
    if [[ -z "${GOOGLE_FONTS_COMMIT:-}" ]]; then
        # The first size read the latest main: every other size reads the same commit.
        read -r GOOGLE_FONTS_COMMIT <"$COMMIT_FILE"
        export GOOGLE_FONTS_COMMIT
    fi
done

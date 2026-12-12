#!/usr/bin/env bash
# Usage: scripts/gen-size.sh [<W>x<H>]
# Generates everything a round screen size needs (decision M15), or with no
# argument regenerates every size in the tree (each source-round-<W>x<H>/
# folder with a Layout.mc). For each size, in order:
#   1. layoutgen (tools/layoutgen/generate.py) writes source-round-<W>x<H>/
#      Layout.mc from the 416x416 master and the size's override file,
#      tools/layoutgen/overrides/round-<W>x<H>.toml; skipped for 416x416, the
#      hand-written master;
#   2. scripts/gen-fonts.sh <sizes> writes the fonts and the font catalog;
#   3. the size's paths are added to the app and capture jungles when missing.
# A second run changes nothing.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PYTHON="${PYTHON:-python3.15}"
MASTER=416x416

die() { echo "error: $*" >&2; exit 2; }

[[ $# -le 1 ]] || die "usage: scripts/gen-size.sh [<W>x<H>]"
command -v "$PYTHON" >/dev/null || die "$PYTHON not found (set PYTHON=...)"
[[ -f "$ROOT/source-round-$MASTER/Layout.mc" ]] || die "source-round-$MASTER/Layout.mc (the master) not found"

# Every size in the tree.
tree_sizes=()
shopt -s nullglob
for layout in "$ROOT"/source-round-*x*/Layout.mc; do
    dir="${layout%/Layout.mc}"
    tree_sizes+=("${dir##*/source-round-}")
done
shopt -u nullglob

sizes=()
if [[ $# -eq 1 ]]; then
    [[ $1 =~ ^[1-9][0-9]*x[1-9][0-9]*$ ]] || die "a size is <W>x<H>, for example 360x360: $1"
    sizes=("$1")
else
    sizes=("${tree_sizes[@]+"${tree_sizes[@]}"}")
fi

# 1. The layouts.
for size in "${sizes[@]}"; do
    [[ $size == "$MASTER" ]] || "$PYTHON" -I "$ROOT/tools/layoutgen/generate.py" "$size"
done
# 2. The fonts.
"$ROOT/scripts/gen-fonts.sh" "${sizes[@]}"

# 3. The jungle lines. A missing line goes after the jungle's last
# round-<W>x<H> path line, or at its end if it has none.
add_line() {
    local file="$1" line="$2" tmp
    if grep -qxF -- "$line" "$file"; then
        return 0
    fi
    tmp="$(mktemp)"
    ADD="$line" awk '
        { lines[NR] = $0 }
        /^round-[0-9]+x[0-9]+\.(sourcePath|resourcePath) = / { last = NR }
        END {
            for (i = 1; i <= NR; i++) {
                print lines[i]
                if (i == last) print ENVIRON["ADD"]
            }
            if (last == 0) print ENVIRON["ADD"]
        }' "$file" >"$tmp"
    cat "$tmp" >"$file"
    rm -f "$tmp"
    echo "${file#"$ROOT"/}: added $line"
}
for size in "${sizes[@]}"; do
    [[ $size != "$MASTER" ]] || continue
    add_line "$ROOT/monkey.jungle" \
        "round-$size.sourcePath = \$(round-$size.sourcePath);source-round-$size"
    add_line "$ROOT/monkey.jungle" \
        "round-$size.resourcePath = \$(base.resourcePath);resources-wellface2/round-$size"
    add_line "$ROOT/tools/capture/monkey.jungle" \
        "round-$size.sourcePath = \$(round-$size.sourcePath);../../source-round-$size"
    add_line "$ROOT/tools/capture/monkey.jungle" \
        "round-$size.resourcePath = \$(base.resourcePath);../../resources-wellface2/round-$size"
done

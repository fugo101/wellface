#!/usr/bin/env bash
# Release builds for GitHub Releases: one PRG per device in manifest.xml,
# signed with the developer key in CIQ_DEV_KEY, into
# bin/release/v<version>/wellface-<device>.prg, plus SHA256SUMS, LICENSE, NOTICE
# and the font licenses (OFL).
# Merging the release-please PR creates the tag and a draft GitHub Release.
# Build at the tag with the flags of scripts/build-release.sh, then upload:
#   gh release upload v<version> bin/release/v<version>/* --clobber
# The script stops after building the local files.
#
# Usage: scripts/release.sh
# Check the invocation and checkout before loading the SDK or key setup.
if [[ $# -ne 0 ]]; then
    echo "usage: scripts/release.sh" >&2
    exit 2
fi
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)" || exit 2
if ! VERSION="$(tr -d '[:space:]' 2>/dev/null < "$ROOT_DIR/version.txt")"; then
    echo "error: could not read version.txt" >&2
    exit 2
fi
semver='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?$'
if [[ ! "$VERSION" =~ $semver ]]; then
    echo "error: version.txt must contain a semantic version (MAJOR.MINOR.PATCH, for example 1.0.0)" >&2
    exit 2
fi

if ! git -C "$ROOT_DIR" rev-parse -q --verify "refs/tags/v$VERSION" >/dev/null; then
    echo "error: tag v$VERSION is missing locally. Run git fetch --tags." >&2
    exit 2
fi
if ! tag_commit="$(git -C "$ROOT_DIR" rev-parse -q --verify "refs/tags/v$VERSION^{commit}")" ||
    ! head_commit="$(git -C "$ROOT_DIR" rev-parse -q --verify HEAD)" ||
    [[ "$head_commit" != "$tag_commit" ]]; then
    echo "error: HEAD must be at tag v$VERSION. Build from a worktree checked out at the tag." >&2
    exit 2
fi
if ! tracked_changes="$(git --no-optional-locks -C "$ROOT_DIR" status --porcelain --untracked-files=no)"; then
    echo "error: could not check for tracked changes" >&2
    exit 2
fi
if [[ -n "$tracked_changes" ]]; then
    echo "error: tracked files have changes. Build from a clean worktree at tag v$VERSION." >&2
    exit 2
fi
source "$(dirname "$0")/common.sh"

OUT="$BIN/release/v$VERSION"
[[ ! -e "$OUT" ]] || die "bin/release/v$VERSION already exists; remove it or pick a new version"

devices="$(manifest_products)"
[[ -n "$devices" ]] || die "no <iq:product> found in manifest.xml"

sha256() {
    if command -v sha256sum >/dev/null; then sha256sum "$@"; else shasum -a 256 "$@"; fi
}

# The compiler writes its intermediate files (gen/, mir/, *.debug.xml) next to
# the PRG, so each build runs in a work folder and only the PRG is kept.
mkdir -p "$OUT"
for DEVICE in $devices; do
    echo "== $DEVICE"
    work="$OUT/.work-$DEVICE"
    mkdir -p "$work"
    compile "$work/wellface-$DEVICE.prg" -r --build-stats 0
    mv "$work/wellface-$DEVICE.prg" "$OUT/"
    rm -rf "$work"
done

# The licenses travel with the binaries (Apache-2.0 for the code, OFL 1.1 for
# the fonts compiled into the PRG).
cp "$ROOT/LICENSE" "$ROOT/NOTICE" "$ROOT"/licenses/OFL-*.txt "$OUT/"

(cd "$OUT" && sha256 wellface-*.prg | tee SHA256SUMS)
echo "built v$VERSION for: $(echo "$devices" | tr '\n' ' ')"
echo "files are in bin/release/v$VERSION (not published)"

#!/usr/bin/env bash
# Connect IQ Store beta for the FR265, signed with your developer key
# (CIQ_DEV_KEY), into bin/store/<version>/wellface-beta.iq, plus SHA256SUMS.
# The build uses the release flags of scripts/build-release.sh and the
# default theme. Upload it by hand as described in docs/build.md.
#
# Usage: scripts/package-store.sh --beta <version>  (for example 1.1.0-beta.1)
# Check arguments before common.sh so usage works without the SDK or a key.

# The Store beta owns this id. It must never replace the id in manifest.xml.
readonly STORE_BETA_APP_ID="9e746827-1b7d-42b5-a013-0d79b3b539f4"

if [[ $# -ne 2 || "$1" != --beta ]]; then
    echo "usage: scripts/package-store.sh --beta <version>  (for example 1.1.0-beta.1)" >&2
    exit 2
fi
VERSION="$2"
beta_version='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)-beta\.[1-9][0-9]*$'
if [[ ! "$VERSION" =~ $beta_version ]]; then
    echo "error: expected a version like 1.1.0-beta.1 (MAJOR.MINOR.PATCH-beta.N)" >&2
    exit 2
fi
source "$(dirname "$0")/common.sh"

for override in WELLFACE_THEME WELLFACE_SNAPSHOT WELLFACE_FULL_REPAINT; do
    [[ -z "${!override+x}" ]] || die "$override must be unset for a Store beta (default theme and release settings only)"
done

relative_out="bin/store/$VERSION"
OUT="$ROOT/$relative_out"
mkdir -p "$BIN/store"
[[ ! -e "$OUT" && ! -L "$OUT" ]] || die "$relative_out already exists; remove it or pick a new version"
mkdir "$OUT" || die "could not create $relative_out"
trap 'rm -rf "$OUT"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Keep the manifest and resources with the compiler intermediates.
work="$OUT/.work"
mkdir -p "$work/resources"
if ! perl -0777 -ne '
    BEGIN { $beta_id = shift @ARGV }
    (s{(<iq:application\b[^>]*?\s)id="([^"]+)"}{$1id="$beta_id"} && $2 ne $beta_id)
        or die "expected a distinct application id in manifest.xml\n";
    s{(<iq:application\b[^>]*?\s)name="[^"]+"}{$1name="\@Strings.StoreBetaAppName"}
        or die "expected an application name in manifest.xml\n";
    s{(<iq:products>).*?(</iq:products>)}{$1\n            <iq:product id="fr265"/>\n        $2}s
        or die "expected a product list in manifest.xml\n";
    print;
' "$STORE_BETA_APP_ID" "$ROOT/manifest.xml" >"$work/manifest.xml" || [[ ! -s "$work/manifest.xml" ]]; then
    die "could not derive the Store beta manifest"
fi

# The SDK allows one project.manifest assignment. Derive the base jungle and
# resolve its relative paths from the repo root because the copy lives in bin/.
if ! perl -pe '
    BEGIN { ($root, $manifest) = splice @ARGV, 0, 2 }
    $found += s{^project\.manifest\s*=.*}{project.manifest = $manifest};
    if (/^[\w.-]+\.(?:sourcePath|resourcePath)\s*=/) {
        s{(=[ \t]*|;[ \t]*)(?=[^\s$/])}{$1$root/}g;
    } elsif (/^\s*[\w.-]+\s*=/ && !/^(?:project\.(?:manifest|typecheck)|[\w.-]+\.excludeAnnotations)\s*=/) {
        # Another key may hold a relative path that would resolve under bin/
        # and silently drop files from the beta: teach this rewrite first.
        die "unsupported key in monkey.jungle: $_";
    }
    END { die "expected one project.manifest assignment in monkey.jungle\n" unless $found == 1 }
' "$ROOT" "$work/manifest.xml" "$ROOT/monkey.jungle" >"$work/monkey.jungle"; then
    die "could not derive the Store beta jungle"
fi

# A separate string id lets the beta name and the base resources coexist.
cat >"$work/resources/strings.xml" <<'EOF'
<strings>
    <string id="StoreBetaAppName">Wellface Beta</string>
</strings>
EOF
cat >"$work/store.jungle" <<EOF
base.resourcePath = \$(base.resourcePath);$work/resources
EOF
JUNGLE="$work/monkey.jungle;$work/store.jungle"

# The compiler log has its own EXIT trap. Keep the output cleanup in this shell.
(compile_target "$work/wellface-beta.iq" "" -r --build-stats 0)

sha256() {
    if command -v sha256sum >/dev/null; then sha256sum "$@"; else shasum -a 256 "$@"; fi
}

(cd "$work" && sha256 wellface-beta.iq | tee SHA256SUMS)
mv "$work/wellface-beta.iq" "$work/SHA256SUMS" "$OUT/"
rm -rf "$work"
trap - EXIT

echo "built $relative_out/wellface-beta.iq"
echo 'Upload it by hand (see "Store beta" in docs/build.md).'

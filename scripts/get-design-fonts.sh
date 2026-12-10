#!/usr/bin/env bash
# Usage: scripts/get-design-fonts.sh
# Downloads the two Saira fonts that design/wellface-2/generate.py and check.py
# read (OFL, from the google/fonts repository) into the gitignored
# design/wellface-2/fonts/, at the google/fonts commit pinned in
# design/wellface-2/FONTS_COMMIT, and checks each file against
# design/wellface-2/fonts.sha256. Needs the network; a second run with the
# fonts in place downloads nothing.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DESIGN="$ROOT/design/wellface-2"
DEST="$DESIGN/fonts"
COMMIT="$(tr -d '[:space:]' < "$DESIGN/FONTS_COMMIT")"
BASE="https://raw.githubusercontent.com/google/fonts/$COMMIT/ofl"

FILES=(
  "sairaextracondensed/SairaExtraCondensed-SemiBold.ttf"
  "sairasemicondensed/SairaSemiCondensed-SemiBold.ttf"
  "sairaextracondensed/OFL.txt"
)

mkdir -p "$DEST"
for path in "${FILES[@]}"; do
  name="$(basename "$path")"
  if [ "$name" = "OFL.txt" ]; then name="OFL-Saira.txt"; fi
  if [ ! -f "$DEST/$name" ]; then
    echo "Downloading $name"
    curl -fsSL -o "$DEST/$name.part" "$BASE/$path"
    mv "$DEST/$name.part" "$DEST/$name"
  fi
done

(cd "$DEST" && shasum -a 256 -c "$DESIGN/fonts.sha256")

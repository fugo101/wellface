#!/usr/bin/env bash
# Test build (includes the (:test) code and, through test.jungle, the catalog
# snapshots in catalog/): bin/wellface-test.prg
source "$(dirname "$0")/common.sh"
JUNGLE="$ROOT/monkey.jungle;$ROOT/test.jungle"
compile "$BIN/wellface-test.prg" -t
echo "built bin/wellface-test.prg"

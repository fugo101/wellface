#!/usr/bin/env bash
# Debug build for the simulator: bin/wellface.prg
source "$(dirname "$0")/common.sh"
JUNGLE="$ROOT/monkey.jungle;$ROOT/debug.jungle"
configure_app_build debug
compile "$BIN/wellface.prg"
echo "built bin/wellface.prg"

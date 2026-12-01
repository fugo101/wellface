#!/usr/bin/env bash
# Builds the test PRG, starts the simulator and runs the unit tests in it, for
# every device in manifest.xml (CIQ_DEVICE=<id> runs one device only). Each
# device has its own files: bin/<device>/wellface-test.prg and
# bin/<device>/test.log. A device that fails does not stop the next one; a
# summary line per device comes at the end.
# Pass/fail comes from the log, never from monkeydo's exit code: in SDK 9.3.0
# `monkeydo -t` exits 1 even when every test passes.
#
# Usage: scripts/run-tests.sh [test name]
#   Optional argument: one test to run (for example FaceModelTest.someTest),
#   on every device.
#
# Runs with the display asleep or the screen locked too (macOS: the simulator
# is started hidden and talked to over monkeydo only), but not with the lid
# closed.
#
# Exit codes, per device and for the run (the worst device's): 0 all tests
# passed, 1 a test failed, 2 the tests could not run (build failed, simulator
# not reachable, crash or timeout).

# The functions run through for_each_device, which shellcheck cannot follow.
# shellcheck disable=SC2329
source "$(dirname "$0")/common.sh"
trap 'exit 2' ERR

# The Mac does not sleep while the tests run (on battery it may sleep after a
# minute idle). The display may sleep and the screen may lock: the tests need
# no window. Closing the lid still sleeps the Mac.
if command -v caffeinate >/dev/null; then
    caffeinate -i -w $$ &
fi

# Run with a hard time limit (macOS has no `timeout`).
with_timeout() { perl -e 'alarm shift; exec @ARGV' "$@"; }

# test_device [test name]: builds and runs the tests for $DEVICE.
test_device() {
    local prg="$BIN/$DEVICE/wellface-test.prg"
    local log="$BIN/$DEVICE/test.log"
    local ran
    mkdir -p "$BIN/$DEVICE"
    compile "$prg" -t

    # Start the simulator hidden and in the background (or leave a running
    # one as it is): the tests need no window. Set CIQ_SIM_SHOW=1 to show it.
    if [[ "$(uname)" == "Darwin" && -z "${CIQ_SIM_SHOW:-}" ]]; then
        open -g -j -a "$CIQ_SDK/bin/ConnectIQ.app"
    else
        "$CIQ_SDK/bin/connectiq"   # starts the simulator, or focuses it if running
    fi

    for _ in $(seq 1 30); do
        with_timeout 300 "$CIQ_SDK/bin/monkeydo" "$prg" "$DEVICE" -t "$@" 2>&1 \
            | mask_key >"$log" || true
        grep -q "Unable to connect to simulator" "$log" || break
        sleep 2
    done
    cat "$log"

    if ! grep -q "^RESULTS" "$log"; then
        die "no RESULTS block in the test output (simulator not reachable, crash or timeout); see bin/$DEVICE/test.log"
    fi
    ran="$(sed -n 's/^Ran \([0-9][0-9]*\) test.*/\1/p' "$log" | tail -1)"
    echo "Ran ${ran:-0} tests" >"$DEVICE_NOTE"
    if grep -q "^PASSED" "$log" && ! grep -q "^FAILED" "$log" && [[ "${ran:-0}" -gt 0 ]]; then
        echo "tests passed ($ran)"
        exit 0
    fi
    echo "tests FAILED" >&2
    exit 1
}

STATUS_TEXT=("tests passed" "tests FAILED" "could not run")
for_each_device test_device "$@"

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
# Linux (CI): the simulator needs an X display, so run the script under Xvfb
# (`xvfb-run -a scripts/run-tests.sh`). The script starts the simulator in
# the background when none listens on its port, and the next device reuses
# it.
#
# Exit codes, per device and for the run (the worst device's): 0 all tests
# passed, 1 a test failed, 2 the tests could not run (build failed, simulator
# not reachable, crash or timeout).

# The functions run through for_each_device, which shellcheck cannot follow.
# shellcheck disable=SC2329
source "$(dirname "$0")/common.sh"
trap 'exit 2' ERR
# The test build: the face with the catalog snapshots (test.jungle).
JUNGLE="$ROOT/monkey.jungle;$ROOT/test.jungle"

# The Mac does not sleep while the tests run (on battery it may sleep after a
# minute idle). The display may sleep and the screen may lock: the tests need
# no window. Closing the lid still sleeps the Mac.
if command -v caffeinate >/dev/null; then
    caffeinate -i -w $$ &
fi

# with_timeout <seconds> <command...>: runs the command in its own process
# group with a time limit. When the time is up it kills the whole group and
# exits 124; when the script is interrupted (Ctrl-C) it kills the group and
# dies of the same signal, so the script stops too. Killing only the command
# is not enough: monkeydo is a shell wrapper whose java child keeps the
# output pipe open, so a hung simulator would hang the script past the
# limit. When the command ends, whatever is left of its group (java's
# native shell can outlive it) is killed too, for the same reason. macOS
# has no `timeout`, so this is perl.
with_timeout() {
    perl -e '
        my $limit = shift;
        my $pid;
        my $stop = sub {
            my $sig = shift;
            if ($pid) { kill "KILL", -$pid; waitpid($pid, 0); }
            exit 124 if $sig eq "ALRM";
            $SIG{$sig} = "DEFAULT";
            kill $sig, $$;
            exit 128;
        };
        for my $sig (qw(ALRM INT TERM HUP)) { $SIG{$sig} = sub { $stop->($sig) }; }
        $pid = fork() // die "fork: $!\n";
        if ($pid == 0) {
            $SIG{$_} = "DEFAULT" for qw(ALRM INT TERM HUP);
            setpgrp(0, 0);
            exec @ARGV or die "exec: $!\n";
        }
        setpgrp($pid, $pid);
        alarm $limit;
        waitpid($pid, 0);
        my $status = $?;
        alarm 0;
        kill "KILL", -$pid;
        exit($status & 127 ? 128 + ($status & 127) : $status >> 8);
    ' "$@"
}

# The time limit of one monkeydo run. A device takes well under a minute.
TEST_TIME_LIMIT=180

# sim_listening: whether a simulator listens for monkeydo on its port 1234.
sim_listening() { (: </dev/tcp/127.0.0.1/1234) 2>/dev/null; }

# start_linux_sim: on Linux, starts the simulator in the background unless
# one already runs, and waits up to 30 s until it listens. `connectiq` cannot
# be used: there it runs the simulator in the foreground (it would block)
# and exits 255 when one already runs.
start_linux_sim() {
    local sim=""
    [[ -n "${DISPLAY:-}" ]] || die "no X display for the simulator: run the script under Xvfb (xvfb-run -a scripts/run-tests.sh)"
    sim_listening && return 0
    if ! pgrep -x simulator >/dev/null; then
        # A stale single-instance lock makes a new simulator exit at once
        # without listening.
        rm -f "$HOME/Sim-$(id -un)"
        "$CIQ_SDK/bin/simulator" >"$BIN/simulator.log" 2>&1 </dev/null &
        sim=$!
    fi
    for _ in $(seq 1 30); do
        sim_listening && return 0
        if [[ -n "$sim" ]] && ! kill -0 "$sim" 2>/dev/null; then
            tail -n 20 "$BIN/simulator.log" >&2 || true
            die "the simulator exited at start; see bin/simulator.log"
        fi
        sleep 1
    done
    die "the simulator does not listen on port 1234 after 30 s"
}

# test_device [test name]: builds and runs the tests for $DEVICE.
test_device() {
    local prg="$BIN/$DEVICE/wellface-test.prg"
    local log="$BIN/$DEVICE/test.log"
    local ran status
    mkdir -p "$BIN/$DEVICE"
    compile "$prg" -t

    # Start the simulator hidden and in the background (or leave a running
    # one as it is): the tests need no window. Set CIQ_SIM_SHOW=1 to show it.
    if [[ "$(uname)" == "Darwin" && -z "${CIQ_SIM_SHOW:-}" ]]; then
        open -g -j -a "$CIQ_SDK/bin/ConnectIQ.app"
    elif [[ "$(uname)" == "Darwin" ]]; then
        "$CIQ_SDK/bin/connectiq"   # starts the simulator, or focuses it if running
    else
        start_linux_sim
    fi

    for _ in $(seq 1 30); do
        status=0
        with_timeout "$TEST_TIME_LIMIT" "$CIQ_SDK/bin/monkeydo" "$prg" "$DEVICE" -t "$@" 2>&1 </dev/null \
            | mask_key >"$log" || status=$?
        # Interrupted (Ctrl-C): stop now. bash 5 has already stopped by
        # then; macOS's bash 3.2 would go on and report `could not run`.
        if [[ $status -eq 130 || $status -eq 143 ]]; then exit "$status"; fi
        grep -q "Unable to connect to simulator" "$log" || break
        sleep 2
    done
    cat "$log"

    if [[ $status -eq 124 ]]; then
        # The simulator hung. Stop it, so the next device starts a new one.
        pkill -KILL -x simulator || true
        die "no test result after $TEST_TIME_LIMIT s (the simulator hung; it was stopped); see bin/$DEVICE/test.log"
    fi
    if ! grep -q "^RESULTS" "$log"; then
        die "no RESULTS block in the test output (simulator not reachable or crash); see bin/$DEVICE/test.log"
    fi
    if ! grep -q -e "^PASSED" -e "^FAILED" "$log"; then
        die "the test output ends before its PASSED or FAILED line; see bin/$DEVICE/test.log"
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

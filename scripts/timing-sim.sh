#!/usr/bin/env bash
# Runs a timing build (scripts/build-timing.sh) in the simulator in a fixed
# scenario and summarizes its log, unattended. Each load: High Power (heart
# rate changes about every second: the simulator's default complication
# data), 10 s awake (TIMING_AWAKE_SECONDS), Always-On 5 s, High Power 5 s,
# Always-On 4 s; each Always-On prints the readings. The display mode is switched through the
# simulator's Settings menu by UI scripting, like scripts/profile-sim.sh: the
# simulator runs hidden in the background and only its menu items are
# clicked, so the screen, the keyboard focus and the mouse stay free and the
# Mac stays usable (about 28 s per load). It needs macOS, the Accessibility
# permission for the app that runs it (Terminal; it can be started with
# `open -g -a Terminal <file.command>`), and the display awake and the screen
# unlocked: menus cannot be clicked in a locked session, and the script stops
# (exit 2) with the reason.
#
# Usage: scripts/timing-sim.sh <file.prg> <log file> [loads, default 5]
#   Writes the timing lines to <log file> and prints tools/timing/summary.py's
#   table. The simulator is restarted first.
#   TIMING_AWAKE_SECONDS (a positive integer, default 10) sets the first wait,
#   the time awake in High Power after a load.
#
# Start-up flakiness is retried inside the script: a menu click that fails is
# tried 3 times, a simulator that does not start 3 times (see menu and
# restart_sim in scripts/common.sh), and a load that prints no timing lines
# once more. A locked screen, a sleeping display or another user's session is
# never retried: the script stops at once.
#
# Exit codes: 0 measured, 2 could not run.
source "$(dirname "$0")/common.sh"

[[ $# -eq 2 || $# -eq 3 ]] || die "usage: scripts/timing-sim.sh <file.prg> <log file> [loads]"
PRG="$1"
LOG="$2"
LOADS="${3:-5}"
AWAKE="${TIMING_AWAKE_SECONDS:-10}"
[[ -f "$PRG" ]] || die "$PRG not found"
[[ "$LOADS" =~ ^[1-9][0-9]*$ ]] || die "loads must be a positive integer"
[[ "$AWAKE" =~ ^[1-9][0-9]*$ ]] || die "TIMING_AWAKE_SECONDS must be a positive integer"
[[ "$(uname)" == "Darwin" ]] || die "driving the simulator by script needs macOS (osascript)"
sim_preflight
mkdir -p "$(dirname "$LOG")"
: >"$LOG"

# The Mac neither sleeps nor turns the display off while this runs: the menus
# cannot be clicked once the screen locks.
caffeinate -di -w $$ &

echo "restarting the simulator"
restart_sim
sleep 2

out="$(mktemp)"
trap 'stop_monkeydo; rm -f "$out" "${COMPILE_LOG:-}"' EXIT

# run_load: one load of the scenario, its output in $out.
run_load() {
    sim_preflight
    # Started in high power, so the first update is a high-power one.
    menu Settings "Display Mode" "High Power"
    start_monkeydo "$out" "$PRG" "$DEVICE"
    sleep "$AWAKE"
    menu Settings "Display Mode" "Always-On"
    sleep 5
    menu Settings "Display Mode" "High Power"
    sleep 5
    menu Settings "Display Mode" "Always-On"
    sleep 4
    stop_monkeydo
}

for i in $(seq 1 "$LOADS"); do
    echo "load $i of $LOADS"
    run_load
    if ! grep -q '^timing ' "$out"; then
        # monkeydo sometimes does not reach a simulator that has just started.
        echo "load $i printed no timing lines, trying it once more"
        sleep 2
        run_load
        grep -q '^timing ' "$out" || die "load $i printed no timing lines twice; is $PRG a timing build?"
    fi
    grep '^timing ' "$out" >>"$LOG"
    sleep 2
done

grep -q '^timing ' "$LOG" || die "no timing lines; is $PRG a timing build?"
python3 -I "$ROOT/tools/timing/summary.py" "$LOG"

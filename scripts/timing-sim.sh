#!/usr/bin/env bash
# Runs a timing build (scripts/build-timing.sh) in the simulator in a fixed
# scenario and summarizes its log, unattended. Each load: High Power (heart
# rate changes about every second: the simulator's default complication
# data), about 21 s awake, Always-On 5 s, High Power 5 s, Always-On 4 s; each
# Always-On prints the readings. The display mode is switched through the
# simulator's Settings menu by UI scripting, like scripts/profile-sim.sh: the
# simulator runs hidden in the background and only its menu items are
# clicked, so the screen, the keyboard focus and the mouse stay free and the
# Mac stays usable (about 40 s per load). It needs macOS, the Accessibility
# permission for the app that runs it (Terminal; it can be started with
# `open -g -a Terminal <file.command>`), and the display awake and the screen
# unlocked: menus cannot be clicked in a locked session, and the script stops
# (exit 2) with the reason.
#
# Usage: scripts/timing-sim.sh <file.prg> <log file> [loads, default 5]
#   Writes the timing lines to <log file> and prints tools/timing/summary.py's
#   table. The simulator is restarted first.
#
# Exit codes: 0 measured, 2 could not run.
source "$(dirname "$0")/common.sh"

[[ $# -eq 2 || $# -eq 3 ]] || die "usage: scripts/timing-sim.sh <file.prg> <log file> [loads]"
PRG="$1"
LOG="$2"
LOADS="${3:-5}"
[[ -f "$PRG" ]] || die "$PRG not found"
[[ "$(uname)" == "Darwin" ]] || die "driving the simulator by script needs macOS (osascript)"
sim_preflight
mkdir -p "$(dirname "$LOG")"
: >"$LOG"

# Clicks a menu item of the simulator, which stays hidden in the background:
# System Events clicks menu items of an app that is not in front.
menu() {   # menu <menu> <item> [<sub item>]
    local item="menu item \"$2\" of menu 1 of menu bar item \"$1\" of menu bar 1"
    [[ $# -eq 3 ]] && item="menu item \"$3\" of menu 1 of $item"
    osascript -e "tell application \"System Events\" to tell process \"simulator\" to click $item" >/dev/null \
        || die "could not click $1 > $2${3:+ > $3} (Accessibility permission for this terminal? $(sim_not_ready))"
}

# The Mac neither sleeps nor turns the display off while this runs: the menus
# cannot be clicked once the screen locks.
caffeinate -di -w $$ &

echo "restarting the simulator"
quit_sim
start_sim
wait_for_sim
sleep 2

out="$(mktemp)"
trap 'stop_monkeydo; rm -f "$out" "${COMPILE_LOG:-}"' EXIT
for i in $(seq 1 "$LOADS"); do
    echo "load $i of $LOADS"
    sim_preflight
    # Started in high power, so the first update is a high-power one.
    menu Settings "Display Mode" "High Power"
    start_monkeydo "$out" "$PRG" "$DEVICE"
    sleep 21
    menu Settings "Display Mode" "Always-On"
    sleep 5
    menu Settings "Display Mode" "High Power"
    sleep 5
    menu Settings "Display Mode" "Always-On"
    sleep 4
    stop_monkeydo
    grep '^timing ' "$out" >>"$LOG" || true
    sleep 2
done

grep -q '^timing ' "$LOG" || die "no timing lines; is $PRG a timing build?"
python3 -I "$ROOT/tools/timing/summary.py" "$LOG"

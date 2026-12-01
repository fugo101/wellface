#!/usr/bin/env bash
# Runs the fixed profiling scenario of the settings-ready spec in the
# simulator and reads the result: the default face, heart rate changing about
# every second (the simulator's default complication data), 30 s in high
# power, then 3 minutes in Always On. Drives the simulator's menus by UI
# scripting: the simulator runs hidden in the background and only its menu
# items are clicked and its memory viewer read, so the screen, the keyboard
# focus and the mouse stay free and the Mac stays usable (about 4 minutes).
# It needs macOS, the Accessibility permission for the app that runs it
# (Terminal; it can be started with `open -g -a Terminal <file.command>`),
# and the display awake and the screen unlocked: menus cannot be clicked in a
# locked session, and the script stops (exit 2) with the reason.
#
# Usage: scripts/profile-sim.sh <file.prg> <out dir> [run name]
#   The PRG must be a build with profiling support (scripts/build-profile.sh)
#   and have its .prg.debug.xml next to it. Writes <out dir>/<run>.PRF (the
#   profiler's own log), <run>.txt (tools/profile/prf.py's table) and
#   <run>-memory.txt (the memory viewer's figures). The simulator is
#   restarted first.
#
# Exit codes: 0 measured, 2 could not run.
source "$(dirname "$0")/common.sh"

[[ $# -eq 2 || $# -eq 3 ]] || die "usage: scripts/profile-sim.sh <file.prg> <out dir> [run name]"
PRG="$1"
OUT="$2"
RUN="${3:-$(basename "$PRG" .prg)}"
DEBUG_XML="$PRG.debug.xml"
[[ -f "$PRG" ]] || die "$PRG not found"
[[ -f "$DEBUG_XML" ]] || die "$DEBUG_XML not found"
[[ "$(uname)" == "Darwin" ]] || die "profiling by script needs macOS (osascript)"
sim_preflight
mkdir -p "$OUT"
LOGS="${TMPDIR%/}/com.garmin.connectiq/GARMIN/APPS/LOGS"
AWAKE=30
ALWAYS_ON=180

# Clicks a menu item of the simulator, which stays hidden in the background:
# System Events clicks menu items of an app that is not in front.
menu() {   # menu <menu> <item> [<sub item>]
    local item="menu item \"$2\" of menu 1 of menu bar item \"$1\" of menu bar 1"
    [[ $# -eq 3 ]] && item="menu item \"$3\" of menu 1 of $item"
    osascript -e "tell application \"System Events\" to tell process \"simulator\" to click $item" >/dev/null \
        || die "could not click $1 > $2${3:+ > $3} (Accessibility permission for this terminal? $(sim_not_ready))"
}

# prf_size <file>: its size in bytes, or 0.
prf_size() {
    stat -f %z "$1" 2>/dev/null || echo 0
}

# The Mac neither sleeps nor turns the display off while this runs: the menus
# cannot be clicked once the screen locks.
caffeinate -di -w $$ &

echo "restarting the simulator"
quit_sim
start_sim
wait_for_sim
sleep 2

started="$(mktemp)"
log="$(mktemp)"
trap 'stop_monkeydo; rm -f "$started" "$log" "${COMPILE_LOG:-}"' EXIT
echo "loading $PRG; the profiler starts with it"
menu Settings "Display Mode" "High Power"
start_monkeydo "$log" "$PRG" "$DEVICE"

# The profiler starts with the app and writes its log as it runs: wait for a
# log newer than the load that grows.
prf=""
size=0
for _ in $(seq 1 30); do
    sleep 1
    [[ -n "$prf" ]] || prf="$(find "$LOGS" -name '*.PRF' -newer "$started" 2>/dev/null | head -1)"
    [[ -n "$prf" ]] || continue
    [[ $size -gt 0 && "$(prf_size "$prf")" -gt $size ]] && break
    size="$(prf_size "$prf")"
done
[[ -n "$prf" && "$(prf_size "$prf")" -gt $size && $size -gt 0 ]] \
    || die "the profiler wrote no growing .PRF log (is $PRG built with -k?)"

echo "awake for $AWAKE s"
sleep "$AWAKE"
echo "Always On for $ALWAYS_ON s"
sim_preflight
menu Settings "Display Mode" "Always-On"
sleep "$ALWAYS_ON"

# The memory viewer is a window: System Events reads it while the simulator
# stays in the background, then closes it.
sim_preflight
menu File "View Memory"
osascript -e 'tell application "System Events" to tell process "simulator"' \
    -e 'repeat 20 times' \
    -e 'if exists window "Active Memory" then exit repeat' \
    -e 'delay 0.5' \
    -e 'end repeat' \
    -e 'set texts to value of every static text of window "Active Memory"' \
    -e 'click (first button of window "Active Memory" whose subrole is "AXCloseButton")' \
    -e 'return texts' \
    -e 'end tell' 2>/dev/null \
    | tr ',' '\n' | sed 's/^ //' | grep -E "Memory|Objects" >"$OUT/$RUN-memory.txt" \
    || echo "warning: could not read File > View Memory; $OUT/$RUN-memory.txt is empty" >&2

# Killing the app ends the profiler's run and its log: unlike the profiler's
# Stop button, this menu item can be clicked in the background.
echo "stopping the app and the profiler"
menu File "Kill App"
size=-1
for _ in $(seq 1 30); do
    sleep 2
    [[ "$(prf_size "$prf")" -ne $size ]] || break
    size="$(prf_size "$prf")"
done
stop_monkeydo

cp "$prf" "$OUT/$RUN.PRF"
python3 -I "$ROOT/tools/profile/prf.py" "$OUT/$RUN.PRF" "$DEBUG_XML" >"$OUT/$RUN.txt"
echo "wrote $OUT/$RUN.PRF, $OUT/$RUN.txt and $OUT/$RUN-memory.txt"

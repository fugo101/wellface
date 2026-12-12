#!/usr/bin/env bash
# Screenshots of the face in the simulator for fixed scenarios, to compare a
# change against captures taken before it. Builds the capture face
# (tools/capture) once per scenario and theme, loads it into the simulator,
# waits for its ready marker and captures the simulator window, for every
# device in manifest.xml (CIQ_DEVICE=<id> captures one device only). A device
# that fails does not stop the next one; a summary line per device comes at
# the end. macOS only: it uses osascript and screencapture, so the terminal
# needs the Screen Recording permission (not Accessibility).
# It never takes the screen, the keyboard focus or the mouse: the simulator
# runs hidden in the background and its window is captured by its id. The
# window is placed on the main display (a simulator found elsewhere is quit
# and started again), so captures come out at the main display's scale. The
# display must stay awake and the screen unlocked: the window server draws no
# window otherwise, and the script stops (exit 2) with the reason.
#
# Usage: scripts/capture.sh <out dir> [--gate | --w2 <frame>] [--compare <dir> [--tolerance N]]
#                           [--build-only [--timing]]
#   Writes <out dir>/<device>/<theme>/<scenario>.png.
#   Without --gate: every scenario in one theme. The face is captured in the
#   mint theme, whatever theme the built-in face config names, so captures
#   stay comparable; CAPTURE_THEME=<theme name> (for example volt) captures
#   another theme.
#   --gate: the FR265 gate's captures (docs/build.md, "FR265 gate (M3)"):
#   every scenario in mint, plus frame1 and frame12 in each other theme of
#   source/v1/Theme.mc (31 captures per device with 10 themes). CAPTURE_THEME
#   set together with --gate is an error (exit 2).
#   --compare <dir>: also compares each capture with the one at the same path
#   under <dir> and reports the number of differing pixels (title bar and
#   status bar excluded).
#   --tolerance N: allow differences of up to N in each 8-bit color channel
#   with --compare (default 0).
#   --w2 <frame>: capture a Wellface 2 catalog frame and write its draw
#   counts beside its PNG as <frame>.draws. The default theme is mint.
#   --w2 all: capture every design frame for the device, plus the 360
#   snap-boundary cases (also selectable as --w2 snap-bb-<BB>).
#   --build-only: write PRGs to the same paths instead of taking captures.
#   --timing: build a Wellface 2 PRG for scripts/timing-sim.sh.
#   CAPTURE_FULL_REPAINT=1 forces the renderer's full repaint (its fallback
#   when the graphics pool has no room) instead of the per-second path, for
#   every capture of the run; an awake capture whose log lacks the forced
#   full repaint line stops that device (exit 2).
#   Each capture waits for the line "capture: ready <theme> <scenario>",
#   which the capture face prints once its final frame is painted, in the log
#   of the monkeydo that loaded it, then 1 s more for the window to show the
#   frame. No such line within 60 s, or monkeydo stopping first, prints
#   monkeydo's log and stops that device (exit 2).
#   Before each device's first capture, its build is loaded and captured once
#   and that capture thrown away: the first capture after the simulator starts
#   or changes device can differ around the face while its window is not yet
#   focused. The warm-up capture must have the window's size at the main
#   display's scale (exit 2 otherwise), and every capture the warm-up
#   capture's size: when the simulator window moves to a display with another
#   scale, that device's captures start over at the new size, up to twice,
#   then stop (exit 2).
#
# Exit codes, per device and for the run (the worst device's): 0 captured
# (and, with --compare, every capture matches within tolerance), 1 a capture differs or is
# missing, 2 could not run.

# The functions run through for_each_device, which shellcheck cannot follow.
# shellcheck disable=SC2329
JUNGLE="$(cd "$(dirname "$0")/.." && pwd)/tools/capture/monkey.jungle"
source "$(dirname "$0")/common.sh"

SCENARIOS=(frame1 frame1sec00 frame2 frame3 frame5 frame7 frame11 frame11b frame12 goalReached warning longSteps steps100000)
# The gate: every scenario in GATE_THEME, GATE_SCENARIOS (high power and
# Always On) in every other theme.
GATE_THEME=mint
GATE_SCENARIOS=(frame1 frame12)
SCENARIO_DIR="$ROOT/tools/capture/scenario"
# The capture face's own app id, so it never replaces Wellface.
CAPTURE_APP_ID="e533b2a9-e8ed-46fb-bc89-0bdf8da05e30"
PYTHON="$ROOT/.venv/bin/python"
# Seconds to wait for the capture face's ready marker after loading it, and
# then for the simulator window to show the painted frame.
READY_TIMEOUT=60
SETTLE=1
# The line the face's renderer logs when CAPTURE_FULL_REPAINT=1 forces its
# full repaint (Renderer.fallBack).
FORCED_LINE="wellface: no room for the minute layer (forced), full repaint"
# How many times a device's captures start over when the simulator window
# comes out at another size (another display scale) during the run.
SIZE_RESTARTS=2

USAGE="usage: scripts/capture.sh <out dir> [--gate | --w2 <frame>] [--compare <dir> [--tolerance N]] [--build-only [--timing]]"
[[ $# -ge 1 && "$1" != -* ]] || die "$USAGE"
OUT="$1"
shift
GATE=0
BEFORE=""
TOLERANCE=0
W2=false
W2_FRAME=""
BUILD_ONLY=false
TIMED=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --gate) GATE=1; shift ;;
        --compare) [[ $# -ge 2 ]] || die "$USAGE"; BEFORE="$2"; shift 2 ;;
        --tolerance)
            if [[ $# -lt 2 || ! "$2" =~ ^[0-9]{1,3}$ ]] || (( 10#$2 > 255 )); then
                die "--tolerance needs a value between 0 and 255"
            fi
            TOLERANCE=$((10#$2)); shift 2 ;;
        --w2) [[ $# -ge 2 && "$2" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || die "$USAGE"
            W2=true; W2_FRAME="$2"; shift 2 ;;
        --build-only) BUILD_ONLY=true; shift ;;
        --timing) TIMED=true; shift ;;
        *) die "$USAGE" ;;
    esac
done
[[ "$TOLERANCE" == 0 || -n "$BEFORE" ]] || die "--tolerance needs --compare"
if [[ "$BUILD_ONLY" == true ]]; then
    [[ -z "$BEFORE" ]] || die "--compare needs captures"
else
    [[ "$(uname)" == "Darwin" ]] || die "capturing needs macOS (osascript, screencapture)"
    sim_preflight
    # The Mac neither sleeps nor turns the display off while this runs.
    caffeinate -di -w $$ &
fi
if [[ "$TIMED" == true ]]; then
    if [[ "$BUILD_ONLY" != true || "$W2" != true || "$W2_FRAME" == aod* || "$W2_FRAME" == all ]]; then
        die "--timing needs --build-only and an awake Wellface 2 frame"
    fi
    [[ "${CAPTURE_FULL_REPAINT:-}" != 1 ]] || die "--timing needs the buffer ladder"
    JUNGLE="$JUNGLE;$ROOT/tools/capture/timing.jungle"
elif [[ "$W2" == true ]]; then
    JUNGLE="$JUNGLE;$ROOT/tools/capture/wellface2.jungle"
fi
if [[ -n "$BEFORE" ]]; then
    [[ -d "$BEFORE" ]] || die "$BEFORE is not a folder"
    if [[ ! -x "$PYTHON" ]] || ! "$PYTHON" -I -c "import PIL" 2>/dev/null; then
        die "no .venv with Pillow; run scripts/gen-fonts.sh once to create it"
    fi
fi

# The theme names in source/v1/Theme.mc, in its order. An unknown name would
# silently capture mint (the fallback theme), so names are checked against it.
THEMES="$(sed -n 's/^[[:blank:]]*const [A-Z][A-Z]* = "\([a-z][a-z]*\)";$/\1/p' "$ROOT/source/v1/Theme.mc")"
[[ -n "$THEMES" ]] || die "no theme names found in source/v1/Theme.mc"
is_theme() { grep -qx "$1" <<<"$THEMES"; }
if [[ "$W2" == true ]]; then
    [[ $GATE -eq 0 ]] || die "--gate is for the V1 captures"
    FORCED_LINE="wellface: full repaint (forced)"
    if [[ "$W2_FRAME" == all || "$W2_FRAME" == snap-bb-* ]]; then
        [[ -z "${CAPTURE_THEME:-}" ]] || die "CAPTURE_THEME does not apply to this Wellface 2 set"
        if [[ "$W2_FRAME" == snap-bb-* ]]; then
            export CIQ_DEVICE="${CIQ_DEVICE:-fr265s}"
        fi
    elif ! grep -qF "    function ${W2_FRAME//-/_}() as Snapshot {" "$ROOT/catalog/CatalogSnapshots.mc"; then
        die "unknown Wellface 2 frame: $W2_FRAME"
    fi
    THEMES="$(sed -n 's/.*name.equals("\([a-z][a-z]*\)").*/\1/p' "$ROOT/source/Theme.mc")"$'\nmint'
    SCENARIOS=("$W2_FRAME")
fi

# The captures of a run, with an optional Body Battery override.
CAP_THEMES=()
CAP_SCENARIOS=()
CAP_BB=()
add_capture() { CAP_THEMES+=("$1"); CAP_SCENARIOS+=("$2"); CAP_BB+=("${3:-null}"); }
if [[ $GATE -eq 1 ]]; then
    [[ -z "${CAPTURE_THEME:-}" ]] || die "CAPTURE_THEME does not apply to --gate, which captures every theme"
    is_theme "$GATE_THEME" || die "no theme \"$GATE_THEME\" in source/v1/Theme.mc"
    for scenario in "${SCENARIOS[@]}"; do add_capture "$GATE_THEME" "$scenario"; done
    for theme in $THEMES; do
        [[ "$theme" != "$GATE_THEME" ]] || continue
        for scenario in "${GATE_SCENARIOS[@]}"; do add_capture "$theme" "$scenario"; done
    done
else
    THEME="${CAPTURE_THEME:-mint}"
    is_theme "$THEME" || die "unknown theme \"$THEME\" in CAPTURE_THEME (theme names are lowercase)"
    for scenario in "${SCENARIOS[@]}"; do add_capture "$THEME" "$scenario"; done
fi

prepare_device() {
    if [[ "$W2_FRAME" != all && "$W2_FRAME" != snap-bb-* ]]; then
        return 0
    fi
    local list theme scenario bb
    list="$(python3 -I "$ROOT/tools/capture/scenarios.py" "$DEVICE" "$W2_FRAME")"
    CAP_THEMES=()
    CAP_SCENARIOS=()
    CAP_BB=()
    while read -r theme scenario bb; do
        add_capture "$theme" "$scenario" "$bb"
    done <<<"$list"
}

FULL_REPAINT=false
[[ "${CAPTURE_FULL_REPAINT:-}" == "1" ]] && FULL_REPAINT=true
mkdir -p "$OUT" "$SCENARIO_DIR"

# The capture face's manifest (tools/capture/monkey.jungle points at it): the
# main manifest.xml with the capture face's app id and entry, so it builds for
# the same devices with the same permissions.
CAPTURE_APP_ID="$CAPTURE_APP_ID" perl -0pe '
    s{<iq:application\b[^>]*>}{
        my $tag = $&;
        $tag =~ s/\sid="[^"]*"/ id="$ENV{CAPTURE_APP_ID}"/;
        $tag =~ s/\sentry="[^"]*"/ entry="CaptureApp"/;
        $tag
    }e;
    s{^(<\?xml[^>]*\?>\n)}{$1<!-- Written by scripts/capture.sh from manifest.xml; do not edit. -->\n};
' "$ROOT/manifest.xml" >"$SCENARIO_DIR/manifest.xml"
if ! grep -q "<iq:application id=\"$CAPTURE_APP_ID\"" "$SCENARIO_DIR/manifest.xml" \
        || ! grep -q ' entry="CaptureApp"' "$SCENARIO_DIR/manifest.xml"; then
    die "could not write the capture face's manifest from manifest.xml"
fi

# build_capture <theme> <scenario> <file.prg> <bb>: the capture face for $DEVICE.
build_capture() {
    local snapshot=normal
    if [[ "$W2" == true && "$4" == null ]]; then
        snapshot="${2//-/_}"
    fi
    cat >"$SCENARIO_DIR/Scenario.mc" <<EOF
module CaptureScenario {
    const NAME = "$2";
    const THEME = "$1";
    const FULL_REPAINT = $FULL_REPAINT;
    const WELLFACE2 = $W2;
    const TIMED = $TIMED;
    (:wellface2)
    const BB = $4;

    (:wellface2)
    function snapshot() as Snapshot {
        return CatalogSnapshots.$snapshot();
    }
}
EOF
    if [[ "$TIMED" == true ]]; then
        compile "$3" -r --build-stats 0
    elif [[ "$BUILD_ONLY" == true ]]; then
        compile "$3"
    else
        compile "$3" >/dev/null
    fi
}

build_device() {
    local i theme prg
    prepare_device
    for ((i = 0; i < ${#CAP_THEMES[@]}; i++)); do
        theme="${CAP_THEMES[$i]}"
        prg="$OUT/$DEVICE/$theme/${CAP_SCENARIOS[$i]}.prg"
        mkdir -p "$OUT/$DEVICE/$theme"
        build_capture "$theme" "${CAP_SCENARIOS[$i]}" "$prg" "${CAP_BB[$i]}"
        echo "built $prg"
    done
}

# The log of the monkeydo that shoot runs, for the traps.
SHOOT_LOG=""

# shoot <file.prg> <file.png> <theme> <scenario> [draw count file]: loads the PRG into the
# simulator, waits for the capture face's ready marker in this monkeydo's own
# log (so an app still running from the previous load cannot satisfy it),
# lets the window show the painted frame, and captures the window (by its
# id, so it may be hidden or covered).
shoot() {
    local prg="$1" png="$2" marker="capture: ready $3 $4" log pid id err="" state start alive show_log=""
    log="$(mktemp)"
    SHOOT_LOG="$log"
    # Interrupted (Ctrl+C, which never reaches monkeydo in its own process
    # group) or stopped: monkeydo goes too. The EXIT trap stays compile's.
    trap 'stop_monkeydo; rm -f "$SHOOT_LOG"; exit 130' INT
    trap 'stop_monkeydo; rm -f "$SHOOT_LOG"; exit 143' TERM
    for _ in $(seq 1 30); do
        start_monkeydo "$log" "$prg" "$DEVICE"
        pid=$MONKEYDO_PID
        # state: "" while waiting, then ready, stopped (monkeydo exited) or
        # timeout. Whether monkeydo still runs is read before the log, so a
        # marker printed just before it exits is not missed.
        state=""
        start=$SECONDS
        while [[ -z "$state" ]]; do
            alive=1
            kill -0 "$pid" 2>/dev/null || alive=0
            if grep -qxF "$marker" "$log"; then
                state=ready
            elif [[ $alive -eq 0 ]]; then
                state=stopped
            elif (( SECONDS - start >= READY_TIMEOUT )); then
                state="timeout"
            else
                sleep 0.2
            fi
        done
        if [[ "$state" != stopped ]] || ! grep -q "Unable to connect to simulator" "$log"; then
            break
        fi
        state=unreachable
        stop_monkeydo
        sleep 2   # the simulator is still starting
    done
    case "$state" in
        ready) sleep "$SETTLE" ;;   # the window shows the frame after onUpdate returns
        unreachable) err="could not reach the simulator" ;;
        stopped) err="monkeydo stopped before the capture face printed \"$marker\"" ;;
        timeout) err="the capture face printed no \"$marker\" within $READY_TIMEOUT s (did it crash? see the simulator)" ;;
    esac
    # A forced full repaint must show in the log, or the run would silently
    # capture the per-second path. frame12 paints only the Always On frame.
    if [[ -z "$err" && "$FULL_REPAINT" == true && "$4" != frame12 && "$4" != aod* ]] \
            && ! grep -qxF "$FORCED_LINE" "$log"; then
        err="CAPTURE_FULL_REPAINT=1, but the capture face did not log \"$FORCED_LINE\""
    fi
    if [[ -z "$err" && "$W2" == true ]]; then
        if grep -qF 'wellface: no room for the ' "$log"; then
            err="the Wellface 2 renderer fell back after a graphics pool allocation failed"
        elif ! grep -xE 'capture: (draws|budget) static=[0-9]+ minute=[0-9]+ second=[0-9]+' \
                "$log" >"${5:-/dev/null}"; then
            err="the Wellface 2 capture did not log its draw counts"
        fi
    fi
    [[ -z "$err" ]] || show_log=1
    # monkeydo is stopped before any error, so it never stays attached to the
    # simulator while the next device runs.
    if [[ -z "$err" ]]; then
        err="$(sim_not_ready)"
    fi
    if [[ -z "$err" ]]; then
        id="$(window_id)" || id=""
        if [[ -z "$id" ]]; then
            err="no simulator window found (Screen Recording permission? screen locked or display asleep?)"
        # Just after the simulator starts, its window can refuse one capture;
        # a second try a moment later works.
        elif ! screencapture -x -o -l"$id" "$png" \
                && ! { sleep 2; screencapture -x -o -l"$id" "$png"; }; then
            err="screencapture failed (Screen Recording permission? screen locked or display asleep?)"
        fi
    fi
    stop_monkeydo
    if [[ -n "$show_log" ]]; then
        echo "monkeydo log:" >&2
        mask_key <"$log" >&2
    fi
    rm -f "$log"
    trap - INT TERM
    [[ -z "$err" ]] || die "$err"
}

# png_size <file.png>: its size in pixels, as WIDTHxHEIGHT (sips is part of
# macOS, so this needs no .venv).
png_size() {
    sips -g pixelWidth -g pixelHeight "$1" 2>/dev/null \
        | awk '/pixelWidth/ { w = $2 } /pixelHeight/ { h = $2 } END { if (w && h) print w "x" h }'
}

# start_capture_sim: starts the simulator hidden with its window on the main
# display. A running simulator whose window is elsewhere is quit first: its
# window is never moved by script.
start_capture_sim() {
    local window
    window="$(sim_window)" || window=""
    if [[ -n "$window" && "${window##* }" != 1 ]]; then
        echo "the simulator window is not on the main display: restarting the simulator"
        quit_sim
    fi
    seed_sim_window
    start_sim
}

# check_scale <file.png>: fails (status 1, with the reason) unless the
# capture is the simulator window's size at the main display's scale, so base
# and branch captures always match.
check_scale() {
    local window width height scale expected got
    window="$(sim_window)" || window=""
    if [[ -z "$window" ]]; then
        echo "error: no simulator window found" >&2
        return 1
    fi
    read -r _ width height scale _ <<<"$window"
    expected="$(awk -v w="$width" -v h="$height" -v s="$scale" 'BEGIN { printf "%dx%d", w * s, h * s }')"
    got="$(png_size "$1")"
    [[ "$got" != "$expected" ]] || return 0
    echo "error: the capture is ${got:-of unknown size}, the window ${width}x${height} points at the main display's scale $scale gives $expected: keep the simulator window on the main display" >&2
    return 1
}

# capture_device: every capture of the run for $DEVICE, then the comparison.
# Every capture must have the size of the device's warm-up capture: the
# simulator window moved to a display with another scale (a Retina display
# and an external one, say) gives another size, and a run mixing the two
# cannot be compared. The device's captures then start over at the new size,
# up to SIZE_RESTARTS times.
capture_device() {
    local prg="$BIN/$DEVICE/capture.prg" i theme scenario png warmup cmp status=0
    local size="" got restarts=0
    local names=()
    prepare_device
    mkdir -p "$BIN/$DEVICE"
    start_capture_sim
    i=0
    while [[ $i -lt ${#CAP_THEMES[@]} ]]; do
        theme="${CAP_THEMES[$i]}"
        scenario="${CAP_SCENARIOS[$i]}"
        png="$OUT/$DEVICE/$theme/$scenario.png"
        build_capture "$theme" "$scenario" "$prg" "${CAP_BB[$i]}"
        mkdir -p "$OUT/$DEVICE/$theme"   # after the build, so a failed build leaves no folder
        if [[ $i -eq 0 ]]; then
            # Warm-up: the same build loaded and captured once, thrown away.
            warmup="$(mktemp -d)"
            shoot "$prg" "$warmup/warmup.png" "$theme" "$scenario"
            size="$(png_size "$warmup/warmup.png")"
            check_scale "$warmup/warmup.png" || { rm -f "$warmup/warmup.png"; rmdir "$warmup"; exit 2; }
            rm -f "$warmup/warmup.png"
            rmdir "$warmup"
            [[ -n "$size" ]] || die "could not read the size of the warm-up capture"
        fi
        shoot "$prg" "$png" "$theme" "$scenario" "${png%.png}.draws"
        got="$(png_size "$png")"
        if [[ "$got" != "$size" ]]; then
            [[ $restarts -lt $SIZE_RESTARTS ]] \
                || die "$png is ${got:-of unknown size}, the warm-up capture $size: the simulator window keeps changing display scale; keep it on one display"
            restarts=$((restarts + 1))
            echo "$png is ${got:-of unknown size}, the warm-up capture $size: the simulator window changed display scale, capturing every scenario again"
            names=()
            i=0
            continue
        fi
        echo "captured $png"
        names+=("$DEVICE/$theme/$scenario")
        i=$((i + 1))
    done
    echo "${#names[@]} captures" >"$DEVICE_NOTE"
    [[ -n "$BEFORE" ]] || exit 0

    cmp="$(mktemp)"
    "$PYTHON" -I "$ROOT/tools/capture/compare.py" --tolerance "$TOLERANCE" "$BEFORE" "$OUT" "${names[@]}" >"$cmp" \
        || status=$?
    cat "$cmp"
    tail -1 "$cmp" >"$DEVICE_NOTE"
    rm -f "$cmp"
    exit "$status"
}

if [[ "$TOLERANCE" != 0 ]]; then
    STATUS_TEXT=("captured, within tolerance $TOLERANCE" "captures differ or are missing" "could not run")
elif [[ -n "$BEFORE" ]]; then
    STATUS_TEXT=("captured, identical" "captures differ or are missing" "could not run")
else
    STATUS_TEXT=("captured" "-" "could not run")
fi
# Ctrl+C ends the run, not just the device being captured: the device's
# subshell stops its monkeydo and exits, then this trap runs.
trap 'exit 130' INT
if [[ "$BUILD_ONLY" == true ]]; then
    STATUS_TEXT=("built" "-" "could not build")
    for_each_device build_device
fi
for_each_device capture_device

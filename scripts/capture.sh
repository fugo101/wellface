#!/usr/bin/env bash
# Screenshots of the face in the simulator for fixed scenarios, to compare a
# change against captures taken before it. Builds the capture face
# (tools/capture) once per scenario and theme, loads it into the simulator and
# captures the simulator window, for every device in manifest.xml
# (CIQ_DEVICE=<id> captures one device only). A device that fails does not
# stop the next one; a summary line per device comes at the end. macOS only:
# it uses osascript and screencapture, so the terminal needs the Screen
# Recording permission.
#
# Usage: scripts/capture.sh <out dir> [--gate] [--compare <dir>]
#   Writes <out dir>/<device>/<theme>/<scenario>.png.
#   Without --gate: every scenario in one theme. The face is captured in the
#   mint theme, whatever theme the built-in face config names, so captures
#   stay comparable; CAPTURE_THEME=<theme name> (for example volt) captures
#   another theme.
#   --gate: the FR265 gate's captures (docs/build.md, "FR265 gate (M3)"):
#   every scenario in mint, plus frame1 and frame12 in each other theme of
#   source/Theme.mc (31 captures per device with 10 themes). CAPTURE_THEME
#   set together with --gate is an error (exit 2).
#   --compare <dir>: also compares each capture with the one at the same path
#   under <dir> and reports the number of differing pixels (title bar and
#   status bar excluded).
#   CAPTURE_FULL_REPAINT=1 forces the renderer's full repaint (its fallback
#   when the graphics pool has no room) instead of the per-second path, for
#   every capture of the run.
#   Before each device's first capture, its build is loaded and captured once
#   and that capture thrown away: the first capture after the simulator starts
#   or changes device can differ around the face while its window is not yet
#   focused.
#
# Exit codes, per device and for the run (the worst device's): 0 captured
# (and, with --compare, every capture identical), 1 a capture differs or is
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

USAGE="usage: scripts/capture.sh <out dir> [--gate] [--compare <dir>]"
[[ $# -ge 1 && "$1" != -* ]] || die "$USAGE"
OUT="$1"
shift
GATE=0
BEFORE=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --gate) GATE=1; shift ;;
        --compare) [[ $# -ge 2 ]] || die "$USAGE"; BEFORE="$2"; shift 2 ;;
        *) die "$USAGE" ;;
    esac
done
[[ "$(uname)" == "Darwin" ]] || die "capturing needs macOS (osascript, screencapture)"
if [[ -n "$BEFORE" ]]; then
    [[ -d "$BEFORE" ]] || die "$BEFORE is not a folder"
    if [[ ! -x "$PYTHON" ]] || ! "$PYTHON" -I -c "import PIL" 2>/dev/null; then
        die "no .venv with Pillow; run scripts/gen-fonts.sh once to create it"
    fi
fi

# The theme names in source/Theme.mc, in its order. An unknown name would
# silently capture mint (the fallback theme), so names are checked against it.
THEMES="$(sed -n 's/^    const [A-Z]* = "\([a-z]*\)";$/\1/p' "$ROOT/source/Theme.mc")"
[[ -n "$THEMES" ]] || die "no theme names found in source/Theme.mc"
is_theme() { grep -qx "$1" <<<"$THEMES"; }

# The captures of a run, as two parallel lists.
CAP_THEMES=()
CAP_SCENARIOS=()
add_capture() { CAP_THEMES+=("$1"); CAP_SCENARIOS+=("$2"); }
if [[ $GATE -eq 1 ]]; then
    [[ -z "${CAPTURE_THEME:-}" ]] || die "CAPTURE_THEME does not apply to --gate, which captures every theme"
    is_theme "$GATE_THEME" || die "no theme \"$GATE_THEME\" in source/Theme.mc"
    for scenario in "${SCENARIOS[@]}"; do add_capture "$GATE_THEME" "$scenario"; done
    for theme in $THEMES; do
        [[ "$theme" != "$GATE_THEME" ]] || continue
        for scenario in "${GATE_SCENARIOS[@]}"; do add_capture "$theme" "$scenario"; done
    done
else
    THEME="${CAPTURE_THEME:-mint}"
    is_theme "$THEME" \
        || die "unknown theme \"$THEME\" in CAPTURE_THEME (theme names are lowercase, as in source/Theme.mc)"
    for scenario in "${SCENARIOS[@]}"; do add_capture "$THEME" "$scenario"; done
fi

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

# The CGWindowID of the simulator's device window, so it is captured even
# when another window covers it.
window_id() {
    osascript -l JavaScript -e '
        ObjC.import("CoreGraphics");
        const list = ObjC.castRefToObject($.CGWindowListCopyWindowInfo(0, 0));
        let id = "";
        for (let i = 0; i < list.count; i++) {
            const w = list.objectAtIndex(i);
            const name = ObjC.unwrap(w.objectForKey("kCGWindowName"));
            if (typeof name === "string" && name.startsWith("CIQ Simulator")) {
                id = String(ObjC.unwrap(w.objectForKey("kCGWindowNumber")));
            }
        }
        id;'
}

# build_capture <theme> <scenario> <file.prg>: the capture face for $DEVICE.
build_capture() {
    printf 'module CaptureScenario {\n    const NAME = "%s";\n    const THEME = "%s";\n    const FULL_REPAINT = %s;\n}\n' \
        "$2" "$1" "$FULL_REPAINT" >"$SCENARIO_DIR/Scenario.mc"
    compile "$3" >/dev/null
}

# shoot <file.prg> <file.png>: loads the PRG into the simulator and captures
# its window.
shoot() {
    local prg="$1" png="$2" log pid id err="" loaded=0
    log="$(mktemp)"
    for _ in $(seq 1 30); do
        "$CIQ_SDK/bin/monkeydo" "$prg" "$DEVICE" >"$log" 2>&1 &
        pid=$!
        sleep 5   # loading and the first update
        if ! grep -q "Unable to connect to simulator" "$log"; then
            loaded=1
            break
        fi
        wait "$pid" 2>/dev/null || true
    done
    [[ $loaded -eq 1 ]] || { rm -f "$log"; die "could not reach the simulator"; }
    # monkeydo is stopped before any error, so it never stays attached to the
    # simulator while the next device runs.
    id="$(window_id)" || id=""
    if [[ -z "$id" ]]; then
        err="no simulator window found (Screen Recording permission? screen locked or display asleep?)"
    elif ! screencapture -x -o -l"$id" "$png"; then
        err="screencapture failed (Screen Recording permission? screen locked or display asleep?)"
    fi
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    rm -f "$log"
    [[ -z "$err" ]] || die "$err"
}

# capture_device: every capture of the run for $DEVICE, then the comparison.
capture_device() {
    local prg="$BIN/$DEVICE/capture.prg" i theme scenario png warmup cmp status=0
    local names=()
    mkdir -p "$BIN/$DEVICE"
    "$CIQ_SDK/bin/connectiq"   # starts the simulator, or focuses it if running
    for i in "${!CAP_THEMES[@]}"; do
        theme="${CAP_THEMES[$i]}"
        scenario="${CAP_SCENARIOS[$i]}"
        png="$OUT/$DEVICE/$theme/$scenario.png"
        build_capture "$theme" "$scenario" "$prg"
        mkdir -p "$OUT/$DEVICE/$theme"   # after the build, so a failed build leaves no folder
        if [[ $i -eq 0 ]]; then
            # Warm-up: the same build loaded and captured once, thrown away.
            warmup="$(mktemp -d)"
            shoot "$prg" "$warmup/warmup.png"
            rm -rf "$warmup"
        fi
        shoot "$prg" "$png"
        echo "captured $png"
        names+=("$DEVICE/$theme/$scenario")
    done
    echo "${#names[@]} captures" >"$DEVICE_NOTE"
    [[ -n "$BEFORE" ]] || exit 0

    cmp="$(mktemp)"
    "$PYTHON" -I "$ROOT/tools/capture/compare.py" "$BEFORE" "$OUT" "${names[@]}" >"$cmp" \
        || status=$?
    cat "$cmp"
    tail -1 "$cmp" >"$DEVICE_NOTE"
    rm -f "$cmp"
    exit "$status"
}

if [[ -n "$BEFORE" ]]; then
    STATUS_TEXT=("captured, identical" "captures differ or are missing" "could not run")
else
    STATUS_TEXT=("captured" "-" "could not run")
fi
for_each_device capture_device

#!/usr/bin/env bash
# Shared setup for the Wellface build scripts. Source it, do not run it.
#
# Needs:
#   CIQ_DEV_KEY  path to the developer key (RSA 4096, DER). Never printed.
#   CIQ_SDK      optional; defaults to the SDK the SDK Manager marked as current.
#   JUNGLE       optional; the jungle to build, set by the script (default: the face).
#   CIQ_DEVICE   optional; the device to build for (default: fr265, the maintained device).
#                Scripts that use for_each_device run that device only, else
#                every device in manifest.xml.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEVICE="${CIQ_DEVICE:-fr265}"
BIN="$ROOT/bin"
JUNGLE="${JUNGLE:-$ROOT/monkey.jungle}"

die() { echo "error: $*" >&2; exit 2; }

# manifest_products: the device ids listed in manifest.xml, one per line.
manifest_products() {
    grep -o '<iq:product id="[^"]*"' "$ROOT/manifest.xml" | sed 's/^.*id="//; s/"$//'
}

# for_each_device <function> [args...]
# Runs <function> [args...] once per device: the one CIQ_DEVICE names, or
# else every device in manifest.xml. Each run is a subshell with DEVICE set,
# so a device that fails (die, a failed command, which exits 2) does not stop
# the next one. Inside it, compile lets a device run although manifest.xml
# lists another device whose files are not installed. The function may write
# a short note for the summary into the file $DEVICE_NOTE. Then prints one
# summary line per device and exits with the worst status (2 > 1 > 0; any
# other status counts as 2). A device interrupted by Ctrl-C or a TERM (130,
# 143) stops the run at once with that status. The caller sets STATUS_TEXT
# to the words for statuses 0, 1 and 2.
for_each_device() {
    local devices device status note worst=0 summary=""
    if [[ -n "${CIQ_DEVICE:-}" ]]; then
        devices="$CIQ_DEVICE"
    else
        # grep finds no product: an empty list, reported just below.
        devices="$(manifest_products || true)"
    fi
    [[ -n "$devices" ]] || die "no <iq:product> found in manifest.xml"
    DEVICE_NOTE="$(mktemp)"
    IN_FOR_EACH_DEVICE=1
    for device in $devices; do
        echo "== $device"
        : >"$DEVICE_NOTE"
        DEVICE="$device"
        # errexit and the ERR trap are off in a subshell run as part of a
        # condition (`|| status=$?`), so it runs as a plain command instead.
        set +e
        (
            set -eE
            trap 'exit 2' ERR
            "$@"
        )
        status=$?
        set -e
        # Interrupted (Ctrl-C, or a TERM): stop, rather than go on with the
        # next device.
        if [[ $status -eq 130 || $status -eq 143 ]]; then
            rm -f "$DEVICE_NOTE"
            exit "$status"
        fi
        [[ $status -le 2 ]] || status=2
        [[ $status -le $worst ]] || worst=$status
        note="$(head -1 "$DEVICE_NOTE")"
        summary="$summary$device: ${STATUS_TEXT[$status]}${note:+ ($note)}"$'\n'
    done
    rm -f "$DEVICE_NOTE"
    echo "== summary"
    printf '%s' "$summary"
    exit "$worst"
}

if [[ -z "${CIQ_SDK:-}" ]]; then
    case "$(uname)" in
        Darwin) cfg="$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg" ;;
        *)      cfg="$HOME/.Garmin/ConnectIQ/current-sdk.cfg" ;;
    esac
    [[ -f "$cfg" ]] || die "no current SDK found; install one with the SDK Manager or set CIQ_SDK"
    CIQ_SDK="$(cat "$cfg")"
fi
CIQ_SDK="${CIQ_SDK%/}"
[[ -x "$CIQ_SDK/bin/monkeyc" ]] || die "CIQ_SDK does not point at a Connect IQ SDK"
command -v java >/dev/null || die "java is not on PATH; install a JDK"

# The key path itself is never echoed, so it cannot leak into logs.
[[ -n "${CIQ_DEV_KEY:-}" ]] || die "CIQ_DEV_KEY is not set (path to your developer key)"
[[ -r "$CIQ_DEV_KEY" ]] || die "CIQ_DEV_KEY does not point at a readable file"

mkdir -p "$BIN"

# Replaces the key path with a placeholder, in case a tool ever echoes it.
# Unbuffered, so a running app's log streams line by line.
mask_key() { KEY="$CIQ_DEV_KEY" perl -pe 'BEGIN { $| = 1; $k = $ENV{KEY} } s/\Q$k\E/<developer key>/g'; }

# App build switches. The theme IDs are the literal names in Themes.named
# plus its fallback, the built-in default in FaceConfigs.
wellface_default_theme() {
    sed -n 's/.*const DEFAULT_THEME = "\([a-z]*\)";/\1/p' "$ROOT/source/FaceConfig.mc"
}

wellface_themes() {
    wellface_default_theme
    sed -n 's/.*name.equals("\([a-z][a-z]*\)").*/\1/p' "$ROOT/source/Theme.mc"
}

# configure_app_build <release|debug|capture>: adds options only for an
# explicit override. Capture uses debug options and paint markers. Release
# accepts only a theme. The overlay lives with build output.
configure_app_build() {
    local kind="$1" theme="${WELLFACE_THEME:-}" snapshot="${WELLFACE_SNAPSHOT:-}"
    local forced="${WELLFACE_FULL_REPAINT:-0}"
    [[ "$forced" =~ ^[01]$ ]] || die "WELLFACE_FULL_REPAINT must be 0 or 1"
    if [[ "$kind" == release && ( -n "$snapshot" || "$forced" == 1 ) ]]; then
        die "WELLFACE_SNAPSHOT and WELLFACE_FULL_REPAINT are debug-only"
    fi
    if [[ -z "$theme" && -z "$snapshot" && "$forced" == 0 ]]; then
        return 0
    fi
    theme="${theme:-$(wellface_default_theme)}"
    if [[ ! "$theme" =~ ^[a-z]+$ ]] || ! wellface_themes | grep -xF "$theme" >/dev/null; then
        die "unknown theme in WELLFACE_THEME: $theme"
    fi

    local reader='new DataReader(config)' extra_sources="" repaint=false
    if [[ -n "$snapshot" ]]; then
        local function_name="${snapshot//-/_}"
        if [[ ! "$snapshot" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] \
                || ! grep -qF "    function $function_name() as Snapshot {" "$ROOT/catalog/CatalogSnapshots.mc"; then
            die "unknown frame in WELLFACE_SNAPSHOT: $snapshot"
        fi
        reader="new CatalogDataReader(config, CatalogSnapshots.$function_name())"
        extra_sources=";$ROOT/catalog;$ROOT/tools/capture/app"
    fi
    [[ "$forced" == 0 ]] || repaint=true

    local paint="" high_power_state=""
    if [[ "$kind" == capture ]]; then
        local mode=true ready="renderer.minuteLayerReady() || FULL_REPAINT"
        if [[ "$snapshot" == aod* ]]; then
            mode=false
            ready=true
            high_power_state=$'\n    var _highPowerPainted as Boolean = false;'
            paint="        if (highPower && !_highPowerPainted) {
            _highPowerPainted = true;
            System.println(\"capture: high power painted $theme $snapshot\");
        }
"
        fi
        paint+="        if (!_ready && highPower == $mode && ($ready)) {
            _ready = true;
            System.println(\"capture: ready $theme $snapshot\");
        }"
    fi
    local options="$BIN/$DEVICE/app-options" dir
    mkdir -p "$options"
    dir="$(mktemp -d "$options/build.XXXXXX")"
    cat >"$dir/AppOptions.mc" <<EOF
// Written by the build script. See docs/build.md.
import Toybox.Lang;
import Toybox.System;

module AppOptions {
    const FULL_REPAINT = $repaint;
    var _ready as Boolean = false;$high_power_state

    function faceConfig() as FaceConfig {
        return new FaceConfig("$theme");
    }

    function reader(config as ResolvedFaceConfig) as DataReader {
        return $reader;
    }

    function afterPaint(highPower as Boolean, renderer as Renderer) as Void {
$paint
    }
}
EOF
    cat >"$dir/options.jungle" <<EOF
base.sourcePath = \$(base.sourcePath);$dir$extra_sources
base.excludeAnnotations = \$(base.excludeAnnotations);defaultappoptions
EOF
    JUNGLE="$JUNGLE;$dir/options.jungle"
}

# compile <output.prg> [extra monkeyc flags...]
# Type checking comes from monkey.jungle (strict). Warnings are shown (-w) and
# any warning fails the build, so the project stays at zero warnings.
compile() {
    local out="$1"; shift
    compile_target "$out" "$DEVICE" "$@"
}

# compile_target <output> <device or empty for a Store package> [extra monkeyc flags...]
compile_target() {
    local out="$1" device="$2"; shift 2
    local status=0
    local target=(-e)
    if [[ -n "$device" ]]; then target=(-d "$device"); fi
    COMPILE_LOG="$(mktemp)"
    trap 'rm -f "${COMPILE_LOG:-}"' EXIT
    "$CIQ_SDK/bin/monkeyc" "${target[@]}" -f "$JUNGLE" -o "$out" \
        -y "$CIQ_DEV_KEY" -w "$@" 2>&1 | mask_key | tee "$COMPILE_LOG" || status=$?
    # Interrupted (Ctrl-C): stop, rather than report a failed build (java
    # exits 130 rather than dying of the signal, so bash would go on).
    if [[ $status -eq 130 || $status -eq 143 ]]; then exit "$status"; fi
    if [[ $status -ne 0 ]] || ! grep -q "BUILD SUCCESSFUL" "$COMPILE_LOG"; then
        if [[ -n "$device" ]] && grep -q "Invalid device id specified" "$COMPILE_LOG"; then
            die "build failed: no device files for $DEVICE (install them with the SDK Manager, or check the id)"
        fi
        die "build failed"
    fi
    # monkeyc warns about a manifest product whose device files are not
    # installed (or a misspelled id) in every device's build, whatever device
    # it builds for. Inside for_each_device that device fails on its own
    # build, so the warning is only reported for the other devices, which
    # still run. Every other build keeps it fatal (zero warnings).
    local manifest_warning="Invalid device id found in the application manifest"
    if grep -q "$manifest_warning" "$COMPILE_LOG"; then
        if [[ -z "$device" || -z "${IN_FOR_EACH_DEVICE:-}" ]]; then
            die "manifest.xml lists a device whose device files are not installed (install them with the SDK Manager); until then every build fails"
        fi
        if [[ -z "${MANIFEST_NOTE_SHOWN:-}" ]]; then
            echo "note: manifest.xml lists a device whose device files are not installed; its own build fails, $DEVICE goes on" >&2
            MANIFEST_NOTE_SHOWN=1   # once per device (each runs in its own subshell)
        fi
    fi
    # No -q after the pipe: it could stop reading early, and the first grep's
    # SIGPIPE would then fail the pipeline (pipefail).
    if grep -i "^WARNING" "$COMPILE_LOG" | grep -v "$manifest_warning" >/dev/null; then
        die "build produced warnings (the project must build with zero warnings)"
    fi
    rm -f "$COMPILE_LOG"
}

# run_in_sim <app.prg>
# Starts the simulator (or focuses it) and loads the app. monkeydo stays
# attached and prints the app's log; press Ctrl+C to detach.
run_in_sim() {
    local prg="$1" out status
    "$CIQ_SDK/bin/connectiq"   # starts the simulator, or focuses it if running
    out="$(mktemp)"
    trap 'rm -f "${COMPILE_LOG:-}" "$out"' EXIT
    for _ in $(seq 1 30); do
        status=0
        "$CIQ_SDK/bin/monkeydo" "$prg" "$DEVICE" 2>&1 | mask_key | tee "$out" || status=$?
        grep -q "Unable to connect to simulator" "$out" || exit "$status"
        sleep 2   # the simulator is still starting
    done
    die "could not reach the simulator"
}

# The rest drives the simulator by script on macOS (scripts/capture.sh,
# scripts/timing-sim.sh, scripts/profile-sim.sh). None of it takes the screen,
# the keyboard focus or the mouse: the simulator runs hidden, its window is
# found and captured by its id, and its menus are clicked through
# accessibility, which works on an app in the background.

# start_sim: starts the simulator hidden and in the background, or leaves a
# running one as it is. run_in_sim keeps `connectiq`, which shows it.
start_sim() {
    open -g -j -a "$CIQ_SDK/bin/ConnectIQ.app"
}

# sim_not_ready: prints why the simulator's window cannot be drawn or driven
# right now, or nothing when it can. The window server draws no window while
# a display sleeps or the screen is locked, and System Events cannot click a
# locked session's menus. Takes about 0.2 s and needs no permission.
sim_not_ready() {
    osascript -l JavaScript -e '
        ObjC.import("CoreGraphics");
        function run() {
            const ids = Ref(), count = Ref();
            $.CGGetOnlineDisplayList(16, ids, count);
            const displays = [$.CGMainDisplayID()];
            for (let i = 0; i < count[0]; i++) displays.push(ids[i]);
            for (const id of displays) {
                if ($.CGDisplayIsAsleep(id)) {
                    return "a display is asleep: wake it and keep it awake while the script runs";
                }
            }
            const session = ObjC.deepUnwrap(ObjC.castRefToObject($.CGSessionCopyCurrentDictionary())) || {};
            if (session.CGSSessionScreenIsLocked) {
                return "the screen is locked: unlock it and keep it unlocked while the script runs";
            }
            if (session.kCGSSessionOnConsoleKey !== 1 && session.kCGSSessionOnConsoleKey !== true) {
                return "this user is not at the screen (another user session is active): switch back to it";
            }
            return "";
        }' 2>/dev/null || echo "could not read the display state (osascript failed)"
}

# sim_preflight: stops the script (exit 2) with the reason when the simulator
# cannot be drawn or driven (see sim_not_ready).
sim_preflight() {
    local why
    why="$(sim_not_ready)"
    [[ -z "$why" ]] || die "$why"
}

# menu <menu> <item> [<sub item>]: clicks a menu item of the simulator, which
# stays hidden in the background: System Events clicks menu items of an app
# that is not in front. Right after the simulator starts, System Events
# sometimes fails (an "Invalid index" error, or -1719 "Can't get menu bar 1"),
# so a failed click is tried up to 3 times, 1 s apart. The exception is a
# cause that sim_not_ready names (a locked screen, a sleeping display or
# another user's session): retrying cannot help, so the script stops at once
# with the reason.
MENU_ATTEMPTS=3
menu() {
    local item="menu item \"$2\" of menu 1 of menu bar item \"$1\" of menu bar 1"
    [[ $# -eq 3 ]] && item="menu item \"$3\" of menu 1 of $item"
    local attempt why err=""
    for attempt in $(seq 1 "$MENU_ATTEMPTS"); do
        if err="$(osascript -e "tell application \"System Events\" to tell process \"simulator\" to click $item" 2>&1 >/dev/null)"; then
            return 0
        fi
        why="$(sim_not_ready)"
        [[ -z "$why" ]] || die "could not click $1 > $2${3:+ > $3} ($why)"
        [[ $attempt -eq $MENU_ATTEMPTS ]] || sleep 1
    done
    die "could not click $1 > $2${3:+ > $3} after $MENU_ATTEMPTS attempts (Accessibility permission for this terminal? ${err##*$'\n'})"
}

# restart_sim: quits a running simulator, starts it hidden and waits until it
# listens for monkeydo. A failed start (LaunchServices error -600 right after
# the simulator quit, or a simulator that never listens) is tried up to 3
# times, 3 s apart; the display and session checks come first and are not
# retried (see menu).
SIM_START_ATTEMPTS=3
restart_sim() {
    local attempt
    for attempt in $(seq 1 "$SIM_START_ATTEMPTS"); do
        sim_preflight
        quit_sim
        # A condition, so a failing start_sim is tested here and wait_for_sim
        # does not wait 30 s for a simulator that was never started.
        if (start_sim && wait_for_sim); then
            return 0
        fi
        [[ $attempt -eq $SIM_START_ATTEMPTS ]] && die "the simulator did not start after $SIM_START_ATTEMPTS attempts"
        echo "note: the simulator did not start (attempt $attempt of $SIM_START_ATTEMPTS), trying again in 3 s" >&2
        sleep 3
    done
}

# sim_window: the simulator's device window as "<CGWindowID> <width> <height>
# <scale> <on main>", or nothing when there is none: its size in points, the
# main display's scale (pixels per point), and 1 when the window's centre is
# on the main display, else 0. Reads the window list, so it needs no
# Accessibility and finds a hidden window or one on another Space.
sim_window() {
    osascript -l JavaScript -e '
        ObjC.import("CoreGraphics");
        ObjC.import("AppKit");
        function run() {
            const list = ObjC.deepUnwrap(ObjC.castRefToObject($.CGWindowListCopyWindowInfo(0, 0))) || [];
            const main = $.CGDisplayBounds($.CGMainDisplayID());
            const scale = $.NSScreen.screens.objectAtIndex(0).backingScaleFactor;
            let found = "";
            for (const w of list) {
                if (typeof w.kCGWindowName !== "string" || !w.kCGWindowName.startsWith("CIQ Simulator")) continue;
                const b = w.kCGWindowBounds;
                const x = b.X + b.Width / 2, y = b.Y + b.Height / 2;
                const onMain = x >= main.origin.x && x < main.origin.x + main.size.width
                    && y >= main.origin.y && y < main.origin.y + main.size.height;
                found = [w.kCGWindowNumber, b.Width, b.Height, scale, onMain ? 1 : 0].join(" ");
            }
            return found;
        }'
}

# window_id: the CGWindowID of the simulator's device window, or nothing.
window_id() {
    local w
    w="$(sim_window)" || return 1
    echo "${w%% *}"
}

# quit_sim: quits a running simulator and waits up to 10 s for it to exit.
quit_sim() {
    pkill -x simulator 2>/dev/null || true
    for _ in $(seq 1 20); do
        pgrep -x simulator >/dev/null || return 0
        sleep 0.5
    done
    die "the simulator did not quit"
}

# wait_for_sim: waits up to 30 s for the simulator to listen for monkeydo.
# Reads its open sockets (lsof) rather than its window: window names are only
# visible to an app with the Screen Recording permission, and connecting to
# the simulator to probe it could disturb the next load.
wait_for_sim() {
    local pid
    for _ in $(seq 1 30); do
        pid="$(pgrep -x simulator | head -1)" || pid=""
        if [[ -n "$pid" ]] && lsof -nP -a -p "$pid" -iTCP -sTCP:LISTEN >/dev/null 2>&1; then
            return 0
        fi
        sleep 1
    done
    die "the simulator did not start"
}

# seed_sim_window: when no simulator runs, sets the window position the next
# one starts at (WindowX and WindowY in simulator.ini) to a point near the
# top left corner of the main display, so captures always come out at the
# main display's scale. Never moves a running simulator's window: it writes
# simulator.ini when it quits.
SIM_INI="$HOME/Library/Application Support/Garmin/ConnectIQ/simulator.ini"
seed_sim_window() {
    local x y
    ! pgrep -x simulator >/dev/null || return 0
    read -r x y < <(osascript -l JavaScript -e '
        ObjC.import("CoreGraphics");
        const b = $.CGDisplayBounds($.CGMainDisplayID());
        (b.origin.x + 40) + " " + (b.origin.y + 40);')
    [[ "$x" =~ ^-?[0-9]+$ && "$y" =~ ^-?[0-9]+$ ]] || die "could not read the main display's position"
    mkdir -p "$(dirname "$SIM_INI")"
    touch "$SIM_INI"
    X="$x" Y="$y" perl -i -pe 's/^WindowX=.*/WindowX=$ENV{X}/; s/^WindowY=.*/WindowY=$ENV{Y}/' "$SIM_INI"
    grep -q '^WindowX=' "$SIM_INI" || echo "WindowX=$x" >>"$SIM_INI"
    grep -q '^WindowY=' "$SIM_INI" || echo "WindowY=$y" >>"$SIM_INI"
}

# The monkeydo that start_monkeydo started, for stop_monkeydo.
MONKEYDO_PID=""

# start_monkeydo <log file> <monkeydo args...>: runs monkeydo in the
# background, in its own process group, writing its output to <log file>.
start_monkeydo() {
    local log="$1"
    shift
    # setpgrp, then exec keeps the pid.
    perl -e 'setpgrp; exec @ARGV or die "exec: $!\n"' \
        "$CIQ_SDK/bin/monkeydo" "$@" >"$log" 2>&1 </dev/null &
    MONKEYDO_PID=$!
}

# stop_monkeydo: stops the monkeydo that start_monkeydo started, if it still
# runs, with everything it started: java, and the native shell that java
# talks to the simulator through, which could otherwise outlive it attached
# to the simulator and wedge the next load (as `pkill -f monkeydo` did). Its
# own process group lets them all go at once.
stop_monkeydo() {
    if [[ -n "$MONKEYDO_PID" ]]; then
        kill -TERM -- "-$MONKEYDO_PID" 2>/dev/null || kill -TERM "$MONKEYDO_PID" 2>/dev/null || true
        wait "$MONKEYDO_PID" 2>/dev/null || true
        MONKEYDO_PID=""
    fi
}

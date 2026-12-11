#!/usr/bin/env bash
# Runs the timing gate of Q74 (docs/decisions.md) in the simulator, each run
# with scripts/timing-sim.sh, and compares the logs with tools/timing/gate.py.
# Round 1: the baseline B0, the branch, B0 again, in one session; the two B0
# runs give the noise band of the session. If the verdict is pass, it stops.
# If any kind is fail or near, round 2 follows: the branch again, then B0
# again, and the verdict is taken over all five logs (three B0, two branch),
# where a kind outside the noise band must be slow in both branch runs to
# fail. There is no third round on its own. Timing runs on one device (the
# FR265 unless CIQ_DEVICE says otherwise).
#
# Like scripts/timing-sim.sh it drives the simulator's menus by UI scripting,
# so it needs macOS, the Accessibility permission for the app that runs it
# (Terminal; it can be started with `open -g -a Terminal <file.command>`), and
# the display awake and the screen unlocked; it stops (exit 2) with the reason
# otherwise. TIMING_AWAKE_SECONDS applies to every run.
#
# Usage: scripts/timing-gate.sh <base.prg> <branch.prg> <out dir> [loads, default 5]
#   Build both PRGs with scripts/build-timing.sh and copy each aside (the
#   next build overwrites bin/wellface-timing.prg). Writes <out dir>/b0-1.log,
#   branch-1.log, b0-2.log and, in round 2, branch-2.log and b0-3.log, then
#   prints per kind the B0 median, the B0 band, the branch medians, the change
#   and a verdict (docs/build.md, "Timing gate"). One round of three runs
#   takes about 8 minutes on the FR265.
#   TIMING_GATE_ROUNDS=1 turns round 2 off (default 2).
#
# Exit codes: 0 every kind passes, 1 a kind fails, 2 could not run, 3 no kind
# fails but one is still near after the last round.
source "$(dirname "$0")/common.sh"

[[ $# -eq 3 || $# -eq 4 ]] || die "usage: scripts/timing-gate.sh <base.prg> <branch.prg> <out dir> [loads]"
BASE="$1"
BRANCH="$2"
OUT="$3"
LOADS="${4:-5}"
ROUNDS="${TIMING_GATE_ROUNDS:-2}"
[[ "$ROUNDS" == 1 || "$ROUNDS" == 2 ]] || die "TIMING_GATE_ROUNDS must be 1 or 2"
[[ -f "$BASE" ]] || die "$BASE not found"
[[ -f "$BRANCH" ]] || die "$BRANCH not found"
mkdir -p "$OUT"

# The same device for every run, whatever the default is.
export CIQ_DEVICE="$DEVICE"

run() {   # run <name> <prg>
    echo "== $1 ($DEVICE)"
    "$ROOT/scripts/timing-sim.sh" "$2" "$OUT/$1.log" "$LOADS"
}

# gate <B0 logs> -- <branch logs>: the verdict over those logs, as gate.py's
# exit status.
gate() {
    local b0=() branch=() into=b0 name
    for name in "$@"; do
        if [[ "$name" == -- ]]; then into=branch; continue; fi
        if [[ "$into" == b0 ]]; then b0+=("$OUT/$name.log"); else branch+=("$OUT/$name.log"); fi
    done
    local status=0
    python3 -I "$ROOT/tools/timing/gate.py" --b0 "${b0[@]}" --branch "${branch[@]}" || status=$?
    return "$status"
}

echo "== round 1"
run b0-1 "$BASE"
run branch-1 "$BRANCH"
run b0-2 "$BASE"

echo "== gate, round 1 ($DEVICE)"
status=0
gate b0-1 b0-2 -- branch-1 || status=$?
if [[ "$status" -eq 0 || "$status" -eq 2 ]]; then
    exit "$status"
fi

if [[ "$ROUNDS" -lt 2 ]]; then
    echo "round 2 is off (TIMING_GATE_ROUNDS=$ROUNDS)"
    exit "$status"
fi

echo "== round 2: a kind is near or failed, confirming with another branch run"
run branch-2 "$BRANCH"
run b0-3 "$BASE"

echo "== gate, rounds 1 and 2 ($DEVICE)"
status=0
gate b0-1 b0-2 b0-3 -- branch-1 branch-2 || status=$?
if [[ "$status" -eq 3 ]]; then
    echo "still near after round 2: no third round runs by itself. Rerun the gate for a"
    echo "fresh set, or judge by hand from the table (see docs/build.md, \"Timing gate\")."
fi
exit "$status"

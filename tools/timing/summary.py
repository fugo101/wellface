"""Summarizes the timing build's log (source/Timing.mc).

Usage: summary.py <log> [<log> ...]

A log is the timing build's System.println output: on the watch the file
GARMIN/Apps/LOGS/WELLFACE.TXT (copied back with scripts/watch-logs.sh; once
it passes about 5 kB the watch moves it to WELLFACE.BAK and starts a new
one, so join WELLFACE.BAK and WELLFACE.TXT, in that order, into one log), in
the simulator what monkeydo prints. Lines other than the timing lines are
ignored:
  timing flush <reason> <count>   a flush of <count> readings (reason:
                                  sleep, that is entering AOD; hide; stop;
                                  full)
  timing u19 f4 u23 ...           readings: a kind's code, then milliseconds
The first logs (the first wears) have one "timing <kind> <ms>"
line per reading; they are read too.

Kinds (code): update (u, a high-power update; those below are filed under
their own kinds), first (F) and firstAod (A, the first update after a face
start, in high power or AOD), asleep (i, a high-power update while the face
sleeps: the screen still lit after its per-second updates stopped), show (h, the first high-power update after the
view was hidden and shown again without a restart), wake (w, the first
high-power update after AOD), aod (a, an AOD update), frame (f,
FaceModel.update), aodFrame (d, FaceModel.updateAod), staticScreen (S) and
staticBuffer (D, the static layer paint on the screen and into the buffer),
minute (m, a rebuild of the minute layer: the static buffer
copied into it, then the parts that change at most once a minute), contours
(c) and contoursBuffer (b, the contour texture alone, drawn with lines on the
screen and into the static buffer; inside a static reading), strips (C) and
stripsBuffer (B, the same drawn as filled strips; a trial). An update's time includes the frame, static and minute readings
taken inside it. Before the show kind existed, a show was filed as first.

Prints, for each log and, with several logs, for all of them pooled: per
kind the count, median, 10th and 90th percentile, minimum, maximum and mean
in ms, the high-power updates also split by whether the frame was
recomputed in them (update+frame, update-frame) and those that rebuilt the
minute layer (update+minute), the first updates by how their contour texture
was drawn (first+lines, first+strips); the summed high-power update time of each
time awake (perWake: a wake and the updates after it, up to the sleep flush
that ends them); the flushes per reason; and a warning when readings are missing (a
flush with fewer readings than its header says, or readings before the first
header: the start of the log was moved away, see WELLFACE.BAK).
"""

from __future__ import annotations

import re
import statistics
import sys
from collections import Counter, defaultdict
from dataclasses import dataclass, field
from pathlib import Path

CODES = {"u": "update", "a": "aod", "F": "first", "A": "firstAod", "w": "wake",
         "h": "show", "f": "frame", "d": "aodFrame", "s": "static", "m": "minute", "i": "asleep",
         "S": "staticScreen", "D": "staticBuffer",
         "c": "contours", "b": "contoursBuffer", "C": "strips", "B": "stripsBuffer"}
KINDS = ["update", "wake", "show", "first", "firstAod", "aod", "asleep", "frame", "aodFrame",
         "staticScreen", "staticBuffer", "minute", "contours", "contoursBuffer",
         "strips", "stripsBuffer"]
# Every kind that times a whole update; the other kinds are timed inside
# one and logged before it.
UPDATES = {"update", "wake", "show", "first", "firstAod", "aod", "asleep"}
HIGH_POWER = {"update", "wake", "show", "first"}
# The summed high-power update time of each time awake: from a wake to the
# sleep flush that ends it (a flush of reason sleep holding a wake reading).
PER_WAKE = "perWake"
# High-power updates split by whether the frame was recomputed in them (a
# frame reading comes before its update's reading). The two groups sit
# about 4 ms apart on the watch, so the plain update median jumps between
# them with the mix; compare each group's median, or the mean. Updates that
# rebuilt the minute layer (a minute reading inside them) are also listed
# on their own (update+minute); they are in one of the first two groups too.
SPLIT = ["update+frame", "update-frame", "update+minute"]
# First updates split by how the contour texture painted inside them was
# drawn: lines or (trial) filled strips.
FIRST_SPLIT = ["first+lines", "first+strips"]
READING = re.compile(r"^([A-Za-z])(\d+)$")


@dataclass
class Log:
    readings: dict[str, list[int]] = field(default_factory=lambda: defaultdict(list))
    flushes: Counter[str] = field(default_factory=Counter)
    # Readings before the first header, and readings a header announced
    # that never came.
    orphans: int = 0
    missing: int = 0

    def add(self, other: Log) -> None:
        for kind, values in other.readings.items():
            self.readings[kind].extend(values)
        self.flushes.update(other.flushes)
        self.orphans += other.orphans
        self.missing += other.missing


def read(path: Path) -> Log:
    log = Log()
    expected: int | None = None   # readings still due in the current flush

    inside: set[str] = set()   # kinds read since the last update reading
    # The current flush: its reason, whether it holds a wake, and the sum of
    # its high-power updates.
    flush_reason = ""
    flush_wake = False
    flush_awake = 0

    def end_flush() -> None:
        # A sleep flush that holds a wake covers one whole time awake.
        if flush_reason == "sleep" and flush_wake:
            log.readings[PER_WAKE].append(flush_awake)

    def reading(kind: str, ms: int) -> None:
        nonlocal expected, flush_wake, flush_awake
        if kind == "static":
            # In old V1 logs the buffer paint always drew contours, and
            # that nested reading stopped before the enclosing static one.
            kind = ("staticBuffer" if inside & {"contoursBuffer", "stripsBuffer"}
                    else "staticScreen")
            inside.difference_update({"contoursBuffer", "stripsBuffer"})
        log.readings[kind].append(ms)
        if kind in HIGH_POWER:
            flush_awake += ms
            flush_wake = flush_wake or kind == "wake"
        if kind == "update":
            log.readings[SPLIT[0] if "frame" in inside else SPLIT[1]].append(ms)
            if "minute" in inside:
                log.readings[SPLIT[2]].append(ms)
        if kind == "first":
            if "contours" in inside:
                log.readings[FIRST_SPLIT[0]].append(ms)
            elif "strips" in inside:
                log.readings[FIRST_SPLIT[1]].append(ms)
        if kind in UPDATES:
            inside.clear()
        else:
            inside.add(kind)
        if expected is None:
            log.orphans += 1
        else:
            expected -= 1

    for line in path.read_text(errors="replace").splitlines():
        parts = line.split()
        if len(parts) < 2 or parts[0] != "timing":
            continue
        if parts[1] == "flush" and len(parts) == 4:
            if expected:
                log.missing += max(0, expected)
            end_flush()
            flush_reason, flush_wake, flush_awake = parts[2], False, 0
            expected = int(parts[3])
            log.flushes[parts[2]] += 1
            inside.clear()
        elif len(parts) == 3 and (parts[1] in KINDS or parts[1] == "static") and parts[2].isdigit():
            reading(parts[1], int(parts[2]))
        else:
            for token in parts[1:]:
                match = READING.match(token)
                if match and match.group(1) in CODES:
                    reading(CODES[match.group(1)], int(match.group(2)))
    if expected:
        log.missing += max(0, expected)
    end_flush()
    return log


def percentile(values: list[int], p: float) -> float:
    """Linear interpolation between closest ranks (statistics' 'inclusive')."""
    if len(values) == 1:
        return float(values[0])
    return statistics.quantiles(values, n=100, method="inclusive")[round(p) - 1]


def report(title: str, log: Log) -> None:
    print(f"== {title}")
    print(f"{'kind':<12} {'n':>5} {'median':>7} {'p10':>6} {'p90':>6} {'min':>5} {'max':>5} {'mean':>7}")
    for kind in KINDS[:1] + SPLIT + KINDS[1:4] + FIRST_SPLIT + KINDS[4:] + [PER_WAKE]:
        values = log.readings.get(kind)
        if not values:
            continue
        print(f"{kind:<12} {len(values):>5} {statistics.median(values):>7.1f} "
              f"{percentile(values, 10):>6.1f} {percentile(values, 90):>6.1f} "
              f"{min(values):>5} {max(values):>5} {statistics.fmean(values):>7.1f}")
    print("flushes: " + (", ".join(f"{r} {n}" for r, n in sorted(log.flushes.items())) or "none"))
    if log.orphans or log.missing:
        print(f"warning: {log.orphans} readings before the first flush header, "
              f"{log.missing} announced readings missing; part of the log was lost "
              "(join WELLFACE.BAK before WELLFACE.TXT)")


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: summary.py <log> [<log> ...]", file=sys.stderr)
        return 2
    pooled = Log()
    for name in sys.argv[1:]:
        log = read(Path(name))
        report(name, log)
        pooled.add(log)
    if len(sys.argv) > 2:
        report("pooled", pooled)
    return 0


if __name__ == "__main__":
    sys.exit(main())

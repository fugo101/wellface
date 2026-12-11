import Toybox.Lang;

// The refresh plan's vocabulary: what changed since a frame was computed and
// which parts of the frames a change can make stale. Which change kind
// invalidates which part, what is read and how often, and the per-second and
// per-minute tiers come with the rest of the model.

// What changed since a frame was computed, as bits: a set of change kinds is
// their bitwise or (a Number). A face config change counts as all of them.
enum ChangeKind {
    // The clock: hour, minute, date or weekday name.
    CHANGE_CLOCK = 1,
    // The minute data: everything read on a minute change or a wake.
    CHANGE_MINUTE_DATA = 2,
    // A metric read every second.
    CHANGE_PER_SECOND = 4,
    // The clock's second, in high power only, including its going away when
    // the face falls asleep: never the hour or minute, which are
    // CHANGE_CLOCK.
    CHANGE_SECOND = 8,
    CHANGE_ALL = 15
}

// The parts of the frames, as bits; a set of parts is their bitwise or (a
// Number). Named after the golden description grammar's parts
// (tools/goldengen/README.md).
enum FramePart {
    // The time.
    PART_TIME = 1,
    // The seconds.
    PART_SECONDS = 2,
    // The date: the weekday and the dd/mm, placed as one group.
    PART_DATE = 4,
    // The whole Always On frame: its time, date and burn-in shift.
    PART_AOD = 8,
    // The lit-tick counts for both goal arcs in the static buffer.
    PART_LIT_TICKS = 16
}

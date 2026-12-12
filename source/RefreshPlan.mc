import Toybox.Lang;

// Sensor reads for a resolved config and power mode. The clock is read
// separately.
(:wellface2)
class ReadPlan {
    // The mapped metrics, each once, in field order.
    public var everySecond as Array<Metric> = [] as Array<Metric>;
    // Read on a new minute and on wake, with the goals for goal metrics.
    public var everyMinute as Array<Metric> = [] as Array<Metric>;
    // The watch battery has its own reader and follows the minute cadence.
    public var readBattery as Boolean = false;
    public var readZonesOnWake as Boolean;

    function initialize(inAod as Boolean) {
        readZonesOnWake = !inAod;
    }
}

// The refresh plan's vocabulary: what changed since a frame was computed and
// which parts of the frames a change can make stale.

// What changed since a frame was computed, as bits: a set of change kinds is
// their bitwise or (a Number). A face config change counts as all of them.
(:wellface2)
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
(:wellface2)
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
    PART_LIT_TICKS = 16,
    // Each goal number and its icon.
    PART_LEFT_ARC = 32,
    PART_RIGHT_ARC = 64,
    PART_POOL = 128,
    PART_WATERLINE = 256,
    PART_BB_READOUT = 512,
    PART_BATTERY = 1024,
    // The right and left bubble positions, named for their default content.
    PART_STRESS = 2048,
    PART_HR = 4096
}

// The renderer and FaceModel use the same parts and tiers (Q74).
(:wellface2)
module RefreshPlan {
    (:wellface2)
    const BUBBLE_PARTS = PART_HR | PART_STRESS;
    const MINUTE_DATA_PARTS = PART_LEFT_ARC | PART_RIGHT_ARC | PART_POOL
        | PART_WATERLINE | PART_BB_READOUT | PART_BATTERY;

    (:wellface2)
    function invalidated(changes as Number, config as ResolvedFaceConfig) as Number {
        return invalidatedForBubbles(changes, secondBubbleParts(config));
    }

    (:wellface2)
    function secondBubbleParts(config as ResolvedFaceConfig) as Number {
        var left = Metrics.readsEverySecond(config.metricOf(FIELD_LEFT_BUBBLE)) ? PART_HR : 0;
        var right = Metrics.readsEverySecond(config.metricOf(FIELD_RIGHT_BUBBLE)) ? PART_STRESS : 0;
        return left | right;
    }

    (:wellface2)
    function invalidatedForBubbles(changes as Number, secondBubbles as Number) as Number {
        var parts = 0;
        if ((changes & CHANGE_CLOCK) != 0) {
            parts |= PART_TIME | PART_DATE | PART_AOD;
        }
        if ((changes & CHANGE_SECOND) != 0) {
            parts |= PART_SECONDS;
        }
        if ((changes & CHANGE_PER_SECOND) != 0) {
            parts |= secondBubbles;
        }
        if ((changes & CHANGE_MINUTE_DATA) != 0) {
            parts |= MINUTE_DATA_PARTS | PART_LIT_TICKS | (BUBBLE_PARTS & ~secondBubbles);
        }
        return parts;
    }

    (:wellface2)
    function everySecondParts(config as ResolvedFaceConfig) as Number {
        return PART_SECONDS | secondBubbleParts(config);
    }

    // The parts painted over the static buffer when building the minute layer.
    (:wellface2)
    function everyMinuteParts(config as ResolvedFaceConfig) as Number {
        return PART_TIME | PART_DATE | MINUTE_DATA_PARTS | (BUBBLE_PARTS & ~secondBubbleParts(config));
    }

    (:wellface2)
    function minuteLayerChanged(changes as Number, config as ResolvedFaceConfig) as Boolean {
        return (invalidated(changes, config) & everyMinuteParts(config)) != 0;
    }

    // A separate previous frame, or a copy of its counts made before
    // FaceModel.update mutates it. Pass null when applying a new config.
    function staticLayerChanged(previous as Frame or LitTicksPart or Null, next as Frame)
            as Boolean {
        var ticks = previous instanceof Frame ? previous.litTicks : previous;
        return ticks == null || ticks.left != next.litTicks.left
            || ticks.right != next.litTicks.right;
    }
}

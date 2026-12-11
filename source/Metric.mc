import Toybox.Complications;
import Toybox.Lang;

// The metrics the Wellface 2 face can show (Q56, Q61, Q62): steps and weekly
// intensity minutes on the goal arcs, heart rate and stress in the bubbles,
// Body Battery in the pool. Which field shows which is the face config's
// choice (FaceConfig).
(:wellface2)
enum Metric {
    METRIC_STEPS,
    METRIC_INTENSITY_MINUTES,
    METRIC_HEART_RATE,
    METRIC_STRESS,
    METRIC_BODY_BATTERY,
    METRIC_WATCH_BATTERY
}

// Glyphs shown beside metric numbers (Q64, Q74).
(:wellface2)
enum IconKind {
    ICON_FOOTPRINT,
    ICON_CHEVRON,
    ICON_BOLT,
    ICON_HEART,
    ICON_STRESS,
    ICON_STRESS_FLAT,
    ICON_BATTERY
}

(:wellface2)
module Metrics {
    function readsEverySecond(metric as Metric) as Boolean {
        return metric == METRIC_HEART_RATE;
    }

    function complication(metric as Metric) as Complications.Type {
        switch (metric) {
            case METRIC_STEPS: return Complications.COMPLICATION_TYPE_STEPS;
            case METRIC_INTENSITY_MINUTES: return Complications.COMPLICATION_TYPE_INTENSITY_MINUTES;
            case METRIC_HEART_RATE: return Complications.COMPLICATION_TYPE_HEART_RATE;
            case METRIC_STRESS: return Complications.COMPLICATION_TYPE_STRESS;
            case METRIC_BODY_BATTERY: return Complications.COMPLICATION_TYPE_BODY_BATTERY;
        }
        return Complications.COMPLICATION_TYPE_INVALID;
    }

    function goalValue(metric as Metric, snapshot as Snapshot) as Number? {
        switch (metric) {
            case METRIC_STEPS: return snapshot.steps;
            case METRIC_INTENSITY_MINUTES: return snapshot.im;
        }
        return null;
    }

    function goal(metric as Metric, snapshot as Snapshot) as Number? {
        switch (metric) {
            case METRIC_STEPS: return snapshot.stepsGoal;
            case METRIC_INTENSITY_MINUTES: return snapshot.imGoal;
        }
        return null;
    }

    // Body Battery is the only metric with a pool treatment in the design.
    function poolValue(metric as Metric, snapshot as Snapshot) as Number? {
        return metric == METRIC_BODY_BATTERY ? snapshot.bb : null;
    }

    (:wellface2)
    function isWatchBattery(metric as Metric) as Boolean {
        return metric == METRIC_WATCH_BATTERY;
    }

    (:wellface2)
    function batteryValue(metric as Metric, snapshot as Snapshot) as Number? {
        return isWatchBattery(metric) ? snapshot.battery : null;
    }

    (:wellface2)
    function bubbleIcon(metric as Metric) as IconKind? {
        switch (metric) {
            case METRIC_HEART_RATE: return ICON_HEART;
            case METRIC_STRESS: return ICON_STRESS;
        }
        return null;
    }

    (:wellface2)
    function bubbleValue(metric as Metric, snapshot as Snapshot) as Number? {
        switch (metric) {
            case METRIC_HEART_RATE: return snapshot.hr;
            case METRIC_STRESS: return snapshot.stress;
        }
        return null;
    }

    function goalIcon(metric as Metric) as IconKind? {
        switch (metric) {
            case METRIC_STEPS: return ICON_FOOTPRINT;
            case METRIC_INTENSITY_MINUTES: return ICON_CHEVRON;
        }
        return null;
    }
}

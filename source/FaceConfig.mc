import Toybox.Lang;

// The Wellface 2 fields, named by position, never by the metric they show
// (glossary: Field). Each shows one metric, chosen by the face config.
(:wellface2)
enum Field {
    // The goal arc on the left of the upper half.
    FIELD_LEFT_ARC,
    // The goal arc on the right of the upper half.
    FIELD_RIGHT_ARC,
    // The bubble on the left of the lower half.
    FIELD_LEFT_BUBBLE,
    // The bubble on the right of the lower half.
    FIELD_RIGHT_BUBBLE,
    // The pool, with its readout beneath the bubbles.
    FIELD_POOL,
    // The readout at the top of the well.
    FIELD_TOP_READOUT
}

// The face config (glossary): the name of a theme and the metric shown in
// each field. A plain value, so an on-watch menu only needs to build one;
// FaceModel resolves it before anything uses it. It starts with the
// design's metric in every field (FaceConfigs.DEFAULT_METRICS).
(:wellface2)
class FaceConfig {
    public var themeName as String;
    // Indexed by field.
    private var _metrics as Array<Metric>;

    function initialize(themeName as String) {
        self.themeName = themeName;
        _metrics = FaceConfigs.DEFAULT_METRICS.slice(null, null);
    }

    function metricOf(field as Field) as Metric {
        return _metrics[field];
    }

    function setMetric(field as Field, metric as Metric) as Void {
        _metrics[field] = metric;
    }
}

// A face config after FaceModel.resolve: a known theme and the metric of
// every field. Every FaceModel entry point takes one.
(:wellface2)
class ResolvedFaceConfig {
    public var theme as Theme;
    // Indexed by field.
    private var _metrics as Array<Metric>;

    function initialize(theme as Theme, metrics as Array<Metric>) {
        self.theme = theme;
        _metrics = metrics;
    }

    function metricOf(field as Field) as Metric {
        return _metrics[field];
    }
}

(:wellface2)
module FaceConfigs {
    // The design's metric in each field, indexed by field (one entry per
    // field): steps and weekly intensity minutes on the left and right goal
    // arcs (Q61), heart rate and stress in the left and right bubbles (Q62),
    // Body Battery in the pool (Q63), and the watch battery above the date (Q62).
    const DEFAULT_METRICS = [METRIC_STEPS, METRIC_INTENSITY_MINUTES, METRIC_HEART_RATE,
        METRIC_STRESS, METRIC_BODY_BATTERY, METRIC_WATCH_BATTERY] as Array<Metric>;
    // The default theme (Q69); an unknown name falls back to it too.
    const DEFAULT_THEME = "mint";

    // The built-in face config: the default theme and the design's metrics.
    function defaultConfig() as FaceConfig {
        return new FaceConfig(DEFAULT_THEME);
    }
}

import Toybox.Lang;

// The metrics the Wellface 2 face can show (Q56, Q61, Q62): steps and weekly
// intensity minutes on the goal arcs, heart rate and stress in the bubbles,
// Body Battery in the pool. Which field shows which is the face config's
// choice (FaceConfig); how each is read and drawn arrives with the rest of
// the model.
enum Metric {
    METRIC_STEPS,
    METRIC_INTENSITY_MINUTES,
    METRIC_HEART_RATE,
    METRIC_STRESS,
    METRIC_BODY_BATTERY
}

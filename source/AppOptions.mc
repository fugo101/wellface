import Toybox.Lang;

// A separate jungle can replace these options for simulator verification.
(:wellface2, :appview, :defaultappoptions)
module AppOptions {
    const FULL_REPAINT = false;

    function faceConfig() as FaceConfig {
        return FaceConfigs.defaultConfig();
    }

    function reader(config as ResolvedFaceConfig) as DataReader {
        return new DataReader(config);
    }

    function afterPaint(highPower as Boolean, renderer as Renderer) as Void {
    }
}

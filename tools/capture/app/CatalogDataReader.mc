import Toybox.Lang;

// Simulator fixture for the actual app. Keep clock and metrics fixed, with
// seconds following the same awake/asleep lifecycle as the live reader.
class CatalogDataReader extends DataReader {
    private var _fixed as Snapshot;
    private var _second as Number?;
    private var _first as Boolean = true;

    function initialize(config as ResolvedFaceConfig, snapshot as Snapshot) {
        DataReader.initialize(config);
        _fixed = snapshot;
        _second = snapshot.second;
    }

    function snapshot() as Snapshot {
        return _fixed;
    }

    function update(highPower as Boolean, ticking as Boolean) as Number {
        var changes = _first ? CHANGE_ALL : 0;
        _first = false;
        if (highPower) {
            var second = ticking ? _second : null;
            if (second != _fixed.second) {
                _fixed.second = second;
                changes |= CHANGE_SECOND;
            }
        }
        return changes;
    }
}

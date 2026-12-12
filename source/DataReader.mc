import Toybox.ActivityMonitor;
import Toybox.Complications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;

// Keeps the last readings and reports the changes that the model consumes.
(:wellface2, :appview)
class DataReader {
    private var _snapshot as Snapshot = new Snapshot(0, 0);
    private var _awakePlan as ReadPlan;
    private var _aodPlan as ReadPlan;
    private var _clockRead as Boolean = false;
    private var _sensorMinute as Number = -1;
    private var _waking as Boolean = true;

    // Reuse the complication IDs on their respective read cadences.
    private var _heartRate as Complications.Id = new Complications.Id(Metrics.complication(METRIC_HEART_RATE));
    private var _stress as Complications.Id = new Complications.Id(Metrics.complication(METRIC_STRESS));
    private var _bodyBattery as Complications.Id = new Complications.Id(Metrics.complication(METRIC_BODY_BATTERY));

    function initialize(config as ResolvedFaceConfig) {
        _awakePlan = FaceModel.readPlan(config, false);
        _aodPlan = FaceModel.readPlan(config, true);
    }

    function snapshot() as Snapshot {
        return _snapshot;
    }

    function countNextUpdateAsWake() as Void {
        _waking = true;
    }

    function update(highPower as Boolean, ticking as Boolean) as Number {
        var plan = highPower ? _awakePlan : _aodPlan;
        Diagnostics.clockRead(highPower);
        var clock = System.getClockTime();
        var changes = 0;
        if (!_clockRead || clock.hour != _snapshot.hour || clock.min != _snapshot.minute) {
            readCalendar(highPower);
            changes |= CHANGE_CLOCK;
        }

        if (highPower) {
            var second = ticking ? clock.sec : null;
            if (second != _snapshot.second) {
                _snapshot.second = second;
                changes |= CHANGE_SECOND;
            }
        }

        var minute = _snapshot.hour * 60 + _snapshot.minute;
        if (_waking && plan.readZonesOnWake && readZones(highPower)) {
            changes |= CHANGE_MINUTE_DATA;
        }
        if (_waking || minute != _sensorMinute) {
            if (readMinuteData(plan, highPower)) {
                changes |= CHANGE_MINUTE_DATA;
            }
        }
        if (highPower) {
            _sensorMinute = minute;
        }
        for (var i = 0; i < plan.everySecond.size(); i++) {
            if (readMetric(plan.everySecond[i], null, highPower)) {
                changes |= CHANGE_PER_SECOND;
            }
        }
        _waking = !highPower;
        return changes;
    }

    private function readCalendar(highPower as Boolean) as Void {
        // Take the hour, minute, date and weekday from the same moment.
        Diagnostics.calendarRead(highPower);
        var now = Time.now();
        var info = Gregorian.info(now, Time.FORMAT_SHORT);
        var dayChanged = !_clockRead || info.day != _snapshot.day || info.month != _snapshot.month;
        _snapshot.hour = info.hour;
        _snapshot.minute = info.min;
        _snapshot.day = info.day;
        _snapshot.month = info.month as Number;
        _snapshot.weekday = info.day_of_week as Number;
        // The weekday name changes only with the date; reading it costs about
        // 2 ms of the Always On update (W2-14 timing), so read it once a day.
        if (dayChanged || _snapshot.weekdayName == null) {
            var weekday = Gregorian.info(now, Time.FORMAT_MEDIUM).day_of_week;
            _snapshot.weekdayName = weekday instanceof String ? weekday : null;
        }
        _clockRead = true;
    }

    private function readMinuteData(plan as ReadPlan, highPower as Boolean) as Boolean {
        var changed = false;
        if (plan.readBattery) {
            Diagnostics.read(highPower, "System.getSystemStats battery");
            var battery = (System.getSystemStats().battery + 0.5).toNumber();
            battery = FaceModel.clamp(battery, 0, 100);
            changed = battery != _snapshot.battery;
            _snapshot.battery = battery;
        }

        var activity = null as ActivityMonitor.Info?;
        for (var i = 0; i < plan.everyMinute.size(); i++) {
            var metric = plan.everyMinute[i];
            if (activity == null && (metric == METRIC_STEPS || metric == METRIC_INTENSITY_MINUTES)) {
                Diagnostics.read(highPower,
                    "ActivityMonitor.getInfo steps, stepGoal, activeMinutesWeek, activeMinutesWeekGoal");
                activity = ActivityMonitor.getInfo();
            }
            changed = readMetric(metric, activity, highPower) || changed;
        }
        return changed;
    }

    private function readMetric(metric as Metric, activity as ActivityMonitor.Info?, highPower as Boolean)
            as Boolean {
        switch (metric) {
            case METRIC_STEPS:
                if (activity != null) {
                    var stepsChanged = activity.steps != _snapshot.steps || activity.stepGoal != _snapshot.stepsGoal;
                    _snapshot.steps = activity.steps;
                    _snapshot.stepsGoal = activity.stepGoal;
                    return stepsChanged;
                }
                break;
            case METRIC_INTENSITY_MINUTES:
                if (activity != null) {
                    var weekly = activity.activeMinutesWeek;
                    var weeklyTotal = weekly == null ? null : weekly.total;
                    var weeklyChanged = weeklyTotal != _snapshot.im || activity.activeMinutesWeekGoal != _snapshot.imGoal;
                    _snapshot.im = weeklyTotal;
                    _snapshot.imGoal = activity.activeMinutesWeekGoal;
                    return weeklyChanged;
                }
                break;
            case METRIC_HEART_RATE:
                var hr = readComplication(_heartRate, highPower);
                var hrChanged = hr != _snapshot.hr;
                _snapshot.hr = hr;
                return hrChanged;
            case METRIC_STRESS:
                var stress = readComplication(_stress, highPower);
                var stressChanged = stress != _snapshot.stress;
                _snapshot.stress = stress;
                return stressChanged;
            case METRIC_BODY_BATTERY:
                var bb = readComplication(_bodyBattery, highPower);
                var bbChanged = bb != _snapshot.bb;
                _snapshot.bb = bb;
                return bbChanged;
        }
        return false;
    }

    private function readComplication(id as Complications.Id, highPower as Boolean) as Number? {
        Diagnostics.complicationRead(highPower, id);
        try {
            var value = Complications.getComplication(id).value;
            return value instanceof Number ? value : null;
        } catch (error instanceof Lang.Exception) {
            return null;
        }
    }

    private function readZones(highPower as Boolean) as Boolean {
        Diagnostics.read(highPower, "UserProfile.getHeartRateZones");
        var zones = null as Array<Number>?;
        try {
            var all = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_GENERIC);
            if (all != null && all.size() >= Layout.ZONE_SEGMENTS) {
                zones = all.slice(0, Layout.ZONE_SEGMENTS);
            }
        } catch (error instanceof Lang.Exception) {
            // Treat an unavailable profile as missing.
        }
        var previous = _snapshot.hrZones;
        if (zones != null && previous != null) {
            for (var i = 0; i < zones.size(); i++) {
                if (zones[i] != previous[i]) {
                    _snapshot.hrZones = zones;
                    return true;
                }
            }
            return false;
        }
        _snapshot.hrZones = zones;
        return zones != previous;
    }
}

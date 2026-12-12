import Toybox.Complications;
import Toybox.Lang;
import Toybox.System;

(:wellface2, :appview, :diagnostics)
module Diagnostics {
    function clockRead(highPower as Boolean) as Void {
        read(highPower, "System.getClockTime");
    }

    function calendarRead(highPower as Boolean) as Void {
        read(highPower, "Time.now and Gregorian.info (date and weekday)");
    }

    function read(highPower as Boolean, api as String) as Void {
        var mode = highPower ? "high power" : "aod";
        System.println("wellface: read " + mode + " " + api);
    }

    function complicationRead(highPower as Boolean, id as Complications.Id) as Void {
        var mode = highPower ? "high power" : "aod";
        complication("read " + mode, id.getType());
    }

    function complication(action as String, type as Complications.Type) as Void {
        var name = "";
        switch (type) {
            case Complications.COMPLICATION_TYPE_STEPS: name = "steps"; break;
            case Complications.COMPLICATION_TYPE_INTENSITY_MINUTES: name = "intensity minutes"; break;
            case Complications.COMPLICATION_TYPE_HEART_RATE: name = "heart rate"; break;
            case Complications.COMPLICATION_TYPE_STRESS: name = "stress"; break;
            case Complications.COMPLICATION_TYPE_BODY_BATTERY: name = "Body Battery"; break;
        }
        System.println("wellface: " + action + " Complications " + name);
    }
}

(:wellface2, :appview, :nodiagnostics)
module Diagnostics {
    function clockRead(highPower as Boolean) as Void {
    }

    function calendarRead(highPower as Boolean) as Void {
    }

    function read(highPower as Boolean, api as String) as Void {
    }

    function complicationRead(highPower as Boolean, id as Complications.Id) as Void {
    }

    function complication(action as String, type as Complications.Type) as Void {
    }
}

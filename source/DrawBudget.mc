import Toybox.Lang;

// Calls for one paint of each tier. Buffer copies are accounted for separately (Q74).
(:wellface2)
class DrawBudget {
    public var staticCalls as Number;
    public var minuteCalls as Number;
    public var secondCalls as Number;

    function initialize(staticCalls as Number, minuteCalls as Number, secondCalls as Number) {
        self.staticCalls = staticCalls;
        self.minuteCalls = minuteCalls;
        self.secondCalls = secondCalls;
    }
}

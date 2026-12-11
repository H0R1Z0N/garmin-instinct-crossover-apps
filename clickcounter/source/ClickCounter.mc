using Toybox.Application;
using Toybox.Application.Storage;
using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;

// Persisted count key
const KEY_COUNT = "count";

class CounterView extends WatchUi.View {
    function initialize() { View.initialize(); }

    function onLayout(dc) {}

    function onUpdate(dc) {
        var count = Storage.getValue(KEY_COUNT);
        if (count == null) { count = 0; }

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;

        // big count in the centre
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy, Graphics.FONT_NUMBER_THAI_HOT, count.toString(),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // hints
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, dc.getHeight() - 26, Graphics.FONT_XTINY,
            "START +1   DOWN -1",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(cx, 18, Graphics.FONT_XTINY, "UP = reset",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class CounterDelegate extends WatchUi.BehaviorDelegate {
    function initialize() { BehaviorDelegate.initialize(); }

    function bump(delta) {
        var count = Storage.getValue(KEY_COUNT);
        if (count == null) { count = 0; }
        count += delta;
        if (count < 0) { count = 0; }
        Storage.setValue(KEY_COUNT, count);
        WatchUi.requestUpdate();
    }

    // Catch physical buttons directly so it works on the Instinct 5-button layout
    function onKey(evt) {
        var k = evt.getKey();
        if (k == WatchUi.KEY_ENTER || k == WatchUi.KEY_START) {
            bump(1); return true;
        } else if (k == WatchUi.KEY_DOWN) {
            bump(-1); return true;
        } else if (k == WatchUi.KEY_UP) {
            Storage.setValue(KEY_COUNT, 0);
            WatchUi.requestUpdate();
            return true;
        }
        return false; // ESC/BACK falls through -> exits the app
    }

    // Also handle the generic "select" behavior as +1
    function onSelect() { bump(1); return true; }
}

class ClickCounterApp extends Application.AppBase {
    function initialize() { AppBase.initialize(); }
    function getInitialView() {
        return [ new CounterView(), new CounterDelegate() ];
    }
}

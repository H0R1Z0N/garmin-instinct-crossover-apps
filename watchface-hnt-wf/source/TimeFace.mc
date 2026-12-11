using Toybox.Application;
using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.Weather;
using Toybox.Lang;

class TimeFaceView extends WatchUi.WatchFace {
    var timeY;
    var timeFont;

    function initialize() { WatchFace.initialize(); }

    function onLayout(dc) {
        timeFont = Graphics.FONT_SMALL;
        timeY = (dc.getHeight() * 15) / 100;
    }

    // hands always track real time -- no parking. Un-park whenever the
    // face is shown or the watch wakes, in case they were parked before.
    function unparkHands() {
        setClockHandPosition({
            :clockState => WatchUi.ANALOG_CLOCK_STATE_SYSTEM_TIME,
            :hour => null, :minute => null
        });
    }
    function onShow() { unparkHands(); }
    function onExitSleep() { unparkHands(); }

    function timeString() {
        var c = System.getClockTime();
        var h = c.hour;
        var ampm = (h < 12) ? "AM" : "PM";
        var h12 = h % 12;
        if (h12 == 0) { h12 = 12; }
        return Lang.format("$1$:$2$:$3$ $4$", [
            h12.format("%d"), c.min.format("%02d"), c.sec.format("%02d"), ampm
        ]);
    }

    function dateString() {
        var now = Time.now();
        var med = Gregorian.info(now, Time.FORMAT_MEDIUM);
        var num = Gregorian.info(now, Time.FORMAT_SHORT);
        return Lang.format("$1$ $2$/$3$", [
            med.day_of_week, num.month.format("%d"), num.day.format("%d")
        ]);
    }

    function condAbbr(c) {
        if (c == Weather.CONDITION_CLEAR || c == Weather.CONDITION_MOSTLY_CLEAR) { return "CLR"; }
        if (c == Weather.CONDITION_PARTLY_CLOUDY || c == Weather.CONDITION_THIN_CLOUDS) { return "PCL"; }
        if (c == Weather.CONDITION_MOSTLY_CLOUDY || c == Weather.CONDITION_CLOUDY) { return "CLD"; }
        if (c == Weather.CONDITION_RAIN || c == Weather.CONDITION_LIGHT_RAIN
            || c == Weather.CONDITION_HEAVY_RAIN || c == Weather.CONDITION_SCATTERED_SHOWERS
            || c == Weather.CONDITION_SHOWERS || c == Weather.CONDITION_DRIZZLE) { return "RN"; }
        if (c == Weather.CONDITION_SNOW || c == Weather.CONDITION_LIGHT_SNOW
            || c == Weather.CONDITION_HEAVY_SNOW || c == Weather.CONDITION_FLURRIES) { return "SN"; }
        if (c == Weather.CONDITION_THUNDERSTORMS || c == Weather.CONDITION_SCATTERED_THUNDERSTORMS) { return "TS"; }
        if (c == Weather.CONDITION_FOG || c == Weather.CONDITION_HAZY || c == Weather.CONDITION_MIST) { return "FOG"; }
        if (c == Weather.CONDITION_WINDY) { return "WND"; }
        return "";
    }

    // 0 sun,1 cloud,2 rain,3 snow,4 thunder,5 fog,6 wind,-1 none
    function iconKind(c) {
        if (c == Weather.CONDITION_CLEAR || c == Weather.CONDITION_MOSTLY_CLEAR) { return 0; }
        if (c == Weather.CONDITION_PARTLY_CLOUDY || c == Weather.CONDITION_THIN_CLOUDS
            || c == Weather.CONDITION_MOSTLY_CLOUDY || c == Weather.CONDITION_CLOUDY) { return 1; }
        if (c == Weather.CONDITION_RAIN || c == Weather.CONDITION_LIGHT_RAIN
            || c == Weather.CONDITION_HEAVY_RAIN || c == Weather.CONDITION_SCATTERED_SHOWERS
            || c == Weather.CONDITION_SHOWERS || c == Weather.CONDITION_DRIZZLE) { return 2; }
        if (c == Weather.CONDITION_SNOW || c == Weather.CONDITION_LIGHT_SNOW
            || c == Weather.CONDITION_HEAVY_SNOW || c == Weather.CONDITION_FLURRIES) { return 3; }
        if (c == Weather.CONDITION_THUNDERSTORMS || c == Weather.CONDITION_SCATTERED_THUNDERSTORMS) { return 4; }
        if (c == Weather.CONDITION_FOG || c == Weather.CONDITION_HAZY || c == Weather.CONDITION_MIST) { return 5; }
        if (c == Weather.CONDITION_WINDY) { return 6; }
        return -1;
    }

    function drawCloud(dc, x, y) {
        dc.fillCircle(x - 6, y + 2, 5);
        dc.fillCircle(x + 6, y + 2, 5);
        dc.fillCircle(x, y - 3, 7);
        dc.fillRectangle(x - 10, y + 2, 20, 5);
    }

    function drawIcon(dc, x, y, kind) {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (kind == 0) {                       // sun
            dc.fillCircle(x, y, 6);
            dc.setPenWidth(2);
            dc.drawLine(x, y - 11, x, y - 8);
            dc.drawLine(x, y + 8, x, y + 11);
            dc.drawLine(x - 11, y, x - 8, y);
            dc.drawLine(x + 8, y, x + 11, y);
            dc.drawLine(x - 8, y - 8, x - 6, y - 6);
            dc.drawLine(x + 6, y + 6, x + 8, y + 8);
            dc.drawLine(x + 8, y - 8, x + 6, y - 6);
            dc.drawLine(x - 8, y + 8, x - 6, y + 6);
        } else if (kind == 1) {                // cloud
            drawCloud(dc, x, y);
        } else if (kind == 2) {                // rain
            drawCloud(dc, x, y - 3);
            dc.setPenWidth(2);
            dc.drawLine(x - 6, y + 7, x - 7, y + 12);
            dc.drawLine(x, y + 7, x - 1, y + 12);
            dc.drawLine(x + 6, y + 7, x + 5, y + 12);
        } else if (kind == 3) {                // snow (flake)
            dc.setPenWidth(2);
            dc.drawLine(x, y - 9, x, y + 9);
            dc.drawLine(x - 8, y - 5, x + 8, y + 5);
            dc.drawLine(x - 8, y + 5, x + 8, y - 5);
        } else if (kind == 4) {                // thunder
            drawCloud(dc, x, y - 3);
            dc.fillPolygon([[x, y + 4], [x + 6, y + 4], [x - 1, y + 14],
                            [x + 2, y + 7], [x - 3, y + 7]]);
        } else if (kind == 5) {                // fog
            dc.setPenWidth(2);
            dc.drawLine(x - 9, y - 4, x + 9, y - 4);
            dc.drawLine(x - 9, y, x + 9, y);
            dc.drawLine(x - 9, y + 4, x + 9, y + 4);
        } else if (kind == 6) {                // wind
            dc.setPenWidth(2);
            dc.drawLine(x - 9, y - 3, x + 6, y - 3);
            dc.drawLine(x - 9, y + 2, x + 8, y + 2);
            dc.drawArc(x + 6, y - 5, 4, Graphics.ARC_CLOCKWISE, 90, 270);
        }
        dc.setPenWidth(1);
    }

    // yellow (white on this mono screen) warning triangle with a !
    function drawWarn(dc, x, y) {
        var s = 11;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x, y - s], [x - s, y + s], [x + s, y + s]]);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x - 1, y - 4, 3, 7);
        dc.fillRectangle(x - 1, y + 5, 3, 3);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
    }

    function isSevere(c) {
        return (c == Weather.CONDITION_THUNDERSTORMS
            || c == Weather.CONDITION_SCATTERED_THUNDERSTORMS
            || c == Weather.CONDITION_TORNADO
            || c == Weather.CONDITION_HURRICANE
            || c == Weather.CONDITION_TROPICAL_STORM
            || c == Weather.CONDITION_HAIL
            || c == Weather.CONDITION_HEAVY_RAIN
            || c == Weather.CONDITION_HEAVY_SNOW);
    }

    function onUpdate(dc) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var midY = h / 2;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        // time (top)
        dc.drawText(cx, timeY, timeFont, timeString(),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // date (bottom)
        dc.drawText(cx, (h * 85) / 100, Graphics.FONT_TINY, dateString(),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // battery text (right of centre): "Batt. NN%" + days remaining
        var stats = System.getSystemStats();
        var bat = stats.battery;
        var rx = (w * 73) / 100;
        dc.drawText(rx, midY - 10, Graphics.FONT_XTINY,
            "Batt. " + bat.format("%d") + "%",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var days = null;
        if (stats has :batteryInDays) { days = stats.batteryInDays; }
        var life = (days != null) ? ("~" + days.format("%d") + "d left") : "-- left";
        dc.drawText(rx, midY + 8, Graphics.FONT_XTINY, life,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // weather (left of centre)
        var lx = (w * 26) / 100;
        var cur = null;
        if (Toybox has :Weather) { cur = Weather.getCurrentConditions(); }
        if (cur != null && cur.temperature != null) {
            var t = cur.temperature; // Celsius
            var ds = System.getDeviceSettings();
            if (ds.temperatureUnits == System.UNIT_STATUTE) {
                t = (t * 9 / 5) + 32;
            }
            // icon
            var kind = iconKind(cur.condition);
            if (kind >= 0) { drawIcon(dc, lx, midY - 28, kind); }
            // temperature
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(lx, midY - 4, Graphics.FONT_TINY, t.format("%d") + "°",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            // condition text + precipitation chance (API has no amount/cm, only %)
            var ab = condAbbr(cur.condition);
            var pc = cur.precipitationChance;
            if (pc != null && pc > 0) {
                ab = (ab.equals("") ? "" : ab + " ") + pc.format("%d") + "%";
            }
            if (!ab.equals("")) {
                dc.drawText(lx, midY + 15, Graphics.FONT_XTINY, ab,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
            // severe warning triangle
            if (isSevere(cur.condition)) {
                drawWarn(dc, lx, midY + 36);
            }
        } else {
            dc.drawText(lx, midY, Graphics.FONT_XTINY, "--°",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    function onPartialUpdate(dc) {
        var w = dc.getWidth();
        var fh = dc.getFontHeight(timeFont);
        var top = timeY - (fh / 2) - 1;
        dc.setClip(0, top, w, fh + 2);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, timeY, timeFont, timeString(),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.clearClip();
    }
}

class TimeFaceApp extends Application.AppBase {
    function initialize() { AppBase.initialize(); }
    function getInitialView() { return [ new TimeFaceView() ]; }
}

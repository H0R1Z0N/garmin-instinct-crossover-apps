import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;
import Toybox.Timer;

using Toybox.Application.Storage;

// Baked items come from ListData.mc (pushed from the PC); the watch can't read
// loose flash files at runtime, so the text lives in the .prg. On-watch state
// -- checked flags, items you add, and edits to baked items -- lives in Storage,
// keyed by the baked list's content signature (re-pushing a changed list resets
// it). Long items wrap onto multiple lines (only on-screen items are wrapped).
//
// Controls (list):  UP/DOWN move - tap START strike out - hold START 2s edit.
//                   hold MENU (hold UP) for add / delete / all / help.
// Controls (arcade keyboard): hold UP/DOWN to spin (accelerates), tap START to
//                   pick a char, pick OK to finish, tap BACK to delete a char,
//                   hold BACK to cancel.

// ---------------------------------------------------------------- app
class App extends Application.AppBase {
    var baseItems as Array = [];        // baked (read-only originals)
    var ovr as Array = [];              // per-baked-item override text or null
    var userItems as Array = [];        // typed on the watch
    var items as Array = [];            // effective list = baked(+ovr) + user
    var checks as Array = [];           // Array<Boolean>, one per effective item
    var sel as Number = 0;
    var top as Number = 0;
    var rev as Number = 0;              // bumps when item text/count changes

    function initialize() { AppBase.initialize(); }
    function onStart(state) {}
    function onStop(state) {}

    function userKey() as String { return "user:" + ListData.sig(); }
    function ovrKey()  as String { return "ovr:"  + ListData.sig(); }
    function chkKey()  as String { return "chk:"  + ListData.sig(); }

    function getInitialView() {
        baseItems = ListData.items();
        var o = Storage.getValue(ovrKey());
        if ((o instanceof Lang.Array) && (o.size() == baseItems.size())) { ovr = o; }
        else { ovr = new [baseItems.size()]; for (var i = 0; i < ovr.size(); i++) { ovr[i] = null; } }
        var u = Storage.getValue(userKey());
        userItems = (u instanceof Lang.Array) ? u : [];
        rebuild();
        var saved = Storage.getValue(chkKey());
        if ((saved instanceof Lang.Array) && (saved.size() == items.size())) { checks = saved; }
        else { checks = new [items.size()]; for (var i = 0; i < items.size(); i++) { checks[i] = false; } }
        return [ new ListView(), new ListDelegate() ];
    }

    function rebuild() as Void {
        items = [];
        for (var i = 0; i < baseItems.size(); i++) {
            items.add((ovr[i] != null) ? ovr[i] : baseItems[i]);
        }
        for (var i = 0; i < userItems.size(); i++) { items.add(userItems[i]); }
        rev++;
    }
    function isUserItem(i as Number) as Boolean { return i >= baseItems.size(); }

    function save() as Void { Storage.setValue(chkKey(), checks); }
    function toggle(i as Number) as Void {
        if (i >= 0 && i < checks.size()) { checks[i] = !(checks[i] as Boolean); save(); }
    }
    function setAll(v as Boolean) as Void {
        for (var i = 0; i < checks.size(); i++) { checks[i] = v; }
        save();
    }
    function doneCount() as Number {
        var d = 0;
        for (var i = 0; i < checks.size(); i++) { if (checks[i] as Boolean) { d++; } }
        return d;
    }

    function addUserItem(s as String) as Void {
        userItems.add(s);
        Storage.setValue(userKey(), userItems);
        rebuild();
        checks.add(false);
        save();
        sel = items.size() - 1;
    }
    function editItem(i as Number, text as String) as Void {
        if (i < 0 || i >= items.size()) { return; }
        if (isUserItem(i)) {
            userItems[i - baseItems.size()] = text;
            Storage.setValue(userKey(), userItems);
        } else {
            ovr[i] = text;
            Storage.setValue(ovrKey(), ovr);
        }
        rebuild();
    }
    function deleteItem(i as Number) as Void {
        if (!isUserItem(i)) { return; }
        var ui = i - baseItems.size();
        var nu = [];
        for (var j = 0; j < userItems.size(); j++) { if (j != ui) { nu.add(userItems[j]); } }
        userItems = nu;
        Storage.setValue(userKey(), userItems);
        var nc = [];
        for (var j = 0; j < checks.size(); j++) { if (j != i) { nc.add(checks[j]); } }
        checks = nc;
        rebuild();
        save();
        if (sel >= items.size()) { sel = (items.size() > 0) ? items.size() - 1 : 0; }
    }
}

function getApp() as App { return Application.getApp() as App; }

// ---------------------------------------------------------- text wrapping
function wrapText(dc, s as String, maxw as Number, font) as Array {
    var words = [];
    var cur = "";
    for (var i = 0; i < s.length(); i++) {
        var ch = s.substring(i, i + 1);
        if (ch.equals(" ")) { if (cur.length() > 0) { words.add(cur); cur = ""; } }
        else { cur += ch; }
    }
    if (cur.length() > 0) { words.add(cur); }

    var lines = [];
    var line = "";
    for (var w = 0; w < words.size(); w++) {
        var wd = words[w];
        var trial = (line.length() == 0) ? wd : (line + " " + wd);
        if (dc.getTextWidthInPixels(trial, font) <= maxw) { line = trial; }
        else {
            if (line.length() > 0) { lines.add(line); line = ""; }
            while (dc.getTextWidthInPixels(wd, font) > maxw && wd.length() > 1) {
                var k = wd.length();
                while (k > 1 && dc.getTextWidthInPixels(wd.substring(0, k), font) > maxw) { k--; }
                lines.add(wd.substring(0, k));
                wd = wd.substring(k, wd.length());
            }
            line = wd;
        }
    }
    if (line.length() > 0) { lines.add(line); }
    if (lines.size() == 0) { lines.add(""); }
    return lines;
}

// ---------------------------------------------------------------- list view
class ListView extends WatchUi.View {
    var font = Graphics.FONT_XTINY;
    var lineH as Number = 20;
    var gap as Number = 3;
    var listTop as Number = 32;
    var bodyBot as Number = 160;
    var lx as Number = 14;
    var boxW as Number = 24;
    var textX as Number = 38;
    var textMaxW as Number = 120;
    var wrapped as Array = [];
    var lastRev as Number = -1;
    var moreBelow as Boolean = false;

    function initialize() { View.initialize(); }

    function onLayout(dc) {
        lineH = dc.getFontHeight(font);
        bodyBot = dc.getHeight() - 14;
        boxW = dc.getTextWidthInPixels("[x]  ", font);
        textX = lx + boxW;
        textMaxW = (dc.getWidth() - 10) - textX;
    }
    function rewrap(dc) as Void {
        var app = getApp();
        wrapped = new [app.items.size()];
        for (var i = 0; i < app.items.size(); i++) {
            wrapped[i] = wrapText(dc, app.items[i] as String, textMaxW, font);
        }
        lastRev = app.rev;
    }

    function onUpdate(dc) {
        var app = getApp();
        if (wrapped.size() != app.items.size() || lastRev != app.rev) { rewrap(dc); }
        var w = dc.getWidth();
        var cx = w / 2;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        dc.drawText(cx, 14, Graphics.FONT_XTINY,
            ListData.title() + "  " + app.doneCount().toString() + "/" + app.items.size().toString(),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        if (app.items.size() == 0) {
            dc.drawText(cx, dc.getHeight() / 2, Graphics.FONT_XTINY, "Empty - hold MENU to add",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        if (app.sel < app.top) { app.top = app.sel; }
        var avail = bodyBot - listTop;
        while (app.top < app.sel) {
            var sum = 0;
            for (var i = app.top; i <= app.sel; i++) { sum += (wrapped[i] as Array).size() * lineH + gap; }
            if (sum <= avail) { break; }
            app.top++;
        }

        var y = listTop;
        moreBelow = false;
        for (var i = app.top; i < app.items.size(); i++) {
            var lines = wrapped[i] as Array;
            if (i != app.top && (y + lines.size() * lineH) > bodyBot) { moreBelow = true; break; }
            var checked = app.checks[i] as Boolean;
            if (i == app.sel) { dc.drawText(2, y, font, ">", Graphics.TEXT_JUSTIFY_LEFT); }
            dc.drawText(lx, y, font, checked ? "[x]" : "[ ]", Graphics.TEXT_JUSTIFY_LEFT);
            var yy = y;
            for (var j = 0; j < lines.size(); j++) {
                var ln = lines[j] as String;
                dc.drawText(textX, yy, font, ln, Graphics.TEXT_JUSTIFY_LEFT);
                if (checked) {
                    var tw = dc.getTextWidthInPixels(ln, font);
                    dc.drawLine((j == 0 ? lx : textX), yy + lineH / 2, textX + tw, yy + lineH / 2);
                }
                yy += lineH;
            }
            y += lines.size() * lineH + gap;
            if (i == app.items.size() - 1) { moreBelow = false; }
        }

        if (app.top > 0) {
            dc.drawText(cx, listTop - 11, Graphics.FONT_XTINY, "^",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        if (moreBelow) {
            dc.drawText(cx, dc.getHeight() - 8, Graphics.FONT_XTINY, "v",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }
}

// ---------------------------------------------------------------- list delegate
// UP/DOWN and MENU(long-UP) stay as normal behaviors; START is intercepted so a
// tap toggles the strike-out and a 2s hold opens edit mode.
class ListDelegate extends WatchUi.BehaviorDelegate {
    var holdTimer as Timer.Timer or Null = null;
    var longFired as Boolean = false;

    function initialize() { BehaviorDelegate.initialize(); }

    function onKeyPressed(evt) as Boolean {
        var k = evt.getKey();
        if (k == WatchUi.KEY_ENTER || k == WatchUi.KEY_START) {
            if (getApp().items.size() == 0) { return true; }
            longFired = false;
            cancelHold();
            holdTimer = new Timer.Timer();
            holdTimer.start(method(:onStartHold), 2000, false);
            return true;
        }
        return false;       // let UP/DOWN/MENU/BACK behave normally
    }
    function onKeyReleased(evt) as Boolean {
        var k = evt.getKey();
        if (k == WatchUi.KEY_ENTER || k == WatchUi.KEY_START) {
            cancelHold();
            if (!longFired) {
                var app = getApp();
                if (app.items.size() > 0) { app.toggle(app.sel); }
                WatchUi.requestUpdate();
            }
            return true;
        }
        return false;
    }
    function onStartHold() as Void {
        longFired = true;
        cancelHold();
        var app = getApp();
        if (app.items.size() == 0) { return; }
        var ev = new EntryView();
        ev.editing = true;
        ev.editIndex = app.sel;
        ev.buf = app.items[app.sel] as String;
        WatchUi.pushView(ev, new EntryDelegate(ev), WatchUi.SLIDE_LEFT);
        WatchUi.requestUpdate();
    }
    function cancelHold() as Void {
        if (holdTimer != null) { holdTimer.stop(); holdTimer = null; }
    }

    function onNextPage() as Boolean {
        var app = getApp();
        if (app.sel < app.items.size() - 1) { app.sel++; }
        WatchUi.requestUpdate(); return true;
    }
    function onPreviousPage() as Boolean {
        var app = getApp();
        if (app.sel > 0) { app.sel--; }
        WatchUi.requestUpdate(); return true;
    }
    function onMenu() as Boolean {
        var app = getApp();
        var m = new WatchUi.Menu2({ :title => "Checklist" });
        m.addItem(new WatchUi.MenuItem("Add item", null, :add, {}));
        if (app.items.size() > 0 && app.isUserItem(app.sel)) {
            m.addItem(new WatchUi.MenuItem("Delete item", null, :del, {}));
        }
        m.addItem(new WatchUi.MenuItem("Uncheck all", null, :clear, {}));
        m.addItem(new WatchUi.MenuItem("Check all", null, :all, {}));
        m.addItem(new WatchUi.MenuItem("Help", null, :help, {}));
        WatchUi.pushView(m, new MenuDelegate(), WatchUi.SLIDE_UP);
        return true;
    }
}

class MenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() { Menu2InputDelegate.initialize(); }
    function onSelect(item) as Void {
        var id = item.getId();
        var app = getApp();
        if (id == :clear) { app.setAll(false); WatchUi.popView(WatchUi.SLIDE_DOWN); }
        else if (id == :all) { app.setAll(true); WatchUi.popView(WatchUi.SLIDE_DOWN); }
        else if (id == :del) { app.deleteItem(app.sel); WatchUi.popView(WatchUi.SLIDE_DOWN); }
        else if (id == :add) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            var ev = new EntryView();
            WatchUi.pushView(ev, new EntryDelegate(ev), WatchUi.SLIDE_LEFT);
        } else if (id == :help) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            WatchUi.pushView(new HelpView(), new HelpDelegate(), WatchUi.SLIDE_LEFT);
        }
        WatchUi.requestUpdate();
    }
}

// ---------------------------------------------------- arcade entry keyboard
const WHEEL = [
    "A","B","C","D","E","F","G","H","I","J","K","L","M",
    "N","O","P","Q","R","S","T","U","V","W","X","Y","Z",
    "0","1","2","3","4","5","6","7","8","9",
    "-",".",",","/","+","'","SPC","OK"
];

class EntryView extends WatchUi.View {
    var buf as String = "";
    var idx as Number = 0;
    var editing as Boolean = false;
    var editIndex as Number = -1;
    var font = Graphics.FONT_XTINY;

    function initialize() { View.initialize(); }

    function step(dir as Number) as Void {
        var n = WHEEL.size();
        idx = ((idx + dir) % n + n) % n;
    }
    function pick() as Boolean {           // true == finished (OK)
        var t = WHEEL[idx] as String;
        if (t.equals("OK")) { return true; }
        else if (t.equals("SPC")) { if (buf.length() < 60) { buf += " "; } }
        else { if (buf.length() < 60) { buf += t; } }
        return false;
    }
    function backspace() as Void {
        if (buf.length() > 0) { buf = buf.substring(0, buf.length() - 1); }
    }

    function onUpdate(dc) {
        var w = dc.getWidth();
        var cx = w / 2;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        dc.drawText(cx, 20, Graphics.FONT_XTINY, editing ? "EDIT ITEM" : "ADD ITEM",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var shown = buf + "_";
        if (shown.length() > 20) { shown = shown.substring(shown.length() - 20, shown.length()); }
        dc.drawText(cx, 46, Graphics.FONT_XTINY, shown,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.drawText(cx, 78, Graphics.FONT_XTINY, "^",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(cx, 104, Graphics.FONT_NUMBER_MILD, WHEEL[idx] as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(cx, 130, Graphics.FONT_XTINY, "v",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.drawText(cx, dc.getHeight() - 13, Graphics.FONT_XTINY, "START pick  BACK del",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

// Hold UP/DOWN to spin with acceleration. BACK tap = delete char, BACK hold = cancel.
class EntryDelegate extends WatchUi.InputDelegate {
    var view as EntryView;
    var spinTimer as Timer.Timer or Null = null;
    var backTimer as Timer.Timer or Null = null;
    var dir as Number = 0;
    var ticks as Number = 0;
    var backLong as Boolean = false;

    function initialize(v as EntryView) {
        InputDelegate.initialize();
        view = v;
    }

    function onKeyPressed(evt) as Boolean {
        var k = evt.getKey();
        if (k == WatchUi.KEY_UP || k == WatchUi.KEY_DOWN) {
            dir = (k == WatchUi.KEY_UP) ? -1 : 1;
            ticks = 0;
            view.step(dir);
            WatchUi.requestUpdate();
            armSpin(350);
            return true;
        }
        if (k == WatchUi.KEY_ENTER || k == WatchUi.KEY_START) {
            if (view.pick()) { finish(); } else { WatchUi.requestUpdate(); }
            return true;
        }
        if (k == WatchUi.KEY_ESC) {
            backLong = false;
            cancelBack();
            backTimer = new Timer.Timer();
            backTimer.start(method(:onBackHold), 2000, false);
            return true;
        }
        return false;
    }
    function onKeyReleased(evt) as Boolean {
        var k = evt.getKey();
        if (k == WatchUi.KEY_UP || k == WatchUi.KEY_DOWN) { stopSpin(); return true; }
        if (k == WatchUi.KEY_ESC) {
            cancelBack();
            if (!backLong) { view.backspace(); WatchUi.requestUpdate(); }
            return true;
        }
        return false;
    }

    function armSpin(ms as Number) as Void {
        stopSpin();
        spinTimer = new Timer.Timer();
        spinTimer.start(method(:onSpin), ms, false);
    }
    function onSpin() as Void {
        view.step(dir);
        WatchUi.requestUpdate();
        ticks++;
        var ms = 320 - ticks * 45;
        if (ms < 70) { ms = 70; }
        armSpin(ms);
    }
    function stopSpin() as Void { if (spinTimer != null) { spinTimer.stop(); spinTimer = null; } }

    function onBackHold() as Void {       // held BACK 2s -> cancel
        backLong = true;
        cancelBack();
        stopSpin();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
    function cancelBack() as Void { if (backTimer != null) { backTimer.stop(); backTimer = null; } }

    function finish() as Void {
        stopSpin(); cancelBack();
        var s = trim(view.buf);
        if (s.length() > 0) {
            if (view.editing) { getApp().editItem(view.editIndex, s); }
            else { getApp().addUserItem(s); }
        }
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
    function trim(s as String) as String {
        var a = 0; var b = s.length();
        while (a < b && s.substring(a, a + 1).equals(" ")) { a++; }
        while (b > a && s.substring(b - 1, b).equals(" ")) { b--; }
        return s.substring(a, b);
    }
}

// ---------------------------------------------------------------- help (baked-in readme)
const HELP_LINES = [
    "CHECKLIST",
    "",
    "UP / DOWN: move",
    "tap START: strike out",
    "hold START: edit item",
    "hold MENU: add / delete",
    "  / all on-off / help",
    "",
    "ARCADE KEYBOARD:",
    "  hold UP/DOWN spins",
    "  (speeds up as held)",
    "  tap START: pick char",
    "  pick OK: finish",
    "  tap BACK: delete char",
    "  hold BACK: cancel",
    "",
    "Push lists from the PC:",
    "  hnt_check.py list.txt",
    "File: =Title, #comment,",
    "  one item per line.",
    "",
    "Checks + edits are saved.",
    "Re-pushing a new list",
    "resets them."
];

class HelpView extends WatchUi.View {
    var off as Number = 0;
    var font = Graphics.FONT_XTINY;
    var lineH as Number = 20;
    var topY as Number = 16;
    var perPage as Number = 6;

    function initialize() { View.initialize(); }
    function onLayout(dc) {
        lineH = dc.getFontHeight(font);
        perPage = (dc.getHeight() - topY - 10) / lineH;
        if (perPage < 1) { perPage = 1; }
    }
    function onUpdate(dc) {
        var w = dc.getWidth();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var y = topY;
        for (var i = off; i < HELP_LINES.size() && i < off + perPage; i++) {
            dc.drawText(8, y, font, HELP_LINES[i], Graphics.TEXT_JUSTIFY_LEFT);
            y += lineH;
        }
        if (off + perPage < HELP_LINES.size()) {
            dc.drawText(w / 2, dc.getHeight() - 8, Graphics.FONT_XTINY, "v",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }
    function scroll(d as Number) as Void {
        off += d;
        var maxoff = HELP_LINES.size() - perPage;
        if (maxoff < 0) { maxoff = 0; }
        if (off < 0) { off = 0; }
        if (off > maxoff) { off = maxoff; }
    }
}

class HelpDelegate extends WatchUi.BehaviorDelegate {
    function initialize() { BehaviorDelegate.initialize(); }
    function onKey(evt) as Boolean {
        var v = WatchUi.getCurrentView()[0];
        var k = evt.getKey();
        if (k == WatchUi.KEY_DOWN) { if (v instanceof HelpView) { (v as HelpView).scroll(1); } WatchUi.requestUpdate(); return true; }
        if (k == WatchUi.KEY_UP)   { if (v instanceof HelpView) { (v as HelpView).scroll(-1); } WatchUi.requestUpdate(); return true; }
        return false;
    }
    function onBack() as Boolean { WatchUi.popView(WatchUi.SLIDE_RIGHT); return true; }
}

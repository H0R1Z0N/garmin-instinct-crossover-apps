using Toybox.Application;
using Toybox.Application.Storage;
using Toybox.WatchUi;
using Toybox.Timer;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Lang;

// ---- data model -------------------------------------------------------------
// node = { "t"=>0|1 (0 folder,1 counter), "n"=>name, "v"=>count, "ch"=>[children] }
// tree root is a folder. Navigation uses a path = array of child indices.

const TREE_KEY = "tree_v1";

function loadTree() {
    var t = Storage.getValue(TREE_KEY);
    if (t == null) {
        t = { "t"=>0, "n"=>"TallyMeter", "v"=>0, "ch"=>[] };
    }
    return t;
}

function saveTree(t) { Storage.setValue(TREE_KEY, t); }

function nodeAt(root, path) {
    var n = root;
    for (var i = 0; i < path.size(); i++) {
        n = n["ch"][path[i]];
    }
    return n;
}

// ---- folder list view -------------------------------------------------------
class FolderMenu extends WatchUi.Menu2 {
    function initialize(app) {
        var node = nodeAt(app.tree, app.path);
        Menu2.initialize({ :title => flat(node["n"]) });
        var ch = node["ch"];
        for (var i = 0; i < ch.size(); i++) {
            var c = ch[i];
            if (c["t"] == 0) {
                Menu2.addItem(new WatchUi.MenuItem(flat(c["n"]), "folder", i, null));
            } else {
                Menu2.addItem(new WatchUi.MenuItem(flat(c["n"]), "= " + c["v"].toString(), i, null));
            }
        }
        Menu2.addItem(new WatchUi.MenuItem("+ New Folder", null, -1, null));
        Menu2.addItem(new WatchUi.MenuItem("+ New Counter", null, -2, null));
        if (ch.size() > 0) {
            Menu2.addItem(new WatchUi.MenuItem("Delete...", null, -3, null));
        }
    }
}

class FolderDelegate extends WatchUi.Menu2InputDelegate {
    var app;
    function initialize(a) { Menu2InputDelegate.initialize(); app = a; }

    function onSelect(item) {
        var id = item.getId();
        if (id == -1) {
            app.beginName(0);
        } else if (id == -2) {
            app.beginName(1);
        } else if (id == -3) {
            app.showDeleteList();
        } else {
            var node = nodeAt(app.tree, app.path);
            var child = node["ch"][id];
            if (child["t"] == 0) {
                app.path.add(id);
                app.showFolder();
            } else {
                app.openCounter(id);
            }
        }
    }

    function onBack() {
        if (app.path.size() > 0) {
            app.path = app.path.slice(0, app.path.size() - 1);
            app.showFolder();
        } else {
            WatchUi.popView(WatchUi.SLIDE_RIGHT); // exit app at root
        }
    }
}

// ---- delete list ------------------------------------------------------------
class DeleteMenu extends WatchUi.Menu2 {
    function initialize(app) {
        var node = nodeAt(app.tree, app.path);
        Menu2.initialize({ :title => "Delete which?" });
        var ch = node["ch"];
        for (var i = 0; i < ch.size(); i++) {
            Menu2.addItem(new WatchUi.MenuItem(flat(ch[i]["n"]), "tap to delete", i, null));
        }
    }
}
class DeleteDelegate extends WatchUi.Menu2InputDelegate {
    var app;
    function initialize(a) { Menu2InputDelegate.initialize(); app = a; }
    function onSelect(item) {
        app.deleteChild(item.getId());
        app.showFolder();
    }
    function onBack() { app.showFolder(); }
}

// ---- counter view -----------------------------------------------------------
class CounterView extends WatchUi.View {
    var app;
    function initialize(a) { View.initialize(); app = a; }
    function onUpdate(dc) {
        var node = nodeAt(app.tree, app.path);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        var cx = dc.getWidth() / 2;
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 22, Graphics.FONT_SMALL, flat(node["n"]),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        // working (draft) value, not yet saved
        dc.drawText(cx, (h * 32) / 100, Graphics.FONT_NUMBER_THAI_HOT, app.work.toString(),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var hint;
        if (app.confirm) {
            hint = "SET again to SAVE";
        } else if (app.work != node["v"]) {
            hint = "UP+ DOWN-  SET save  BACK cancel";
        } else {
            hint = "UP +   DOWN -   BACK exit";
        }
        dc.drawText(cx, h - 18, Graphics.FONT_XTINY, hint,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
class CounterDelegate extends WatchUi.BehaviorDelegate {
    var app;
    function initialize(a) { BehaviorDelegate.initialize(); app = a; }
    function bump(delta) {
        var v = app.work + delta;
        if (v < 0) { v = 0; }
        app.work = v;
        app.confirm = false; // changing the value disarms a pending save
        WatchUi.requestUpdate();
    }
    function set() {
        if (!app.confirm) { app.confirm = true; WatchUi.requestUpdate(); } // arm
        else { app.saveCounter(); }                                        // validate
    }
    function onKey(evt) {
        var k = evt.getKey();
        if (k == WatchUi.KEY_UP)   { bump(1);  return true; }
        if (k == WatchUi.KEY_DOWN) { bump(-1); return true; }
        if (k == WatchUi.KEY_ENTER || k == WatchUi.KEY_START) { set(); return true; }
        return false;
    }
    function onSelect() { set(); return true; }
    function onBack() {
        // cancel: discard the draft; the menu shows the last saved value
        app.path = app.path.slice(0, app.path.size() - 1);
        app.showFolder();
        return true;
    }
}

// ---- arcade keyboard --------------------------------------------------------
const CHARSET = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 ";

// newlines -> spaces, for one-line labels in menus/titles
function flat(s) {
    var out = "";
    for (var i = 0; i < s.length(); i++) {
        var c = s.substring(i, i + 1);
        out = out + (c.equals("\n") ? " " : c);
    }
    return out;
}
// word-wrap one paragraph into acc; breaks at spaces, hard-breaks a long word
function wrapPara(dc, s, font, maxW, acc) {
    while (dc.getTextWidthInPixels(s, font) > maxW && s.length() > 1) {
        var i = s.length();
        while (i > 1 && dc.getTextWidthInPixels(s.substring(0, i), font) > maxW) { i--; }
        var sp = -1;
        for (var j = i - 1; j > 0; j--) {
            if (s.substring(j, j + 1).equals(" ")) { sp = j; break; }
        }
        if (sp > 0) { acc.add(s.substring(0, sp)); s = s.substring(sp + 1, s.length()); }
        else { acc.add(s.substring(0, i)); s = s.substring(i, s.length()); }
    }
    acc.add(s);
}
// split on explicit newlines, then word-wrap each piece
function wrapAll(dc, s, font, maxW) {
    var acc = [];
    var start = 0;
    for (var i = 0; i <= s.length(); i++) {
        if (i == s.length() || s.substring(i, i + 1).equals("\n")) {
            wrapPara(dc, s.substring(start, i), font, maxW, acc);
            start = i + 1;
        }
    }
    return acc;
}
class KeyboardView extends WatchUi.View {
    var app;
    var flashTimer;

    function initialize(a) { View.initialize(); app = a; }

    function onShow() {
        // park the physical hands out of the way while typing
        setClockHandPosition({
            :clockState => WatchUi.ANALOG_CLOCK_STATE_RESTING,
            :hour => null, :minute => null
        });
        app.flashOn = true;
        flashTimer = new Timer.Timer();
        flashTimer.start(method(:onFlash), 450, true);
    }
    function onHide() {
        if (flashTimer != null) { flashTimer.stop(); flashTimer = null; }
        setClockHandPosition({
            :clockState => WatchUi.ANALOG_CLOCK_STATE_SYSTEM_TIME,
            :hour => null, :minute => null
        });
    }
    function onFlash() as Void { app.flashOn = !app.flashOn; WatchUi.requestUpdate(); }

    function onUpdate(dc) {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        var cx = dc.getWidth() / 2;
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        // build the entry line: name + flashing candidate at the final position
        var name = app.kbName;
        var isChar = (app.kbIdx < CHARSET.length());
        var cand = app.currentKbLabel();
        var full;
        if (isChar) {
            full = name + (app.flashOn ? cand : "_");
        } else {
            // DEL / NL / OK: show the token flashing after the name
            full = name + (app.flashOn ? ("<" + cand + ">") : "");
        }
        if (full.equals("")) { full = "_"; }

        // honour explicit newlines, then word-wrap; shrink font if many lines
        var font = Graphics.FONT_MEDIUM;
        var maxW = dc.getWidth() - 12;
        var lines = wrapAll(dc, full, font, maxW);
        if (lines.size() > 2) {
            font = Graphics.FONT_SMALL;
            lines = wrapAll(dc, full, font, maxW);
        }
        if (lines.size() > 3) {
            font = Graphics.FONT_XTINY;
            lines = wrapAll(dc, full, font, maxW);
        }
        var fhh = dc.getFontHeight(font);
        // anchor the first line near the top and stack down, so line 2+
        // stays clear of the centre hub (physical needle socket)
        var y = fhh / 2 + 6;
        for (var k = 0; k < lines.size(); k++) {
            dc.drawText(cx, y + k * fhh, font, lines[k],
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        dc.drawText(cx, (h * 82) / 100, Graphics.FONT_XTINY,
            "UP/DOWN pick  START ok",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
class KeyboardDelegate extends WatchUi.BehaviorDelegate {
    var app;
    function initialize(a) { BehaviorDelegate.initialize(); app = a; }
    function onKey(evt) {
        var k = evt.getKey();
        var n = CHARSET.length() + 3; // +DEL +NL +OK
        if (k == WatchUi.KEY_UP) {
            app.kbIdx = (app.kbIdx - 1 + n) % n; app.flashOn = true; WatchUi.requestUpdate(); return true;
        }
        if (k == WatchUi.KEY_DOWN) {
            app.kbIdx = (app.kbIdx + 1) % n; app.flashOn = true; WatchUi.requestUpdate(); return true;
        }
        if (k == WatchUi.KEY_ENTER || k == WatchUi.KEY_START) {
            app.commitKb(); return true;
        }
        return false;
    }
    function onSelect() { app.commitKb(); return true; }
    function onBack() { app.showFolder(); return true; } // cancel naming
}

// ---- type picker for Add ----------------------------------------------------
class App extends Application.AppBase {
    var tree;
    var path;
    var kbName;
    var kbIdx;
    var kbMode; // 0 folder, 1 counter
    var flashOn;
    var work;    // draft counter value being edited
    var confirm; // true once SET armed, waiting for the 2nd press

    function initialize() {
        AppBase.initialize();
        tree = loadTree();
        path = [];
        kbName = "";
        kbIdx = 0;
        kbMode = 0;
        flashOn = true;
    }

    function getInitialView() {
        return [ new FolderMenu(self), new FolderDelegate(self) ];
    }

    function showFolder() {
        WatchUi.switchToView(new FolderMenu(self), new FolderDelegate(self), WatchUi.SLIDE_RIGHT);
    }
    function showDeleteList() {
        WatchUi.switchToView(new DeleteMenu(self), new DeleteDelegate(self), WatchUi.SLIDE_LEFT);
    }
    function openCounter(idx) {
        path.add(idx);
        var node = nodeAt(tree, path);
        work = node["v"]; // start the draft at the saved value
        confirm = false;
        WatchUi.switchToView(new CounterView(self), new CounterDelegate(self), WatchUi.SLIDE_LEFT);
    }
    function saveCounter() {
        var node = nodeAt(tree, path);
        node["v"] = work;
        saveTree(tree);
        confirm = false;
        path = path.slice(0, path.size() - 1);
        showFolder();
    }

    function beginName(mode) {
        kbMode = mode; kbName = ""; kbIdx = 0;
        WatchUi.switchToView(new KeyboardView(self), new KeyboardDelegate(self), WatchUi.SLIDE_LEFT);
    }
    function currentKbLabel() {
        var len = CHARSET.length();
        if (kbIdx < len) { return CHARSET.substring(kbIdx, kbIdx + 1); }
        if (kbIdx == len) { return "DEL"; }
        if (kbIdx == len + 1) { return "NL"; }
        return "OK";
    }
    function commitKb() {
        var len = CHARSET.length();
        if (kbIdx < len) {
            kbName = kbName + CHARSET.substring(kbIdx, kbIdx + 1);
            WatchUi.requestUpdate();
        } else if (kbIdx == len) { // DEL
            if (kbName.length() > 0) { kbName = kbName.substring(0, kbName.length() - 1); }
            WatchUi.requestUpdate();
        } else if (kbIdx == len + 1) { // NL (carriage return)
            kbName = kbName + "\n";
            WatchUi.requestUpdate();
        } else { // OK
            var name = kbName;
            if (name.equals("")) { name = (kbMode == 0) ? "Folder" : "Counter"; }
            var node = nodeAt(tree, path);
            var child;
            if (kbMode == 0) {
                child = { "t"=>0, "n"=>name, "v"=>0, "ch"=>[] };
            } else {
                child = { "t"=>1, "n"=>name, "v"=>0, "ch"=>[] };
            }
            node["ch"].add(child);
            saveTree(tree);
            showFolder();
        }
    }

    function deleteChild(idx) {
        var node = nodeAt(tree, path);
        var ch = node["ch"];
        var out = [];
        for (var i = 0; i < ch.size(); i++) {
            if (i != idx) { out.add(ch[i]); }
        }
        node["ch"] = out;
        saveTree(tree);
    }
}

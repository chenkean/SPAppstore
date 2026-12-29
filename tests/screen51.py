#!/usr/bin/env python3
"""The screen on the Qt that a unit has, 5.1, with the PC's service and made-up repositories behind it.

  python tests/screen51.py [full] [home]      after python build.py host; half a minute. Needs openssl and 7-Zip.

tests/screen.py tests much more, but on Qt 6, and that is not the same: with 1.1.6 the list of the repositories stayed
empty in a car, as Qt 5.1 calls onXChanged for a first value where Qt 6 does not. Here every list has to have as many
rows as there is data for, and Qt may not complain about anything.

Qt 5.1.1 is taken out of the installer of PyQt 5.1 (34 MB, downloaded once into build/qt51; nothing is installed)."""
import hashlib
import os
import shutil
import subprocess
import sys
import time
import urllib.request

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FILE = "PyQt5-5.1-gpl-Py3.3-Qt5.1.1-x64.exe"
FROM = "https://downloads.sourceforge.net/project/pyqt/PyQt5/PyQt-5.1/" + FILE
SHA256 = "5b7bd4b366952bd5c6789a61b6eeef608011b54f3556ea6fb2f8e18f3da14a60"
SIZES = {"full": (748, 856), "home": (748, 397)}           # full screen, and the place on the home screen
QUIET = ("Problem creating accessible interface", "Make sure to deploy Qt with accessibility", "Unsupported image format")       # of this Qt itself, and of the demo's "pictures"

DRIVER = """import QtQuick 2.0
import "@QML@" as Q
Item {
    id: w; width: @W@; height: @H@
    Q.Store { id: s; anchors.fill: parent }
    property int clicks: 0
    MouseArea { anchors.fill: parent; onPressed: w.clicks++; onWheel: {} }         // this window is on somebody's desktop: what they click is not for the Store
    function each(item, f) { for (var i = 0; i < item.children.length; i++) { f(item.children[i]); each(item.children[i], f) } }
    function having(name) { var r = null; each(s, function (c) { if (!r && c[name] !== undefined) r = c }); return r }
    function seen(c) { for (; c && c !== w; c = c.parent) if (!c.visible) return false; return true }
    function button(label) { var r = null; each(s, function (c) { if (c.label === label && c.clicked && seen(c)) r = c }); return r }
    function tap(label) { var b = button(label); check("there is a button " + label, !!b); if (b) { if (b.pressedButtons !== undefined) b.clicked(null); else b.clicked() } }
    function text(part) { var r = null; each(s, function (c) { if (typeof c.text === "string" && c.text.indexOf(part) >= 0 && c.wrapMode !== undefined && seen(c)) r = c }); return r }
    function list() { var r = null; each(s, function (c) { if (c.rowX !== undefined && c.sideways !== undefined && seen(c)) r = c }); return r }
    function check(what, ok, more) { console.log((ok ? "ok    " : "FAIL  ") + what + (ok ? "" : "  -> " + more)) }
    function rows(what, n) {
        var l = list(), up = 0
        if (l) for (var i = 0; i < l.contentItem.children.length; i++) { var c = l.contentItem.children[i]; if (c.visible && c.height > 20 && c.width > 100 && c.y < l.contentY + l.height) up++ }
        check(what + ": as many rows as there is data for (" + n + "), and they are drawn", l && n > 0 && l.count === n && up > 0 && l.height > 60, l ? l.count + " rows, " + up + " drawn, height " + l.height : "no list")
    }
    property var discover: having("finding")
    property var last: null
    function idle() { return s.online && s.offers.length > 0 && !s.busy && !s.looking }
    function read(n) { if (!idle() || s.repos.length !== n) return false; for (var i = 0; i < n; i++) if (s.repos[i].on && !s.repos[i].loaded) return false; return true }
    function old() { var n = 0; for (var i = 0; i < s.installed.length; i++) if (s.installed[i].versionCode < 100) n++; return n }
    // [what to wait for, what to do then]
    property var steps: [
        [function () { return read(2) && having("asking").visible && s.telemetry.report !== "" }, function () { last = having("asking"); check("the question about the hardware report comes", last.visible && !!text("Never your VIN"), ""); tap("See what is sent") }],
        [idle, function () { check("it shows the report", !!text('"model_code"'), ""); tap("Back"); tap("No thanks") }],
        [function () { return s.telemetry.asked && idle() }, function () { check("a no is kept", !last.visible && !s.telemetry.on, JSON.stringify(s.telemetry)) }],
        [function () { return read(2) }, function () { rows("apps", s.offers.length); s.tab = "installed" }],
        [idle, function () { rows("installed", s.installed.length); s.tab = "repos" }],
        [idle, function () { rows("repositories", 2); s.addRepo("benno/ihu-games", -1) }],
        [function () { return read(3) }, function () { rows("a repository was added", 3); tap("Discover") }],
        [function () { return discover.shown.length > 3 && !discover.finding.looking }, function () { check("Discover shows what it found", discover.visible && discover.shown.length > 3, discover.shown.length); tap("Add") }],
        [idle, function () { tap("Yes") }],
        [function () { return s.repos.length === 4 && idle() }, function () { tap("Close") }],
        [function () { return s.repos.length === 4 && idle() }, function () { rows("one was added from Discover", 4); s.request("POST", "/api/repo/remove?index=2", function () { s.poll() }) }],
        [function () { return s.repos.length === 3 && idle() }, function () { rows("one was removed", 3); s.switchRepo(2, false) }],
        [function () { return s.repos[2].on === false && idle() }, function () { rows("one was switched off", 3); check("it is off", s.repos[2].on === false, ""); s.switchRepo(2, true) }],
        [function () { return read(3) }, function () {
            var r = null; for (var i = 0; i < s.repos.length; i++) if (s.repos[i].branches && s.repos[i].branches.length > 1) r = s.repos[i]
            check("there are branches to choose from", !!r, JSON.stringify(s.repos)); last = having("repo"); if (r) last.open(r) }],
        [idle, function () { check("the choice of a branch opens", last.visible, last + ", " + clicks + " clicks in the window, " + JSON.stringify(last.repo)); last.visible = false; s.tab = "apps" }],
        [idle, function () { each(s, function (c) { if (c.sourcesAsked) last = c }); last.search("compass") }],
        [idle, function () { rows("a search in the apps", 1); last.search("") }],
        [idle, function () { rows("the search is over", s.offers.length); last.filter(false) }],
        [idle, function () { rows("the filter is off", s.offers.length); last.filter(true) }],
        [idle, function () { rows("the filter is on again", s.offers.length); last = having("channelAsked"); last.open() }],
        [idle, function () { check("the settings open, in groups", last.visible && !!text("Storage") && !!text("Show notifications") && s.notify.all, JSON.stringify(s.notify)); tap("Show notifications") }],
        [function () { return !s.notify.all && idle() }, function () { check("a switch there works, and what depends on it goes", !s.notify.all && !button("New apps"), JSON.stringify(s.notify)); tap("Show notifications") }],
        [function () { return s.notify.all && idle() }, function () { check("and comes back", !!button("New apps"), ""); last.visible = false; last = having("logsAsked") }],
        [idle, function () { s.act("/api/details?on=1") }],
        [function () { return s.details && idle() && !!button("Details of " + s.offers[0].app.name) }, function () { tap("Details of " + s.offers[0].app.name) }],
        [idle, function () { check("a card opens, with what there is to know", !!text("App ID") && !!text("SHA-256 of the package"), ""); tap("Details of " + s.offers[0].app.name) }],
        [idle, function () { check("and closes", !text("App ID"), ""); s.act("/api/details?on=0"); s.act("/api/allow?on=1") }],
        [function () { return !s.details && s.st.allowed && idle() }, function () { s.act("/api/background?on=1") }],
        [function () { return s.back && s.back.state === "second" && idle() }, function () { check("the test run of updates in the background gets through its first part", s.back.state === "second" && !text("did not get through"), JSON.stringify(s.back)); s.act("/api/background?on=0") }],
        [function () { return s.back.state === "off" && idle() }, function () { check("and can be switched off", s.back.state === "off", ""); last.open() }],
        [idle, function () { check("the info page opens", last.visible, ""); last.visible = false; last = having("files"); last.open() }],
        [idle, function () { check("the USB page opens", last.visible, ""); last.visible = false; check("there are updates", old() > 1, old()); tap("Update all") }],
        [function () { return s.busy || button("Yes") }, function () { if (button("Yes")) tap("Yes") }],
        [function () { return s.busy }, function () { rows("while apps are updated", s.offers.length) }],
        [function () { return idle() && old() === 0 }, function () { check("all are up to date", old() === 0, old()); s.tab = "installed" }],
        [idle, function () { rows("installed, after the updates", s.installed.length); s.tab = "repos" }],
        [idle, function () { rows("the repositories are still there", 3); check("none is added automatically so far", !s.autoAdd, ""); s.act("/api/auto-add?on=1") }],
        [function () { return s.autoAdd && read(8) }, function () { rows("those that Discover found were added automatically, but for the one that was removed", 8); check("they say so", s.repos.filter(function (r) { return r.auto }).length === 5, JSON.stringify(s.repos)); s.act("/api/auto-add?on=0") }],
        [function () { return !s.autoAdd && idle() }, function () { rows("they stay when that is switched off", 8); var l = list(); l.contentY = l.originY + 150; w.place = top(); s.switchRepo(3, false) }],
        [function () { return s.repos[3].on === false && idle() }, function () { rows("one far down was switched off", 8) }],
        [idle, function () { stays("the list stays where it is"); s.switchRepo(3, true) }],       // a step later: this Qt lets the timer in while it makes the rows anew
        [function () { return s.repos[3].on !== false && read(8) }, function () { rows("and on again", 8) }],
        [idle, function () { stays("the list still stays where it is"); s.tab = "installed"; last = s.installed.length }],
        [idle, function () { check("starting with the car is not offered", !button("Start with car") && !button("Starts with car"), ""); tap("Uninstall") }],
        [idle, function () { tap("Yes") }],
        [function () { return s.installed.length === last - 1 && idle() }, function () {
            check("an app is uninstalled, and the banner says so without a dialog", s.outcome && /removed$/.test(s.outcome.title) && !!text(s.outcome.title) && !having("selfUpdate").visible && s.removing === "", JSON.stringify(s.outcome))
            if (last > 1) rows("installed, without the one that is gone", last - 1); Qt.quit() }]]
    property var place: null
    function top() { var l = list(), y = l.contentY + 12, r = l.itemAt(l.width / 2, y); return { row: l.indexAt(l.width / 2, y), y: r ? r.y - l.contentY : 999, from: l.contentY + " of " + l.originY } }       // what one sees: this Qt moves originY about
    function stays(what) { var t = top(); check(what, w.place.row > 0 && t.row === w.place.row && Math.abs(t.y - w.place.y) < 2, JSON.stringify([w.place, t])) }
    property int at: 0
    property int waited: 0
    Timer { interval: 100; running: true; repeat: true
            onTriggered: { var f = steps[at]; if (!f || ++waited < 4) return; if (!f[0]() && waited < 100) return; if (waited >= 100) check("step " + at + " came to its end in 10 seconds", false, ""); waited = 0; at++; f[1]() } }
}
"""


def qt():
    d = os.path.join(HERE, "build", "qt51")
    q = os.path.join(d, "Lib", "site-packages", "PyQt5")
    if not os.path.isfile(os.path.join(q, "qmlscene.exe")):
        os.makedirs(d, exist_ok=True)
        exe = os.path.join(d, FILE)
        if not os.path.isfile(exe):
            print("downloading", FROM)
            with urllib.request.urlopen(urllib.request.Request(FROM, headers={"User-Agent": "curl/8"}), timeout=120) as r, open(exe + ".part", "wb") as f:
                shutil.copyfileobj(r, f)
            os.replace(exe + ".part", exe)
        if hashlib.sha256(open(exe, "rb").read()).hexdigest() != SHA256:
            sys.exit("%s is not the file that it should be: delete it" % exe)
        z = shutil.which("7z") or r"C:\Program Files\7-Zip\7z.exe"
        subprocess.check_call([z, "x", "-y", "-bd", "-o" + d, exe, r"Lib\site-packages\PyQt5\*.dll", r"Lib\site-packages\PyQt5\qmlscene.exe", r"Lib\site-packages\PyQt5\qml", r"Lib\site-packages\PyQt5\plugins"], stdout=subprocess.DEVNULL)
    return q


def main():
    q = qt()
    sys.path[:0] = [os.path.join(HERE, "tools"), os.path.join(HERE, "tests")]
    import preview
    good = total = 0
    for name in [a for a in sys.argv[1:] if a in SIZES] or list(SIZES):
        preview.stop_service()
        time.sleep(0.3)
        if preview.answers():
            sys.exit("something else already answers on 127.0.0.1:47110: close it first")
        options, ca = main.demo = getattr(main, "demo", None) or preview.demo()
        preview.prepare(True, ca)
        preview.demo_installed()
        subprocess.Popen([os.path.join(preview.STORE, preview.EXE), "--root", preview.ROOT, "--quick", "--telemetry", "preview"] + options, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        text = DRIVER.replace("@QML@", "file:///" + os.path.join(HERE, "qml").replace("\\", "/")).replace("@W@", str(SIZES[name][0])).replace("@H@", str(SIZES[name][1]))
        path = os.path.join(HERE, "build", "qt51", "driver-%s.qml" % name)
        open(path, "w").write(text)
        env = dict(os.environ, PATH=q + os.pathsep + os.environ["PATH"], QML2_IMPORT_PATH=os.path.join(q, "qml"), QT_QPA_PLATFORM_PLUGIN_PATH=os.path.join(q, "plugins", "platforms"))
        p = subprocess.Popen([os.path.join(q, "qmlscene.exe"), path], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        ended = True
        try:
            out = p.communicate(timeout=60)[0]
        except subprocess.TimeoutExpired:
            p.kill()
            out, ended = p.communicate()[0], False
        preview.stop_service()
        lines = [x.strip() for x in out.decode("utf-8", "replace").splitlines() if x.strip()]
        said = [x for x in lines if x.startswith(("ok  ", "FAIL"))]
        bad = [x for x in lines if x not in said and not any(s in x for s in QUIET)]
        print("---- %s, %d x %d" % ((name,) + SIZES[name]))
        for x in said + ["%s  every step was reached" % ("ok  " if ended and p.returncode == 0 else "FAIL"), "%s  Qt 5.1 has nothing to complain about%s" % ("FAIL" if bad else "ok  ", "".join("\n        " + b for b in sorted(set(bad))[:12]))]:
            print(x)
            total += 1
            good += x.startswith("ok")
    print("%d of %d checks passed" % (good, total))
    return 0 if good == total else 1


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""SPAppstore - test of the screen on a PC: the real QML against a stand-in for the service.

  python tests/screen.py [folder [part]]      the folder gets pictures of the screen; part: one of PARTS below

When it looks for updates by itself, what works while a refresh hangs, and the bar along the
bottom. All of it takes about four minutes; the parts can run at the same time. Needs PySide6, and without
a part the port 47110, so close the preview."""
import http.server
import json
import os
import re
import sys
import threading
import time
import urllib.parse

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QPA_FONTDIR", r"C:\Windows\Fonts")
from PySide6.QtCore import Q_ARG, QMetaObject, QEventLoop, QPoint, QPointF, Qt, QTimer, QUrl  # noqa: E402
from PySide6.QtGui import QFont, QGuiApplication  # noqa: E402
from PySide6.QtQuick import QQuickItem, QQuickView  # noqa: E402
from PySide6.QtTest import QTest  # noqa: E402

QML = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "qml", "main.qml")
svc = {"looks": 0, "offline": False, "until": 0, "version": "1", "posts": [], "installed": True, "kind": "refresh", "can": "3.2", "any": False, "branch": "main", "repos": True,
       "discover": {"looking": False, "checked": 0, "total": 0, "skipped": 0, "error": "", "found": []}}
results = []
PARTS = ("usb", "retry", "discover", "info", "versions", "lists", "apps", "queue", "share")
part = sys.argv[2] if len(sys.argv) > 2 else ""
PORT = 47110 + (PARTS.index(part) + 1 if part else 0)     # 47110 is where the screen looks by itself


TELLS = {"all": True, "updating": True, "ready": True, "apps": True, "repos": True, "duration": 2, "why": ""}
REPORT = json.dumps({"format": 1, "homebrew": {"version": "1.4.7", "channel": "beta"}, "unit": {"ihu": "3.2", "ihu_from": "detected", "board_revision": 5, "board_structure": "0x00010000", "windows_ce": "7.0.2864"},
                     "hardware": {"cpu": "ARM level 15 revision 1", "cores": 4, "cpu_features": "0x0C00001B", "gpu": "RGX", "ram_mb": 2048, "ram_free_mb": 900, "storage_gb": 29, "storage_free_gb": 12},
                     "car": {"model_code": 4, "engine_code": 12, "propulsion_code": 1, "gearbox_code": 2, "ihu_level_code": 3, "amplifier_code": 2, "steering_code": 1, "driver_display_code": 2, "head_up_display_code": 1,
                             "connectivity_code": 1, "year": 2019}}, separators=(",", ":"))


class Service(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def answer(self, o):
        b = json.dumps(o).encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def do_POST(self):
        svc["posts"].append(self.path)
        if self.path.startswith("/api/ihu-any"):
            svc["any"] = self.path.endswith("1")
        if self.path.startswith("/api/ask?"):
            svc["ask-install" if "what=install" in self.path else "ask-uninstall" if "what=uninstall" in self.path else "ask"] = self.path.endswith("1")
        if self.path.startswith("/api/background"):
            svc["background"] = dict(state="first" if self.path.endswith("on=1") else "off", running=True, step="Reading the repositories", note="", off="", last="", stick="")
        if self.path.startswith("/api/auto-add"):
            svc["auto-add"] = self.path.endswith("1")
        if self.path.startswith("/api/notify/duration?step="):
            svc["notify"] = dict(svc.get("notify", TELLS), duration=int(self.path[-1]))
        if self.path.startswith("/api/notify?what="):
            what, on = re.fullmatch(r"/api/notify\?what=(\w+)&on=([01])", self.path).groups()
            svc["notify"] = dict(svc.get("notify", TELLS), why="", **{what: on == "1"})
        if self.path.startswith("/api/details"):
            svc["details"] = self.path.endswith("1")
        if self.path.startswith("/api/logs/keep?days="):
            svc["log-days"] = int(self.path.split("=")[1])
        if self.path.startswith("/api/telemetry?on="):
            svc["telemetry"].update(asked=True, on=self.path.endswith("1"), state=svc.get("share-state", "sent") if self.path.endswith("1") else svc["telemetry"]["state"], before=svc["telemetry"]["before"] or self.path.endswith("1") and "share-state" not in svc)
        if self.path == "/api/telemetry/again":
            svc["telemetry"].update(again=False, state=svc.get("share-state", "sent"))
        if self.path == "/api/telemetry/look":
            svc["telemetry"]["report"] = REPORT
        if self.path == "/api/cache/clear":
            svc["cleared"] = True
        if self.path.startswith("/api/queue?") and "queue-kind" in svc:
            svc.update(kind="update", until=time.time() + 60)
        if self.path.startswith("/api/refresh"):
            svc["looks"] += 1
            svc.update(kind="refresh", until=time.time() + svc.get("long", 0.4))
        if self.path.startswith("/api/uninstall"):
            if "refuses" in svc:
                self.answer({"ok": False, "error": svc["refuses"]})
                return
            svc.update(kind="uninstall", until=time.time() + svc.get("removal", 0.4))
            if not svc.get("job-error"):
                threading.Timer(svc.get("removal", 0.4), svc.update, kwargs={"installed": False}).start()
        if self.path.startswith("/api/discover"):
            svc.update(discover=svc.get("finds", svc["discover"]))
        if self.path.startswith("/api/repo/add"):
            if svc.get("full"):
                self.answer({"ok": False, "error": "The repository list is full."})
                return
            for f in svc["discover"]["found"]:
                f["added"] = f["added"] or f["full"] == urllib.parse.unquote(self.path.split("url=")[1])
        if self.path.startswith("/api/repo/switch"):
            svc["on"] = self.path.endswith("1")
        if self.path.startswith("/api/repo/branch"):
            svc["branch"] = self.path.split("name=")[1]
        if self.path.startswith("/api/channel"):
            svc["channel"] = self.path.split("name=")[1]
        if self.path.startswith("/api/autostart"):
            svc["auto"] = self.path.split("id=")[1]
        if self.path.startswith("/api/usb/look"):
            if "open=" in self.path or "up=" in self.path:
                svc.update(dir="My apps\\Games" if "open=" in self.path else "")
            svc["look"] = svc.get("look", 0) + 1
        if self.path == "/api/logs/save":
            self.answer({"ok": True, "said": "2 logs saved"} if svc.get("stick") else {"ok": False, "error": "No USB stick found."})
            return
        self.answer({"ok": True})

    def do_GET(self):
        if self.path.startswith("/api/icon"):
            data = open(os.path.join(os.path.dirname(os.path.dirname(QML)), "assets", "icon.png"), "rb").read()
            self.send_response(200)
            self.send_header("Content-Type", "image/png")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return
        if self.path.startswith("/api/discover/apps"):
            svc["gets"] = svc.get("gets", []) + [self.path]
            self.answer({"apps": [{"id": "0x%08X" % (0x70 + i), "name": n, "supported": not i, "summary": s} for i, (n, s) in enumerate((("Weather", "The weather where you are, told in a sentence that needs more than one line on this screen."), ("Radio", "Plays <b>radio</b>."), ("Bare", "")))]})
            return
        bad = svc["offline"]
        self.answer({
            "version": svc["version"], "ihu": "3.2", "ihuCan": svc["can"], "board": "revision 5, structure 0x00010000", "ihuAny": svc["any"], "addAsk": svc.get("ask", True), "installAsk": svc.get("ask-install", True), "uninstallAsk": svc.get("ask-uninstall", True), "logDays": svc.get("log-days", 30), "details": svc.get("details", False), "telemetry": svc.get("telemetry"), "notify": svc.get("notify", TELLS), "autoAdd": svc.get("auto-add", False), "background": svc.get("background", {"state": "off", "running": False, "step": "", "note": "", "off": "", "last": "", "stick": ""}), "freeMb": 1, "autostart": svc.get("auto", "0x00000000"), "restartNeeded": False, "allowed": True,
            "job": {"running": time.time() < svc["until"], "live": False, "done": svc.get("job-done", 0), "total": svc.get("job-total", 0), "kind": svc["kind"], "phase": svc.get("phase", "x"), "app": svc.get("job-app", "A"), "error": svc.get("job-error", "") if time.time() >= svc["until"] else ""},
            "update": {"source": True, "available": not bad and not svc.get("newest"), "pending": False, "size": 1, "version": "9", "error": "Cannot reach x" if bad else "", "older": svc.get("older", []), "previous": svc.get("before"),
                       "canBeta": True, "channel": svc.get("channel", ""), "channels": svc.get("channels", []), "newestCode": svc.get("newestCode", 0)},
            "storeId": "0x000000C1", "queue": svc.get("queue", []), "usb": {"stick": svc.get("plugged", False), "looking": False, "look": svc.get("look", 0), "more": 0, "dir": svc.get("dir", ""), "folders": svc.get("folders", []), "files": svc.get("files", [])}, "discover": svc["discover"],
            "repos": [{"index": 0, "on": svc.get("on", True), "apps": 1, "loaded": not bad, "url": "u", "label": "a/b", "name": "n", "branch": svc["branch"], "defaultBranch": "main", "noBranches": False, "branches": svc.get("branches", ["main"]), "error": "Cannot reach x" if bad else ""}] if svc["repos"] is True else svc["repos"] or [],
            "apps": svc["apps"] if svc.get("apps") is not None else [{"repo": 0, "id": "0x%x" % (i + 1), "size": 1, "versionCode": 1, "state": svc.get("state", "available"), "name": "A", "version": "1", "summary": "", "author": "",
                      "installedVersion": "", "conflict": "B" if svc.get("state") == "conflict" else "", "supported": True, "madeFor": not svc["any"], "ihu": "", "icon": svc.get("icon", ""), "versions": svc.get("versions", [])} for i in range(svc.get("many", 1))],
            "installed": [{"id": "0x1", "name": "A", "version": "1", "versionCode": 1, "icon": svc.get("icon", ""), "repo": "u", "repoLabel": "a/b", "previous": svc.get("kept")}] if svc["installed"] is True else svc["installed"] or []})


def wait(s):
    loop = QEventLoop()
    QTimer.singleShot(int(s * 1000), loop.quit)
    loop.exec()


def check(name, ok, detail=""):
    results.append(bool(ok))
    print("%s  %s%s" % ("ok  " if ok else "FAIL", name, "" if ok else "  -> %s" % (detail,)))


def main():
    try:
        http.server.ThreadingHTTPServer.allow_reuse_address = False      # Windows would let two runs share the port
        srv = http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Service)
    except OSError:
        sys.exit("port %d is in use: close the preview first" % PORT)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    app = QGuiApplication([])
    app.setFont(QFont("Segoe UI"))                  # about as wide as the unit's own
    # The unit's Qt 5.1 was built without drag and drop: naming any of it stops the whole screen from loading (0.1.12, 0.1.13)
    lacking = re.compile(r"\bdrag\s*[.{]|\bDrag\b|\bDropArea\b|import QtQuick 2\.[1-9]|import Qt(?!Quick 2\.0)")
    bad = ["%s:%d" % (f, n) for f in sorted(os.listdir(os.path.dirname(QML))) if f.endswith(".qml")
           for n, line in enumerate(open(os.path.join(os.path.dirname(QML), f), encoding="utf-8"), 1) if lacking.search(line.split("//")[0])]
    check("the screen uses nothing that the unit's Qt lacks", not bad, bad)
    warnings = []
    view = QQuickView()
    view.engine().warnings.connect(lambda w: warnings.extend(x.toString() for x in w))
    view.setSource(QUrl.fromLocalFile(QML))
    if view.errors():
        sys.exit("\n".join(e.toString() for e in view.errors()))
    view.show()
    plane = view.rootObject()
    store = [c for c in plane.childItems() if c.property("lookTries") is not None][0]
    store.setProperty("api", "http://127.0.0.1:%d" % PORT)

    def button(label):
        """where the visible button with this text is: (left edge, the point to tap)"""
        todo = [plane]
        while todo:
            i = todo.pop()
            if i.isVisible():
                if i.property("label") == label:
                    p = i.mapToScene(QPointF(0, 0))
                    return p.x(), QPoint(int(p.x() + i.width() / 2), int(p.y() + i.height() / 2))
                todo += i.childItems()
        raise LookupError(label)

    def reach(label):
        """scrolls the settings to the line that has this"""
        flick = named("settingsList")
        todo = [flick] if flick else []
        while todo:
            i = todo.pop()
            if i.property("label") == label and i.isVisible():
                y = i.mapToItem(flick, QPointF(0, 0)).y()
                if y < 8 or y + i.height() > flick.height() - 8:
                    flick.setProperty("contentY", max(0, min(flick.property("contentHeight") - flick.height(), flick.property("contentY") + y - flick.height() / 2)))
                    wait(0.2)
                return
            todo += i.childItems()

    def tap(label):
        reach(label)
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, button(label)[1])
        wait(0.3)

    def picture(name):
        if len(sys.argv) > 1:
            view.grabWindow().save(os.path.join(sys.argv[1], name + ".png"))

    # ---- when it looks by itself
    looks = lambda: svc["looks"]
    plane.setProperty("layoutState", 3)
    wait(4)
    check("opening with a list already filled looks once", looks() == 1, looks())
    check("the screen has told the service that it came up", svc["posts"].count("/api/shown") == 1, svc["posts"])
    def there(label):
        try:
            return bool(button(label))
        except LookupError:
            return False
    check("the bar along the bottom has Full screen, and nothing else", button("Full screen")[1].y() > 900 and not there("Logs") and not there("Restart"))
    picture("apps")
    plane.setProperty("layoutState", 4)
    wait(2)
    check("full screen does not look again", looks() == 1, looks())
    check("in full screen there is no bar", not there("Full screen") and not there("Logs") and not there("Restart"))
    plane.setProperty("layoutState", 2)
    wait(1)
    plane.setProperty("layoutState", 3)
    wait(2.5)
    check("shown again within a minute: no look", looks() == 1, looks())
    plane.setProperty("layoutState", 2)
    store.setProperty("lookedAt", time.time() * 1000 - 61000)
    wait(2.5)
    check("hidden: no look", looks() == 1, looks())
    plane.setProperty("layoutState", 3)
    wait(3)
    check("shown again later: looks", looks() == 2, looks())

    # ---- the info icon
    def named(name):
        todo = [plane]
        while todo:
            i = todo.pop()
            if i.objectName() == name and i.isVisible():
                return i
            todo += i.childItems()

    def texts(item):
        out = [item.property("text")] if item.isVisible() and item.property("text") else []
        for c in item.childItems():
            out += texts(c) if c.isVisible() else []
        return out

    def tap_item(name):
        i = named(name)
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, i.mapToScene(QPointF(i.width() / 2, i.height() / 2)).toPoint())
        wait(0.3)

    def labels(item):
        out = [item.property("label")] if item.property("label") else []
        for c in item.childItems():
            out += labels(c) if c.isVisible() else []
        return out

    def all_of(label):
        """where the visible buttons with this text are, from the top down"""
        todo, out = [plane], []
        while todo:
            i = todo.pop()
            if i.isVisible():
                todo += i.childItems()
                if i.property("label") == label:
                    out.append(i.mapToScene(QPointF(i.width() / 2, i.height() / 2)).toPoint())
        return sorted(out, key=lambda p: p.y())

    def lowest(label):                                  # the keyboard's, and not what lies behind it
        return all_of(label)[-1]

    # ---- VBFs on a USB stick, and the version that was kept
    def usb_checks():
        def said():
            return named("usbSaid").property("text") if named("usbSaid") else ""

        def usb_file(n, state, **more):
            f = {"n": n, "id": "0x%08X" % (0x60 + n), "size": 2000000, "versionCode": 2, "self": False, "supported": True, "state": state, "file": "file%d.vbf" % n, "name": "App %d" % n,
                 "version": "2.%d" % n, "problem": "", "conflict": "", "installedVersion": "", "icon": ""}
            return dict(f, **more)

        tap("Repositories")
        tap("Install from USB")
        wait(2)
        check("USB: without a stick it says so", "No USB stick" in said(), said())
        svc["plugged"] = True
        wait(6)
        check("USB: it looks again by itself; a stick without VBFs is something else", "no .vbf files" in said(), said())
        svc["folders"] = ["Games", "Music"]
        wait(6)
        check("USB: folders are listed", said() == "" and "Games" in texts(plane) and not there("Back"), texts(plane))
        tap("Open")
        wait(2)
        check("USB: the folder that was tapped is opened, its place is shown, and there is a way back", [p for p in svc["posts"] if "&open=1" in p] and there("Back") and
              named("usbDir").property("text") == "My apps / Games", (svc["posts"][-3:], texts(plane)))
        svc["folders"] = ["Games"]
        svc["files"] = [usb_file(0, "available", icon="/api/icon?usb=0&look=1")]
        wait(2)
        picture("usb-folder")
        tap("Back")
        wait(2)
        check("USB: and back", "/api/usb/look?up=1" in svc["posts"] and not there("Back"), svc["posts"][-3:])
        svc["folders"] = []
        svc["files"] = [usb_file(0, "available", icon="/api/icon?usb=0&look=1"), usb_file(1, "update", installedVersion="1.9"), usb_file(2, "older", installedVersion="3.0"),
                        usb_file(3, "installed", installedVersion="2.3"), usb_file(4, "bad", name="file4.vbf", version="", problem="The VBF is damaged: it ends too early. Was it copied completely?"),
                        usb_file(5, "conflict", conflict="Radio"), usb_file(6, "update", id="0x000000C1", self=True, name="Homebrew", version="9.9", installedVersion="1")]
        wait(6)
        seen = texts(plane)
        check("USB: the files are listed by name, with what can be done", said() == "" and all(t in seen for t in ("App 0", "Install", "Update", "Go back", "Reinstall", "Not usable")) and
              any("ends too early" in t for t in seen), seen)
        picture("usb")
        tap("Reinstall")
        check("USB: it asks first, and says that the version before is kept", "Install App 3 2.3?" in texts(plane) and any("Version 2.3 is kept" in t for t in texts(plane)), texts(plane))
        picture("usb-ask")
        n = len(svc["posts"])
        tap("Cancel")
        check("USB: Cancel does nothing", not [p for p in svc["posts"][n:] if "install" in p])
        tap("Go back")
        tap("Yes")
        wait(1)
        check("USB: a yes installs that file of that list", "/api/usb/install?look=%d&n=2" % svc["look"] in svc["posts"], svc["posts"][-4:])
        for d in store.childItems():
            if d.property("result") is not None:
                d.setProperty("visible", False)
        svc["files"] = svc["files"][5:6]
        wait(2)
        tap("Install")
        check("USB: another app with the same ID gets a warning and a red button", "This conflicts with an installed app" in texts(plane) and there("Replace"), texts(plane))
        tap("Cancel")
        [c for c in store.childItems() if c.property("filesKey") is not None][0].setProperty("visible", False)

        # ---- the version that was kept
        svc["kept"] = {"versionCode": 1, "version": "0.9"}
        wait(2)
        tap("Installed")
        tap("Versions")
        check("a kept version can be gone back to, also where the numbers are the same", there("0.9  (the one before, kept here)") and there("1  (installed)"), texts(plane))
        picture("kept")
        tap("0.9  (the one before, kept here)")
        tap("Yes")
        wait(1)
        check("and that asks the service for it", "/api/previous?id=0x1" in svc["posts"], svc["posts"][-4:])
        for d in store.childItems():
            if d.property("result") is not None:
                d.setProperty("visible", False)
        svc["kept"] = None
        wait(2)
        tap("Repositories")

    # ---- without a connection it tries again by itself
    def retry_checks():
        svc["offline"] = True
        n = looks()
        plane.setProperty("layoutState", 2)
        store.setProperty("lookedAt", 0)
        wait(0.3)
        plane.setProperty("layoutState", 3)
        wait(4)
        check("offline: looked", looks() == n + 1, looks())
        wait(20)
        check("offline: tried again by itself", looks() == n + 2, looks())
        svc["offline"] = False
        wait(22)
        check("connection back: found", looks() == n + 3 and store.property("lookTries") == 0, looks())
        svc["version"] = "2"
        wait(3)
        check("a new service version is asked to look", looks() == n + 4, looks())

    # ---- repositories that others have published
    def discover_checks():
        def found(n, **more):
            return dict({"full": "user%d/sensus-apps" % n, "name": "Apps of user %d" % n, "apps": 2, "names": "Weather, Radio", "added": False}, **more)

        def first_add():
            """where the first Add button that is wholly inside the list is: others are there too, cut off at its edges"""
            box = named("discoverList")
            edge, todo, ys = box.mapToScene(QPointF(0, 0)).y(), [box], []
            while todo:
                i = todo.pop()
                todo += i.childItems()
                y = i.mapToScene(QPointF(0, 0)).y()
                if i.property("label") == "Add" and i.isVisible() and y >= edge and y + i.height() <= edge + box.height():
                    ys.append(QPoint(int(i.mapToScene(QPointF(i.width() / 2, 0)).x()), int(y + i.height() / 2)))
            return min(ys, key=lambda p: p.y())

        page = [c for c in store.childItems() if c.property("finding") is not None][0]

        def shown():
            v = page.property("shown")
            return v.toVariant() if hasattr(v, "toVariant") else v

        def accents():
            many[4].update(names="Gr\u00fc\u00dfe \u00c9t\u00e9")
            wait(2)
            QMetaObject.invokeMethod(page, "search", Q_ARG("QVariant", "grusse ete"))
            out = shown()
            QMetaObject.invokeMethod(page, "search", Q_ARG("QVariant", ""))
            return out

        def add_first():
            QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, first_add())
            wait(0.3)

        def said():
            return [named(x).property("text") if named(x) else "" for x in ("discoverSaid", "discoverError")]

        quiet = {"looking": False, "checked": 0, "total": 0, "skipped": 0, "error": "", "found": []}
        svc["repos"] = False
        wait(2)
        tap("Repositories")
        check("without repositories the page says what to do", any(t.startswith("None yet. Discover") for t in texts(plane)), texts(plane))
        picture("repos-none")
        svc["repos"] = True
        wait(2)
        xs = [button(b) for b in ("Discover", "Add repository", "Install from USB", "Refresh", "Edit", "Remove", "Switch off a/b")]
        check("the page has every way to get apps, and the list below them", max(p.y() for _, p in xs[:3]) < xs[3][1].y() < xs[4][1].y() == xs[5][1].y() == xs[6][1].y() and
              all(0 < p.x() < 768 for _, p in xs), xs)
        picture("repos-new")
        both = "Add repositories automatically"
        def switches(item):
            return ([item] if item.property("label") == both else []) + [x for c in item.childItems() if c.isVisible() for x in switches(c)]
        auto = lambda: [i.property("on") for i in switches(plane)]
        check("repositories are not added automatically unless the user wants it", auto() == [False], auto())
        check("the switch for that is on the card, under Discover", xs[0][1].y() + 40 < button(both)[1].y() < xs[1][1].y() - 40 and button(both)[1].x() < 748, (xs[0], button(both), xs[1]))
        tap(both)
        wait(0.6)
        check("a tap switches it on", "/api/auto-add?on=1" in svc["posts"] and auto() == [True], (svc["posts"][-3:], auto()))
        picture("repos-auto")
        tap_item("settingsIcon")
        wait(0.3)
        check("the settings have the same switch", auto() == [True, True] and any("One you remove stays away" in t for t in texts(plane)), auto())
        picture("settings-auto")
        reach(both)
        i = switches(named("settingsPage"))[0]
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, i.mapToScene(QPointF(i.width() / 2, i.height() / 2)).toPoint())
        wait(0.6)
        check("which switches it off again", svc["posts"][-1] == "/api/auto-add?on=0" and auto() == [False, False], (svc["posts"][-3:], auto()))
        tap("Close")
        svc["posts"][:] = [p for p in svc["posts"] if "auto-add" not in p]
        check("nothing is searched before Discover is opened", not [p for p in svc["posts"] if "discover" in p], svc["posts"])
        svc["finds"] = dict(quiet, looking=True)
        tap("Discover")
        wait(1)
        check("Discover searches, and says so", "/api/discover" in svc["posts"] and said() == ["Searching GitHub...", ""], (svc["posts"], said()))
        picture("discover-search")
        svc["discover"] = dict(quiet, looking=True, checked=3, total=8, found=[found(1), found(3)])
        wait(1.5)
        check("what was read is there while it goes on", "Reading repository 4 of 8..." in said() and "user3/sensus-apps" in texts(plane), said())
        picture("discover-reading")
        many = [found(i) for i in range(1, 13)]
        many[0].update(name="<b>Bold</b> <img src='http://127.0.0.1:9/x.png'>")
        many[1].update(added=True)
        many[2].update(full="a-user-with-a-long-name-0123456789/a-repository-with-quite-a-long-name", name="A repository whose maker had very much to say about it", apps=40,
                       names=", ".join("Application %d" % i for i in range(14)))
        many[3].update(apps=1, names="Weather")
        svc["discover"] = dict(quiet, checked=12, total=14, skipped=2, found=many)
        wait(2)
        t = texts(plane)
        check("the text of strangers is shown as it is", many[0]["name"] in t, t)
        check("those that are in the list are left out at first", not there("Added") and "user2/sensus-apps" not in t and "user4/sensus-apps" in t, t)
        tap("All")
        t = texts(plane)
        check("All shows them too, and they cannot be added again", there("Added") and "user2/sensus-apps" in t and "1 app: Weather" in t and "2 apps: Weather, Radio" in t, t)
        check("a list that is there needs no words above it", said() == ["", ""], said())
        picture("discover")
        picture("discover-all")
        n = len(svc["posts"])
        tap("Apps of user1/sensus-apps")
        wait(0.8)
        t = texts(plane)
        check("a touch on a repository lists its apps, and adds nothing", {"Weather", "Radio", "Bare", "2 apps", "Plays <b>radio</b>."} <= set(t) and any(x.startswith("The weather where") for x in t) and "" not in t and t.count("not for your IHU") == 2 and
              [p for p in svc["posts"][n:] if "repo" in p] == [] and svc["gets"][-1] == "/api/discover/apps?full=user1%2Fsensus-apps", (t, svc.get("gets")))
        picture("discover-open")
        tap("Apps of user1/sensus-apps")
        wait(0.5)
        check("another touch closes it again", "Radio" not in texts(plane), texts(plane))
        tap("Not added")
        check("and they can be left out again", not there("Added"))
        rows = named("discoverList")

        # ---- searching
        def search(words):
            tap("Search")
            check("Search opens the keyboard with what is searched for", there("Space") and not there("SHIFT"))
            tap("CLEAR")
            for c in words:
                tap("Space" if c == " " else c)

        search("4 weather")
        check("while typing it says how many fit", "1 repository matches." in texts(plane), texts(plane))
        picture("discover-keyboard")
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, lowest("Search"))
        wait(0.3)
        check("the search looks for every word, in names, addresses and apps", [x["full"] for x in shown()] == ["user4/sensus-apps"] and "4 weather" in texts(plane), shown())
        picture("discover-found")
        search("2 user2")
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, lowest("Search"))
        wait(0.3)
        check("one that fits, but is added, is told of", "only matches repositories that you have added" in said()[0] and there("Show added"), said())
        tap("Show added")
        check("and can be shown", [x["full"] for x in shown()] == ["user2/sensus-apps"], shown())
        search("zzz")
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, lowest("Search"))
        wait(0.3)
        check("nothing that fits is said in words", said()[0].startswith('Nothing matches "zzz"') and not there("Show added"), said())
        picture("discover-nothing")
        search("abc")
        tap("Cancel")
        check("Cancel leaves the search as it was", "zzz" in texts(plane))
        tap("Clear search")
        check("the cross empties the search", len(shown()) == 12, shown())
        tap("Not added")
        check("letters with accents are found without them", [x["full"] for x in accents()] == ["user5/sensus-apps"])
        rows.setProperty("contentY", 300)
        kept = rows.property("contentY")
        n = len(svc["posts"])
        add_first()
        t = texts(plane)
        check("Add asks first, with the warning", "Add this repository?" in t and any("full access to the head unit" in x for x in t) and svc["posts"][n:] == [], (t, svc["posts"][n:]))
        picture("discover-ask")
        tap("Yes")
        wait(2)
        new = [p for p in svc["posts"][n:] if "repo" in p or "refresh" in p]
        check("a yes adds it, reads it once, and stays on the page", len(new) == 2 and new[0].startswith("/api/repo/add?url=") and "%2F" in new[0] and new[1] == "/api/refresh" and named("discoverList"), new)
        check("what was just added stays, and says so", there("Added"))
        check("and the list stays where it was", rows.property("contentY") == kept, (rows.property("contentY"), kept))
        check("without the tick it keeps asking", not [p for p in svc["posts"] if "/api/ask" in p])
        add_first()
        tap("Don't show again")
        tap("Cancel")
        add_first()
        check("Cancel does not count, and the box starts empty", not named("neverBox").property("on") and not [p for p in svc["posts"] if "/api/ask" in p])
        tap("Don't show again")
        check("the box can be ticked", named("neverBox").property("on"))
        picture("discover-never")
        tap("Yes")
        wait(2)
        n = len(svc["posts"])
        check("a yes with the tick adds it and keeps the choice", "/api/ask?what=add&on=0" in svc["posts"], svc["posts"])
        add_first()
        wait(0.5)
        check("after that Add adds at once", not there("Yes") and [p for p in svc["posts"][n:] if "repo/add" in p], svc["posts"][n:])
        svc["full"] = True
        add_first()
        wait(1)
        check("why one could not be added is said on this page", said()[1] == "The repository list is full.", said())
        svc["full"] = False
        svc["finds"] = dict(quiet, error="The search is busy right now. Try again in a few minutes.")
        tap("Search again")
        wait(1)
        check("a search that failed says why, and can be tried again", "/api/discover?again=1" in svc["posts"] and "busy" in said()[1] and there("Try again"), (said(), svc["posts"][-3:]))
        picture("discover-error")
        tap("Close")
        tap_item("settingsIcon")
        tap("Ask before adding repositories")
        wait(0.5)
        check("the settings have a switch to be asked again", svc["ask"] and there("Ask before adding repositories"))
        tap("Close")
        tap("Discover")
        wait(0.5)
        svc["finds"] = quiet
        tap("Try again")
        wait(1)
        check("nothing found is something else", said() == ["No repositories were found.", ""], said())
        for k, v in (("safeX", 8), ("safeY", 320), ("safeWidth", 748), ("safeHeight", 576), ("touchY", 499)):
            plane.setProperty(k, v)
        svc["finds"] = dict(quiet, checked=12, total=12, found=many)
        tap("Search again")
        wait(1)
        check("home screen: the page fits", 499 < button("Close")[1].y() < first_add().y() < 880, first_add())
        check("home screen: the search is beside the title", abs(button("Search")[1].y() - button("Close")[1].y()) < 3 and button("All")[1].x() < button("Search again")[0], (button("Search"), button("All")))
        picture("small-discover")
        tap("Close")
        ys = [button(b)[1] for b in ("Discover", "Add repository", "Install from USB", "Refresh")]
        check("home screen: the ways to get apps are one row", len({p.y() for p in ys}) == 1 and ys[0].x() < ys[1].x() < ys[2].x() < ys[3].x() < 756 and
              button("Edit")[1].y() < button("Full screen")[1].y() - 40, ys)
        picture("small-repos-new")
        for k in ("safeX", "safeY", "safeWidth", "safeHeight", "touchY"):
            plane.setProperty(k, 0)
        wait(0.5)

    # ---- searching the apps, and the same app in several repositories
    def variant(v):
        return v.toVariant() if hasattr(v, "toVariant") else v

    def listed():
        """the names of all apps in the list, also of those further down, in its order"""
        todo = [plane]
        while todo:
            i = todo.pop()
            if i.property("supportedOnly") is not None:
                return [o["app"]["name"] for o in variant(i.property("shown"))]
            todo += i.childItems()

    def app_checks():
        def app(repo, n, name, code, state="available", **more):
            return dict({"repo": repo, "id": "0x%08X" % n, "size": 5000, "versionCode": code, "state": state, "name": name, "version": "%d.0" % code, "summary": "What it does", "author": "",
                         "installedVersion": "", "conflict": "", "supported": True, "madeFor": True, "ihu": "", "icon": "", "versions": []}, **more)

        def repo(i, label, name):
            return {"index": i, "on": True, "apps": 2, "loaded": True, "url": "https://%s" % label, "label": label, "name": name, "branch": "main", "defaultBranch": "main",
                    "noBranches": False, "branches": ["main"], "error": ""}

        def have(n, name, code, label):
            return {"id": "0x%08X" % n, "name": name, "version": "%d.0" % code, "versionCode": code, "icon": "", "repo": "https://%s" % label, "repoLabel": label, "previous": None}

        def rows():
            """the names of the apps on the screen, from the top down"""
            todo, out = [store], []
            while todo:
                i = todo.pop()
                todo += [c for c in i.childItems() if c.isVisible()]
                if i.property("app") is not None and i.property("conflict") is not None:
                    v = i.property("app")
                    v = v.toVariant() if hasattr(v, "toVariant") else v
                    out.append((i.mapToScene(QPointF(0, 0)).y(), v["name"], v["repo"], v["state"]))
            return [x[1:] for x in sorted(out)]

        def installs():
            return [p for p in svc["posts"] if p.startswith(("/api/install?", "/api/queue?"))]

        def done():
            wait(2)
            [c for c in store.childItems() if c.property("selfUpdate") is not None][0].setProperty("visible", False)

        svc["repos"] = [repo(0, "ann/apps", "Ann's apps"), repo(1, "bob/apps", "Bob's apps"), repo(2, "eve/apps", "Eve's apps")]
        svc.update(installed=[], newest=True)             # and no update of Homebrew: it has an Update button too
        svc["apps"] = [app(0, 1, "Weather", 2), app(0, 2, "Compass", 1), app(1, 1, "weather", 5, author="Zoe Zimmer"), app(1, 0xABC3, "Radio", 1, author="J\u00fcrgen"), app(2, 2, "Speedometer", 1), app(2, 1, "Weather", 9, supported=False)]
        wait(2)
        tap("Apps")
        check("an app that several repositories have is listed once, other apps with the same ID apart", [r[0] for r in rows()] == ["weather", "Compass", "Radio", "Speedometer"], rows())
        check("the newest that this unit can use stands for it", rows()[0][1] == 1, rows())
        check("it says how many repositories have it", "3 repositories" in texts(plane) and len([t for t in labels(plane) if t.startswith("Repositories of")]) == 1, texts(plane))
        picture("apps-several")

        # ---- searching
        def search(words):
            tap("Search")
            tap("CLEAR")
            for c in words:
                tap("Space" if c == " " else c)
            QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, lowest("Search"))
            wait(0.3)

        tap("Search")
        tap("r")
        check("while typing it says how many match", any(t.endswith("apps match.") or t.endswith("app matches.") for t in texts(plane)), texts(plane))
        tap("Cancel")
        search("radio")
        check("apps can be searched for", [r[0] for r in rows()] == ["Radio"], rows())
        picture("apps-search")
        tap("Clear search")
        for words, what, want in (("eve", "the owner of a repository", ["weather", "Speedometer"]), ("bob s apps", "the name of a repository", ["weather", "Radio"]),
                                  ("jurgen", "the author", ["Radio"]), ("zimmer", "the author in any of its repositories", ["weather"]), ("0x0000abc3", "the package ID", ["Radio"]),
                                  ("0xabc3", "the package ID without its zeros", ["Radio"]), ("abc3", "the package ID without 0x", ["Radio"]), ("radio x", "nothing by a letter that is in every ID", [])):
            search(words)
            check("apps can be searched by " + what if want else "it finds " + what, [r[0] for r in rows()] == want, (words, rows()))
            tap("Clear search")
        search("zzz")
        check("nothing that matches is said in words", rows() == [] and any(t.startswith('Nothing matches "zzz"') for t in texts(plane)), texts(plane))
        picture("apps-nothing")
        tap("Clear search")
        check("the cross brings all of them back", len(rows()) == 4, rows())

        # ---- the filter: at first only what can be installed on this unit
        before = svc["apps"]
        svc["apps"] = [app(0, 20, "Old radar", 1, supported=False, madeFor=False, ihu="3.0", author="Ann"), app(0, 21, "Kept", 2, "update", supported=False, madeFor=False, ihu="3.0"),
                                app(1, 22, "An app with a name that is much too long for the card it is on", 1, author="Somebody with a rather long name as well", version="10.20.30-beta-with-a-long-tail", ihu="3.0, 3.1, 3.2", summary="A summary that goes on for longer than the two lines there are, so that its end has to be cut off somewhere around here, and not run into the button")] + before
        wait(2)
        names = listed()
        check("an app that is not for this IHU is left out at first", "Old radar" not in names and "Radio" in names, names)
        check("but not one that is installed", "Kept" in names, names)
        check("the card says who made the app, and its version", {"Zoe Zimmer", "5.0"} <= set(texts(plane)), texts(plane))
        picture("apps-cards")

        # ---- the card says little, unless the settings ask for more
        check("a card says neither the size nor an IHU version that is this car's", not [x for x in texts(plane) if "kB" in x or "MB" in x or "IHU 3.0, 3.1" in x], texts(plane))
        check("a card cannot be opened as long as the settings do not ask for it", not [x for x in labels(plane) if x.startswith("Details of")])
        svc["details"] = True
        svc["apps"][2].update(url="https://x.example/packages/long-name-of-a-package-1.0.zip", sha256="ab" * 32, folder="", versions=[{"version": "0.9", "versionCode": 9, "size": 1, "supported": True}], summary="A summary that goes on for longer than the two lines there are, so that its end has to be cut off, and can only be read where the card is opened. This is its very end.")
        wait(2)
        name = svc["apps"][2]["name"]
        opened = lambda: [x for x in texts(plane) if x == "SHA-256 of the package"]
        check("with details on, every card can be opened", there("Details of " + name) and not opened(), labels(plane))
        tap("Details of " + name)
        wait(0.6)
        t = texts(plane)
        check("an open card says all there is to know", {"Download size", "Made for", "App ID", "Repository", "Older versions", "0.9", "ab" * 32, "https://x.example/packages/long-name-of-a-package-1.0.zip", "No"} <= set(t) and
              any(x.endswith("This is its very end.") for x in t), t)
        check("what is not known is left out", "Folder on the unit" not in t, t)
        picture("apps-details")
        tap("Details of " + name)
        wait(0.6)
        tap("Details of weather")
        wait(0.6)
        tap("Details of " + name)
        wait(0.6)
        check("one card is open at a time", len(opened()) == 1 and "ab" * 32 in texts(plane), texts(plane))
        tap("Details of " + name)
        wait(0.6)
        check("a second tap closes it", not opened(), texts(plane))
        svc["installed"] = [have(0xABC3, "Radio", 1, "bob/apps")]
        svc["installed"][0]["folder"] = "\\HDD3\\Qt\\0x0000ABC3"
        wait(2)
        tap("Installed")
        tap("Details of Radio")
        wait(0.6)
        t = texts(plane)
        check("so it is on the Installed tab, with the folder", {"Installed version", "\\HDD3\\Qt\\0x0000ABC3", "J\u00fcrgen"} <= set(t), t)
        picture("installed-details")
        svc.update(details=False, installed=[])
        wait(2)
        check("switched off, an open card closes", not opened() and not [x for x in labels(plane) if x.startswith("Details of")], texts(plane))
        tap("Apps")
        tap("Search")
        for c in "radar":
            tap(c)
        check("while typing it says that one more is hidden", "Nothing matches so far. 1 app not supported on this IHU is hidden." in texts(plane), texts(plane))
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, lowest("Search"))
        wait(0.3)
        check("a search that finds only such an app says how to see it", rows() == [] and any(t.startswith('No supported app matches "radar". 1 app is hidden') for t in texts(plane)), texts(plane))
        picture("apps-hidden")
        tap("Supported apps only")
        check("a tap on the filter shows it, greyed out", [r[0] for r in rows()] == ["Old radar"] and there("Not supported"), rows())
        tap("Clear search")
        picture("apps-all")
        check("then all of them are listed: what cannot be used here after the others, what is installed last", listed()[-2:] == ["Old radar", "Kept"] and len(listed()) == 7, listed())
        tap("Supported apps only")
        check("and another tap hides it again", "Old radar" not in listed(), listed())
        svc["installed"] = [have(30, "Has it", 1, "ann/apps"), have(31, "Newer", 1, "ann/apps")]
        svc["apps"] = [app(0, 30, "Has it", 1, "installed"), app(0, 32, "One", 1), app(1, 31, "Newer", 2, "update"), app(1, 33, "Two", 1)]
        wait(2)
        check("updates come first, installed apps last", listed() == ["Newer", "One", "Two", "Has it"] and [r[0] for r in rows()] == listed(), (listed(), rows()))
        picture("apps-order")
        svc["installed"], svc["apps"] = [], before
        wait(2)

        # ---- which repository
        tap("Repositories of weather")
        check("the chip lists the repositories, with the version each has", there("ann/apps  (2.0)") and there("bob/apps  (5.0)") and there("eve/apps  (not for this IHU)"), labels(plane))
        tap("eve/apps  (not for this IHU)")
        check("one that is not for this IHU cannot be chosen", there("ann/apps  (2.0)") and not there("Yes"))
        tap("Cancel")
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, all_of("Install")[0])
        wait(0.3)
        check("Install asks which repository, and installs nothing yet", named("sourcePage") is not None and "weather is in 3 of your repositories. It gets its updates from the one you choose." in texts(plane) and not installs(), texts(plane))
        picture("source")
        tap("ann/apps  (2.0)")
        check("then comes the usual question", "Install Weather 2.0?" in texts(plane) and any("From: ann/apps" in t for t in texts(plane)), texts(plane))
        tap("Yes")
        check("and it comes from the chosen one", installs() == ["/api/queue?apps=0:0x00000001"], installs())
        done()

        # ---- different apps with one ID
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, all_of("Install")[1])
        wait(0.3)
        check("different apps with one ID: it says that only one of them can be there", any("different apps with the same ID" in t for t in texts(plane)) and there("Compass  (1.0)") and
              there("Speedometer  (1.0)") and "Which app?" in texts(plane), texts(plane))
        picture("source-mixed")
        tap("Cancel")
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, all_of("Install")[2])
        wait(0.3)
        check("an app that only one repository has is not asked about", named("sourcePage") is None and "Install Radio 1.0?" in texts(plane), texts(plane))
        tap("Cancel")

        # ---- installed: it stays with its repository
        svc["installed"] = [have(1, "Weather", 2, "ann/apps")]
        svc["apps"] = [app(0, 1, "Weather", 2, "installed"), app(1, 1, "Weather", 5, "update"), app(1, 3, "Radio", 1)]
        svc["ask-install"] = False
        wait(2)
        check("a higher number in another repository is no update", ("Weather", 0, "installed") in rows() and not there("Update") and there("Installed") and "From ann/apps" in texts(plane), (rows(), texts(plane)))
        picture("apps-from")
        n = len(installs())
        tap("Repositories of Weather")
        check("the list shows where it came from", "Weather 2.0 is installed from ann/apps, and gets its updates from there." in texts(plane), texts(plane))
        picture("source-installed")
        tap("bob/apps  (5.0)")
        check("going to another repository always asks, also with that switched off", "Get Weather from another repository?" in texts(plane) and named("neverBox") is None and len(installs()) == n, texts(plane))
        picture("source-move")
        tap("Yes")
        check("and is done after a yes", installs()[n:] == ["/api/queue?apps=1:0x00000001"], installs())
        done()
        svc["apps"] = [app(0, 1, "Weather", 3, "update"), app(1, 1, "Weather", 5, "update")]
        wait(2)
        n = len(installs())
        tap("Update")
        check("an update from its own repository needs no choice", installs()[n:] == ["/api/queue?apps=0:0x00000001"], (installs(), texts(plane)))
        done()
        svc["repos"] = svc["repos"][1:]
        for i, r in enumerate(svc["repos"]):
            r["index"] = i
        svc["apps"] = [app(0, 1, "Weather", 5, "update")]
        wait(2)
        n = len(installs())
        tap("Update")
        check("where its own repository is gone, another one still has to be agreed to", "Get Weather from another repository?" in texts(plane) and len(installs()) == n, texts(plane))
        tap("Cancel")

        # ---- the place on the home screen
        svc["repos"] = [repo(0, "ann/apps", "Ann's apps"), repo(1, "bob/apps", "Bob's apps"), repo(2, "eve/apps", "Eve's apps")]
        svc["installed"], svc["ask-install"] = [], True
        svc["apps"] = [app(r, 1, "Weather", r + 1) for r in range(3)] + [app(0, 10 + i, "App %d" % i, 1) for i in range(4)]
        for k, v in (("safeX", 8), ("safeY", 320), ("safeWidth", 748), ("safeHeight", 576), ("touchY", 499)):
            plane.setProperty(k, v)
        wait(2)
        p = all_of("Install")[0]
        p = all_of("Install")[0]
        check("home screen: the search and an app fit", 499 < button("Search")[1].y() < p.y() < button("Full screen")[1].y() - 40, p)
        picture("small-apps-several")
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, p)
        wait(0.3)
        check("home screen: the choice fits", 499 < button("ann/apps  (1.0)")[1].y() < button("Cancel")[1].y() < 880, button("Cancel"))
        picture("small-source")
        tap("Cancel")
        for k in ("safeX", "safeY", "safeWidth", "safeHeight", "touchY"):
            plane.setProperty(k, 0)
        svc.update(apps=None, repos=True, installed=True, newest=False)
        wait(2)

    # ---- several apps updated one after the other, in the banner
    def queue_checks():
        def app(repo, n, name, code, state="update", **more):
            return dict({"repo": repo, "id": "0x%08X" % n, "size": 5000, "versionCode": code, "state": state, "name": name, "version": "%d.0" % code, "summary": "What it does", "author": "",
                         "installedVersion": "", "conflict": "", "supported": True, "madeFor": True, "ihu": "", "icon": "", "versions": []}, **more)

        def have(n, name, label):
            return {"id": "0x%08X" % n, "name": name, "version": "1.0", "versionCode": 1, "icon": "", "repo": "https://%s" % label, "repoLabel": label, "previous": None}

        def entry(n, name, state, **more):
            return dict({"id": "0x%08X" % n, "repo": 0, "state": state, "live": True, "update": True, "name": name, "error": ""}, **more)
        at = lambda y: [t for t in texts(plane) if t.startswith(y)]
        dialog = [c for c in store.childItems() if c.property("selfUpdate") is not None][0]
        queued = lambda: [p for p in svc["posts"] if p.startswith("/api/queue")]
        svc["queue-kind"] = True
        svc.update(newest=True)
        svc["repos"] = [{"index": i, "on": True, "apps": 9, "loaded": True, "url": "https://%s" % l, "label": l, "name": l, "branch": "main", "defaultBranch": "main", "noBranches": False, "branches": ["main"], "error": ""}
                        for i, l in enumerate(("ann/apps", "bob/apps"))]
        svc["installed"] = [have(1, "Weather", "ann/apps")]
        others = [app(0, 20 + i, "App %02d" % i, 1, "available") for i in range(14)]
        svc["apps"] = [app(0, 1, "Weather", 2)] + others
        tap("Apps")
        wait(2)
        check("one update: only its own button", there("Update") and not there("Update all"), labels(plane))
        svc["installed"] = [have(1, "Weather", "ann/apps"), have(2, "Radio <b>", "ann/apps"), have(3, "Foreign", "ann/apps"), have(4, "Moved", "gone/apps"), have(5, "Trip", "ann/apps")]
        svc["apps"] = [app(0, 1, "Weather", 2), app(0, 2, "Radio <b>", 2), app(0, 3, "Foreign", 2, madeFor=False), app(0, 4, "Moved", 2), app(0, 5, "Trip", 2)] + others
        wait(2)
        check("several: a card with their names, but not those that have a question of their own", there("Update all") and {"3 of 5 updates can go in together", "Weather, Radio <b>, Trip"} <= set(texts(plane)), texts(plane))
        save = svc["apps"]
        svc["apps"] = [a for a in save if a["name"] not in ("Foreign", "Moved")]
        wait(2)
        check("and otherwise simply how many there are", "3 apps have an update" in texts(plane), texts(plane))
        picture("updates")
        svc["apps"] = save
        wait(2)
        tap("Repositories")
        check("not on the Repositories tab", not there("Update all"))
        tap("Installed")
        check("but on the Installed tab", there("Update all"))
        tap("Apps")
        tap("Update all")
        check("it asks first, and names them", "Update 3 apps?" in texts(plane) and at("Weather, Radio <b>, Trip") and not queued(), texts(plane))
        picture("updates-ask")
        svc["queue"] = [entry(1, "Weather", "running"), entry(2, "Radio <b>", "waiting"), entry(5, "Trip", "waiting")]
        svc.update({"phase": "downloading", "job-app": "Weather", "job-done": 3000000, "job-total": 4000000})
        tap("Yes")
        wait(1.5)
        check("then all of them are asked for at once", queued() == ["/api/queue?apps=0:0x00000001,0:0x00000002,0:0x00000005"], queued())
        t = texts(plane)
        check("the banner says which one it is at", {"Updating Weather", "Downloading  2.9 MB of 3.8 MB", "1 of 3"} <= set(t) and not dialog.isVisible() and not there("Update all"), t)
        check("the list says which are on their way", there("Updating") and there("Waiting"), labels(plane))
        picture("updating")

        # ---- the app can be used meanwhile
        tap("Settings") if there("Settings") else tap_item("settingsIcon")
        check("the settings open while it goes on", named("settingsList") is not None)
        tap("Close")
        lists = []

        def find(i):
            if i.property("rowX") is not None and i.property("rows") is not None and i.isVisible():
                lists.append(i)
            for c in i.childItems():
                find(c)
        find(plane)
        rows = lists[0]
        rows.setProperty("contentY", rows.property("originY") + 900)
        wait(0.4)
        def reading():
            """the first app that is seen whole, and where it is"""
            top = rows.mapToScene(QPointF(0, 0)).y()
            return min(x for x in ((c.mapToScene(QPointF(0, 0)).y(), variant(c.property("app"))["name"]) for c in rows.property("contentItem").childItems()
                                   if c.isVisible() and c.property("app") is not None) if x[0] >= top)
        y = reading()
        svc["queue"][0]["state"], svc["queue"][1]["state"] = "done", "running"
        svc["job-app"] = "Radio <b>"
        order = listed()
        svc["apps"] = [app(0, 1, "Weather", 2, "installed")] + svc["apps"][1:]
        wait(1.5)
        check("the list stays where it is when an app is done", reading()[1] == y[1] and abs(reading()[0] - y[0]) < 2 and rows.property("contentY") - rows.property("originY") > 500 and "2 of 3" in texts(plane), (y, reading()))
        check("and no app changes its place while others are on their way: a tap must not hit another one", listed() == order and order[0] == "Weather", listed())
        n = len(queued())
        spots = [p for p in all_of("Install") if 430 < p.y() < 780][:3]
        for p in spots:
            QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, p)
            wait(0.15)
        wait(0.8)
        check("others can be added with a tap each, without a question", len(spots) > 1 and len(set(queued()[n:])) == len(spots) and all(q.startswith("/api/queue?apps=0:0x000000") for q in queued()[n:]) and not there("Yes") and not dialog.isVisible(), queued())
        store.setProperty("tab", "installed")             # an app's button, which may be out of sight, says "Installed" too
        wait(0.3)
        n = len(svc["posts"])
        tap("Uninstall")
        check("but nothing is removed meanwhile", not there("Yes") and len(svc["posts"]) == n, texts(plane))
        tap("Apps")
        tap("Leave the rest")
        check("the cross leaves those that still wait", svc["posts"][-1] == "/api/queue/stop", svc["posts"][-2:])
        svc["queue"][2]["state"] = "skipped"
        svc["queue"][1].update(state="failed", error="Cannot reach ann (timeout).")
        svc["until"] = 0
        wait(1.5)
        t = texts(plane)
        check("at the end it says what went wrong", {"1 of 3 apps updated", "Radio <b>: Cannot reach ann (timeout).\n1 app was not started."} <= set(t) and not dialog.isVisible(), t)
        picture("updates-failed")
        wait(9)
        check("and that stays until it is closed", "1 of 3 apps updated" in texts(plane))
        tap("Close")
        wait(0.5)
        check("then it is gone", named("jobBanner") is None, texts(plane))
        check("and the app that is done has moved to the end, below those that can be installed", listed()[-1] == "Weather" and len(listed()) == 19, listed())

        # ---- one app, and all well
        svc["queue"] = [entry(2, "Radio <b>", "running")]
        svc.update({"phase": "handing over", "job-app": "Radio <b>", "job-done": 0, "job-total": 0})
        store.setProperty("tab", "installed")
        store.setProperty("tab", "apps")
        wait(0.5)
        rows.setProperty("contentY", rows.property("originY"))
        wait(0.3)
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, all_of("Update")[0])
        wait(1.5)
        t = texts(plane)
        check("one update goes in the banner too, without a count", {"Updating Radio <b>", "The unit is installing it"} <= set(t) and not [x for x in t if " of " in x] and not there("Leave the rest"), t)
        svc["queue"][0].update(state="done")
        svc["until"] = 0
        wait(1.5)
        check("then it says that it is ready", {"Radio <b> is updated", "Ready to use."} <= set(texts(plane)), texts(plane))
        picture("updates-done")
        wait(8)
        check("which goes by itself", named("jobBanner") is None, texts(plane))

        # ---- several installed with a tap each: what is seen on the apps themselves
        def rings():
            todo, out = [plane], []
            while todo:
                i = todo.pop()
                todo += [c for c in i.childItems() if c.isVisible()]
                if i.property("turning") is not None and i.property("step") is not None:
                    out.append((i.mapToScene(QPointF(0, 0)).y(), i.property("label"), i.property("step"), [t for t in texts(i)]))
            return [x[1:] for x in sorted(out)]
        save = svc["apps"], svc["installed"], svc["queue"]
        svc["apps"], svc["installed"], svc["queue"] = others[:6], [], []
        store.setProperty("trusted", {})
        wait(7)
        order = listed()
        spots = all_of("Install")[:3]
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, spots[0])
        wait(0.3)
        check("the first app from a repository comes with the warning", any("Install only from sources you trust" in t for t in texts(plane)) and any("a tap is enough" in t for t in texts(plane)), texts(plane))
        picture("tap-first")
        svc["queue"] = [entry(20, "App 00", "running", update=False)]
        svc.update({"phase": "starting", "job-app": "App 00", "job-done": 0, "job-total": 0})
        tap("Yes")
        wait(0.7)
        check("a start without a size only runs round", rings() == [("Installing", 0, [])], rings())
        picture("tap-start")
        now = all_of("Install")
        check("the buttons of the others have not moved", now[:2] == spots[1:], (spots, now))
        for n, p in ((21, spots[1]), (22, spots[2])):
            QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, p)
            svc["queue"].append(entry(n, "App %02d" % (n - 20), "waiting", update=False))
            wait(0.1)
        svc.update({"phase": "downloading", "job-done": 420000, "job-total": 1000000})
        wait(1.6)
        check("the next ones wait, without a question", queued()[-2:] == ["/api/queue?apps=0:0x00000015", "/api/queue?apps=0:0x00000016"] and not there("Yes") and [r[0] for r in rings()] == ["Installing", "Waiting", "Waiting"], (queued()[-3:], rings()))
        check("the ring shows how much is downloaded", rings()[0][1:] == (26, ["42%"]), rings())
        picture("tap-several")
        svc["queue"][0]["state"], svc["queue"][1]["state"] = "done", "running"
        svc["apps"] = [app(0, 20, "App 00", 1, "installed")] + others[1:6]
        svc.update({"job-app": "App 01", "job-done": 990000})
        wait(1.6)
        check("one that is done has its tick, in its place", listed() == order and [r[0] for r in rings()] == ["Installing", "Waiting"], (listed(), rings()))
        picture("tap-next")
        svc["queue"][1]["state"] = svc["queue"][2]["state"] = "done"
        svc["apps"] = [app(0, 20 + i, "App %02d" % i, 1, "installed") for i in range(3)] + others[3:6]
        svc["until"] = 0
        wait(1.6)
        check("at the end it says so, and they are still in their place", "3 apps installed" in texts(plane) and listed() == order and not rings(), (texts(plane), listed()))
        wait(7)
        check("a while later they are at the end of the list", listed() == order[3:] + order[:3], listed())
        svc["apps"], svc["installed"], svc["queue"] = save
        store.setProperty("outcome", None)
        wait(2)

        # ---- the place on the home screen
        for k, v in (("safeX", 8), ("safeY", 320), ("safeWidth", 748), ("safeHeight", 576), ("touchY", 499)):
            plane.setProperty(k, v)
        wait(2)
        check("home screen: the card and an app fit", 499 < button("Update all")[1].y() < all_of("Update")[0].y() < button("Full screen")[1].y() - 40, (all_of("Update"), button("Update all")))
        picture("small-updates")
        svc["queue"] = [entry(2, "Radio <b>", "running"), entry(5, "Trip", "waiting")]
        svc.update({"phase": "unpacking", "job-app": "Radio <b>"})
        tap("Update all")
        check("home screen: the question fits", 340 < button("Yes")[1].y() < 880 and button("Yes")[1].y() > 499, button("Yes"))
        tap("Yes")
        wait(1.2)
        check("home screen: it is one line", any(x.startswith("Updating Radio <b>  |  Unpacking") for x in texts(plane)) and there("Leave the rest") and 499 < button("Leave the rest")[1].y(), texts(plane))
        picture("small-updating")
        svc.update(until=0)
        for q in svc["queue"]:
            q["state"] = "done"
        wait(1.5)
        check("home screen: and so is the end", "2 apps updated. Ready to use." in texts(plane), texts(plane))
        picture("small-updated")
        store.setProperty("outcome", None)
        for k in ("safeX", "safeY", "safeWidth", "safeHeight", "touchY"):
            plane.setProperty(k, 0)
        for k in ("queue-kind", "job-app", "phase", "job-done", "job-total", "queue"):
            svc.pop(k, None)
        svc.update(apps=None, repos=True, installed=True, newest=False, kind="refresh", until=0)
        wait(2)

    # ---- the info page, the logs, the keyboard, swiping, pictures
    def info_checks():
        check("the header shows no details by itself", not [t for t in texts(plane) if "3.2" in t or "MB" in t], texts(plane))
        icon = named("infoIcon")
        p = icon.mapToScene(QPointF(icon.width() / 2, icon.height() / 2))
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, QPoint(int(p.x()), int(p.y())))
        wait(0.3)
        seen = texts(plane)
        check("the info icon shows the IHU, the board, the version and the free storage", {"3.2", "revision 5, structure 0x00010000", "1", "1 MB"} <= set(seen) and
              not any("Override" in x or "Updates from" in x for x in seen), seen)
        picture("info")
        tap("Close")
        tap_item("settingsIcon")
        seen = texts(plane)
        check("the gear beside it opens the settings", "Settings" in seen and "Updates from: Releases" in seen and there("Override IHU checks") and there("Ask before adding repositories") and
              "Change IHU" not in seen and "About this unit" not in seen, seen)
        picture("settings")
        svc["can"] = "3.1, 3.2"
        wait(2)
        check("the IHU can only be changed where the hardware leaves it open", "Change IHU" in texts(plane))
        picture("settings-ihu")
        svc["can"] = "3.2"

        def flip():
            tap("Override IHU checks")
            wait(0.3)
            return svc["any"]

        check("the switch for the IHU checks goes on and off", flip() is True and flip() is False, svc["posts"])
        flip()
        picture("override")

        # ---- the unit's notifications
        kinds = ["Show notifications", "Installs and updates", "Updates ready", "New apps", "New repositories"]
        shown = lambda: [k for k in kinds if there(k)]
        order = [t for t in texts(named("settingsPage")) if t in ("Updates", "Notifications", "Apps", "Repositories", "This car", "Storage")]
        check("the settings are in groups", order == ["Updates", "Notifications", "Apps", "Repositories", "This car", "Storage"], order)
        check("notifications have a switch for all, and one for each kind", shown() == kinds, shown())
        reach("New apps")
        picture("settings-notify")
        for name, what in zip(kinds[1:], ("updating", "ready", "apps", "repos")):
            tap(name)
            wait(0.4)
            tap(name)
            wait(0.4)
            check("the switch for " + name.lower() + " goes off and on", svc["posts"][-2:] == ["/api/notify?what=%s&on=%d" % (what, on) for on in (0, 1)], svc["posts"][-3:])
        flick = named("settingsList")
        flick.setProperty("contentY", 300)
        wait(0.3)
        bar = named("sliderTouch")
        spot = lambda step: bar.mapToScene(QPointF(bar.width() * (0.06 + 0.88 * step / 3), bar.height() / 2)).toPoint()
        line = bar.parentItem()
        check("the slider for the duration is there, and stands where it was left", bar.isVisible() and line.property("now") == 2 and "Long" in texts(line), texts(line))
        n = len(svc["posts"])
        QTest.mousePress(view, Qt.LeftButton, Qt.NoModifier, spot(2))
        for step in (1.6, 2.4, 2.7, 3):
            QTest.mouseMove(view, spot(step) + QPoint(0, 30))
            wait(0.1)
        check("it follows the finger, and says nothing to the service on the way", line.property("now") == 3 and "Extra long" in texts(line) and svc["posts"][n:] == [] and flick.property("contentY") == 300, (line.property("now"), svc["posts"][n:]))
        picture("settings-slider")
        QTest.mouseRelease(view, Qt.LeftButton, Qt.NoModifier, spot(3))
        wait(1)
        check("let go, the choice is kept", svc["posts"][n:] == ["/api/notify/duration?step=3"] and line.property("value") == 3 and line.property("now") == 3, (svc["posts"][n:], line.property("value")))
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, spot(0))
        wait(1)
        check("a touch on a step goes there", svc["posts"][-1] == "/api/notify/duration?step=0" and line.property("now") == 0, svc["posts"][-2:])
        tap("Show notifications")
        wait(0.6)
        check("with all of them off the kinds are gone", svc["posts"][-1] == "/api/notify?what=all&on=0" and shown() == kinds[:1], (svc["posts"][-2:], shown()))
        svc["notify"]["why"] = "The recovery stick switched them off."
        wait(2)
        check("when it was not the user, it says why", "Switched off to be safe. The recovery stick switched them off." in texts(plane), texts(plane))
        picture("settings-notify-off")
        tap("Show notifications")
        wait(0.6)
        check("and they come back", shown() == kinds, shown())
        reach("Show app details")
        x, p = button("Show app details")
        n = len(svc["posts"])
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, QPoint(200, p.y()))
        wait(0.6)
        check("a touch on the words of a line counts, too", svc["posts"][n:] == ["/api/details?on=1"], svc["posts"][n:])
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, QPoint(200, p.y()))
        wait(0.6)
        store.setProperty("notice", "The choice could not be saved.")
        wait(0.3)
        check("a choice that was not kept is said on the page itself", "The choice could not be saved." in texts(named("settingsPage")), texts(named("settingsPage"))[:4])
        picture("settings-trouble")
        store.setProperty("notice", "")
        place = plane.property("safeHeight")
        plane.setProperty("safeHeight", 200)
        wait(0.5)
        check("the small tile is not covered by it", named("settingsPage").opacity() == 0)
        plane.setProperty("safeHeight", place)
        wait(0.5)
        check("and the page is there again after it", named("settingsPage").opacity() == 1)
        # ---- updates without the screen
        blank = {"state": "off", "running": False, "step": "", "note": "", "off": "", "last": "", "stick": ""}
        about = lambda: [x for x in texts(plane) if x.startswith(("Updates apps and Homebrew", "The test did not", "On."))]
        check("updates in the background are off at first, and say that a test comes first", len(about()) == 1 and "A test run comes first" in about()[0], texts(plane))
        tap("Update in the background")
        wait(0.3)
        check("switching them on asks first, and says what happens", "Update in the background?" in texts(plane) and any("installs nothing" in x and "homebrew_recovery" in x for x in texts(plane)) and
              not [p for p in svc["posts"] if "background" in p], texts(plane))
        picture("background-ask")
        tap("Start test")
        wait(2)
        check("then the test begins", "/api/background?on=1" in svc["posts"])
        tap_item("settingsIcon")
        wait(0.3)
        silent = lambda: not any("est run" in x or "part 1" in x or "in the background" in x for x in texts(plane))
        check("the settings say that it is on, and nothing of the test's steps", about() == ["On. Updates begin after the car has been off and starts again."], about())
        tap("Close")
        svc["background"] = dict(blank, state="second")
        wait(2)
        check("the page says nothing while the test goes well", silent(), texts(plane))
        svc["background"] = dict(blank, state="second", step="Running for another minute")
        wait(2)
        check("nor while its second part runs", silent(), texts(plane))
        svc["background"] = dict(blank, state="second", note="No connection at the last start: no answer")
        tap_item("settingsIcon")
        wait(2)
        picture("background-settings")
        tap("Close")
        check("when the test did not get through, the page says so and why", any("did not get through" in x and "no answer" in x for x in texts(plane)), texts(plane))
        picture("background-failed")
        svc["background"] = dict(blank, state="on")
        wait(2)
        check("nothing of it is on the page while all is well", not any("Test run" in x or "in the background" in x for x in texts(plane)), texts(plane))
        svc["background"] = dict(blank, off="The unit was switched off, or something crashed, during this step: Updating Radio. To be safe nothing of Homebrew starts with the car any more.")
        wait(2)
        check("when a crash switched them off, the page says so and why", any(x.startswith("Updates in the background are off.") and "Updating Radio" in x for x in texts(plane)), texts(plane))
        picture("background-off")
        tap("OK")
        check("until it was read", "/api/background/seen" in svc["posts"])
        svc["background"] = dict(blank)
        wait(2)
        tap("Install")
        seen = texts(plane)
        check("with it on, an app for another IHU can be chosen, with a warning", any("not made for your IHU 3.2" in t for t in seen), seen)
        check("a warning about the IHU cannot be switched off", named("neverBox") is None)
        picture("warning")
        tap("Cancel")

        # ---- asking before an app is installed
        svc["any"] = False
        wait(2)
        box = [c for c in store.childItems() if c.property("selfUpdate") is not None][0]
        tap("Install")
        tap("Don't show again")
        picture("install-never")
        n = len(svc["posts"])
        tap("Yes")
        wait(2)
        check("Don't show again counts for installing too", "/api/ask?what=install&on=0" in svc["posts"][n:] and not svc["ask-install"] and svc.get("ask", True), svc["posts"][n:])
        box.setProperty("visible", False)
        n = len(svc["posts"])
        tap("Install")
        check("after that Install installs at once, without a dialog", not there("Yes") and [p for p in svc["posts"][n:] if p.startswith("/api/queue?")] and not box.isVisible(), svc["posts"][n:])
        wait(2)
        box.setProperty("visible", False)
        for state, more, why in (("conflict", False, "replaces another app"), ("available", True, "is not made for the IHU")):
            svc.update(state=state, any=more)
            wait(2)
            n = len(svc["posts"])
            tap("Install")
            check("one that %s asks all the same" % why, there("Cancel") and named("neverBox") is None and not [p for p in svc["posts"][n:] if "install" in p], svc["posts"][n:])
            tap("Cancel")
        svc.update(any=False)
        tap_item("settingsIcon")
        tap("Ask before installing apps")
        wait(0.5)
        check("the settings have a switch for it", svc["ask-install"] and svc.get("ask", True))
        def below():                                    # there are more lines than fit
            f = named("settingsList")
            f.setProperty("contentY", max(0, f.property("contentHeight") - f.height()))
            wait(0.2)

        below()
        n = len(svc["posts"])
        tap("Clear")
        check("clearing the cache asks first, and says what stays", "Clear cache and logs?" in texts(plane) and any("logs of homebrew apps on the unit are deleted for good" in t for t in texts(plane)) and any("Your repositories, installed apps and settings stay." in t for t in texts(plane)) and svc["posts"][n:] == [], texts(plane))
        picture("clear-cache")
        tap("Clear")
        wait(0.5)
        check("then it clears it, and reads everything again", [p for p in svc["posts"][n:] if "cache" in p or "refresh" in p] == ["/api/cache/clear", "/api/refresh"], svc["posts"][n:])
        wait(2)
        tap_item("settingsIcon")
        below()
        picture("settings-cache")
        tap("30 days")
        check("how long logs are kept is chosen from a list, with the choice marked", named("logDaysPage") is not None and there("After 1 day") and there("After 30 days") and there("Never"), texts(plane))
        picture("log-days")
        n = len(svc["posts"])
        tap("After 7 days")
        wait(2)
        check("and the choice is kept", svc["posts"][n:] == ["/api/logs/keep?days=7"] and named("logDaysPage") is None, svc["posts"][n:])
        tap_item("settingsIcon")
        below()
        check("the settings show it", there("7 days"), texts(plane))
        tap("7 days")
        tap("Never")
        wait(2)
        tap_item("settingsIcon")
        check("never is a choice too", there("Never") and svc["log-days"] == 0, texts(plane))
        tap("Close")
        tap("Install")
        check("and then it asks again", there("Yes"))
        tap("Cancel")

        # ---- the buttons
        def info():
            i = named("infoIcon")
            p = i.mapToScene(QPointF(i.width() / 2, i.height() / 2))
            QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, QPoint(int(p.x()), int(p.y())))
            wait(0.3)

        diag = [c for c in store.childItems() if c.property("found") is not None and c.property("finding") is None][0]
        info()
        tap("Logs")
        check("the info page opens the log files", diag.isVisible() and not there("Override IHU checks"))
        tap("Save to USB")
        wait(0.3)
        check("without a USB stick it says so", named("logsSaid").property("text") == "No USB stick found.", named("logsSaid").property("text"))
        svc["stick"] = True
        tap("Save to USB")
        wait(0.3)
        check("with one the logs are saved", named("logsSaid").property("text") == "2 logs saved" and svc["posts"].count("/api/logs/save") == 2)
        picture("logs")
        diag.setProperty("visible", False)
        tap("Repositories")
        picture("repos")
        tap("Add repository")
        kb = [c for c in store.childItems() if c.property("editIndex") is not None][0]
        check("Add repository opens the keyboard", kb.isVisible() and kb.property("editIndex") == -1)
        kb.setProperty("visible", False)
        tap("Edit")
        check("Edit opens it with the address", kb.isVisible() and kb.property("editIndex") == 0 and kb.property("text") == "a/b")
        picture("keyboard")
        kb.setProperty("visible", False)

        # ---- swiping between the tabs
        def swipe(start, *moves, steps=20):
            """touches at a point, moves by each (dx, dy) in small steps, lets go"""
            p = QPointF(start)
            QTest.mousePress(view, Qt.LeftButton, Qt.NoModifier, p.toPoint())
            for dx, dy in moves:
                for _ in range(steps):
                    p += QPointF(dx / steps, dy / steps)
                    QTest.mouseMove(view, p.toPoint())
                    wait(0.01)
            QTest.mouseRelease(view, Qt.LeftButton, Qt.NoModifier, p.toPoint())
            wait(0.35)
            return store.property("tab")

        svc["many"] = 14
        tap("Apps")
        wait(2)
        confirm = [c for c in store.childItems() if c.property("doing") is not None][0]
        mid = QPoint(300, 720)                              # on the list of every tab
        seen = [swipe(mid, (-250, 10)), swipe(mid, (-250, -10)), swipe(mid, (-250, 0)), swipe(mid, (250, 0)), swipe(mid, (250, 0)), swipe(mid, (250, 0))]
        check("swiping left and right goes through the tabs and stops at the ends", seen == ["installed", "repos", "repos", "installed", "apps", "apps"], seen)
        lists = [c for c in plane.findChildren(QQuickItem) if c.isVisible() and c.property("contentY") is not None and c.property("store") is not None]
        at = lists[0].property("contentY")
        seen = [swipe(mid, (60, -250)), swipe(mid, (-120, -200)), swipe(mid, (0, -60), (-300, 0))]
        check("scrolling, also at a slant or going sideways later, scrolls and keeps the tab", seen == ["apps"] * 3 and lists[0].property("contentY") > at + 200, (seen, at, lists[0].property("contentY")))
        at = lists[0].property("contentY")
        wait(3)                                       # until it has stopped gliding
        lists[0].setProperty("contentY", 0)
        seen = [swipe(mid, (-70, -300), steps=3), swipe(mid, (-250, -20), steps=3), swipe(mid, (250, 20), steps=3)]
        check("a fast scroll stays a scroll, and a fast swipe a swipe", seen == ["apps", "installed", "apps"], seen)
        seen = [swipe(mid, (-60, 0)), swipe(mid, (-250, 0), (220, 0))]
        check("a short swipe, or one taken back, changes nothing", seen == ["apps"] * 2, seen)
        svc["many"] = 1
        wait(2)
        p = button("Install")[1]
        seen = swipe(p, (-60, 0)), confirm.isVisible(), swipe(p, (-250, 0)), confirm.isVisible()
        check("a swipe that begins on a button does not press it", seen == ("apps", False, "installed", False), seen)
        tap("Apps")
        swipe(p, (6, 4))
        check("a tap that slips a little still presses it", confirm.isVisible())
        tap("Cancel")
        tap("Repositories")
        wait(2)

        # ---- pictures, and the app that starts with the car
        def pictures():
            found, todo = [], [store]
            while todo:
                c = todo.pop()
                todo += c.childItems()
                if c.property("picture") is not None and c.isVisible() and c.width() > 0:
                    found.append(c.property("shown"))
            return found
        tap("Apps")
        wait(1)
        check("an app without a picture gets its letter", pictures() == [False], pictures())
        svc["icon"] = "/api/icon?id=0x1&v=1"
        wait(2.5)
        check("one with a picture shows it", pictures() == [True], pictures())
        picture("app-picture")
        tap("Installed")
        wait(1)
        check("in the Installed list too", pictures() == [True], pictures())
        before = len(svc["posts"])
        check("starting an app with the car is not offered", there("Uninstall") and not there("Start with car") and not there("Starts with car"), labels(plane))
        svc["auto"] = "0x1"
        wait(2)
        check("one that was chosen before can be seen", there("Starts with car"), labels(plane))
        picture("autostart")
        tap("Starts with car")
        wait(2)
        check("and the choice taken back", "/api/autostart?id=0" in svc["posts"][before:] and not there("Starts with car"), svc["posts"][before:])
        svc["icon"] = ""
        wait(2)
        tap("Repositories")

    def version_checks():
        # ---- older versions
        tap("Installed")
        check("without older versions there is nothing to choose", there("Uninstall") and not there("Versions"))
        svc["versions"] = [{"version": "0.%d" % i, "versionCode": i, "size": 1, "supported": i != 7} for i in (9, 8, 7)]
        svc["older"] = [{"version": "0.0.%d" % i, "versionCode": i, "size": 1, "supported": True} for i in (3, 2)]
        wait(2)
        tap("Versions")
        check("an installed app lists its versions", there("1  (installed)") and there("0.9") and there("0.8") and there("0.7  (not for this IHU)"))
        picture("versions")
        tap("0.7  (not for this IHU)")
        check("one that is not for this IHU cannot be chosen", there("0.8") and not there("Yes"))
        before = len(svc["posts"])
        tap("0.8")
        check("choosing one asks first", there("Yes") and svc["posts"][before:] == [])
        picture("version-ask")
        tap("Yes")
        check("and then asks the service for that version", "/api/install?repo=0&id=0x1&version=8" in svc["posts"][before:], svc["posts"][before:])
        wait(1.5)
        for c in store.childItems():
            if c.property("selfUpdate") is not None:
                c.setProperty("visible", False)
        named_info = [c for c in store.childItems() if c.property("lines") is not None][0]
        named_info.setProperty("visible", True)
        wait(0.3)                                       # the dialog places its buttons first
        picture("info-versions")
        tap("Versions")
        tap("0.0.2")
        before = len(svc["posts"])
        tap("Yes")
        check("Homebrew itself can go back too", "/api/selfupdate?version=2" in svc["posts"][before:], svc["posts"][before:])
        wait(1.5)
        for c in store.childItems():
            if c.property("selfUpdate") is not None:
                c.setProperty("visible", False)

        # ---- where Homebrew's own updates come from
        def open_settings():
            [c for c in store.childItems() if c.objectName() == "settingsPage"][0].setProperty("visible", True)
            wait(0.5)
        svc.update(newest=True, older=[])
        wait(2)
        open_settings()
        check("the settings say where updates come from", "Updates from: Releases" in texts(plane), texts(plane))
        picture("settings-channel")
        tap("Change")
        check("without betas there are only the releases", there("Releases") and "There are no betas right now." in texts(plane), texts(plane))
        tap("Cancel")
        svc["channels"] = ["carplay", "main"]
        wait(2)
        open_settings()
        tap("Change")
        check("the betas can be chosen", there("Releases") and there("carplay  (beta)") and there("main  (beta)"))
        picture("channel-list")
        svc.update(older=[{"version": "0.9-carplay", "versionCode": 9, "size": 1, "supported": True}], newestCode=9)
        before = len(svc["posts"])
        tap("carplay  (beta)")
        wait(2.5)
        check("choosing one reads it, and offers its newest build, also with a lower number", svc["posts"][before:before + 2] == ["/api/channel?name=carplay", "/api/refresh"] and
              "Install Homebrew 0.9-carplay?" in texts(plane) and there("Yes"), (svc["posts"][before:], texts(plane)))
        picture("channel-offer")
        tap("Yes")
        check("a yes puts it in", "/api/selfupdate?version=9" in svc["posts"][before:], svc["posts"][before:])
        wait(1.5)
        for c in store.childItems():
            if c.property("selfUpdate") is not None:
                c.setProperty("visible", False)
        open_settings()
        check("the settings name the beta", "Updates from: carplay (beta)" in texts(plane), texts(plane))
        tap("Change")
        svc.update(newest=False, older=[])
        tap("main  (beta)")
        wait(2.5)
        check("a newer build is offered the same way", "Install Homebrew 9?" in texts(plane), texts(plane))
        tap("Cancel")
        svc.update(newest=True, newestCode=1)
        open_settings()
        tap("Change")
        tap("Releases")
        wait(2.5)
        check("with nothing else to install it says so", any("You have its newest build already" in t for t in texts(plane)), texts(plane))
        picture("channel-newest")
        confirm_box = [c for c in store.childItems() if c.property("doing") is not None][0]
        confirm_box.setProperty("visible", False)
        svc.update(newest=False, channels=[], newestCode=0)
        svc["versions"], svc["older"] = [], []
        tap("Close")
        wait(2)
        tap("Repositories")

    def list_checks():
        # ---- branches
        tap("Repositories")
        diag = [c for c in store.childItems() if c.property("found") is not None and c.property("finding") is None][0]

        check("one branch: nothing to choose", not [t for t in labels(plane) if t.startswith("Branch")], labels(plane))
        svc["branches"] = ["main"] + ["try/%d" % i for i in range(30)]
        wait(2)
        bar = [t for t in labels(plane) if t.startswith("Branch")]
        check("several branches: the repository shows which one is looked at", bar == ["Branch: main"], bar)
        x, p = button("Branch: main")
        check("in the line below its address, clear of the buttons", x < 60 and abs(p.y() - button("Edit")[1].y()) < 60 and 2 * p.x() - x < button("Edit")[0], (x, p))
        picture("branch-bar")
        tap(bar[0])
        check("the branches can be chosen from, and many of them leave room for Cancel", "main  (default)" in labels(plane) and "try/1" in labels(plane) and
              button("Cancel")[1].y() < 1000, labels(plane))
        picture("branch-list")
        n = looks()
        tap("try/1")
        wait(2.5)
        check("choosing one asks for it and reads the repository again", "/api/repo/branch?index=0&name=try%2F1" in svc["posts"] and looks() == n + 1, (svc["posts"][-3:], looks()))
        wait(2)
        picture("branch-other")
        long = "somebody/a-branch-with-quite-a-long-name-that-goes-on-and-on"
        svc.update(branch=long, branches=["main", long])
        wait(2)
        x, p = button("Branch: " + long)
        check("a long name is cut, and leaves room for the buttons", 2 * p.x() - x < button("Edit")[0] - 60, (x, p))
        picture("branch-long")
        svc["offline"] = True
        wait(2)
        x, p = button("Branch: " + long)
        todo, ys = [store], []
        while todo:
            i = todo.pop()
            todo += [c for c in i.childItems() if c.isVisible()]
            if i.property("text") == "Cannot reach x":
                ys.append(i.mapToScene(QPointF(0, 0)).y())
        check("what went wrong stands below the branch, on a line of its own", len(ys) == 1 and ys[0] > p.y() + 15, (ys, p))
        picture("branch-error")
        svc["offline"] = False
        wait(2)
        svc.update(branch="main", branches=["main", "dev"])
        wait(2)

        # ---- an app whose repository has a newer version
        def buttons(item, label):
            out = [item] if item.property("label") == label and item.property("active") is not None else []
            for c in item.childItems():
                out += buttons(c, label) if c.isVisible() else []
            return out
        svc.update(state="installed", newest=True)
        tap("Apps")
        wait(2)
        b = buttons(plane, "Installed")
        check("an app that is up to date has a grey button that does nothing", any(x.property("active") is False for x in b) and not buttons(plane, "Update"), len(b))
        svc["state"] = "update"
        wait(2)
        b = buttons(plane, "Update")
        check("one with a newer version has a green Update button", len(b) == 1 and b[0].property("active") and b[0].property("kind") == "good", len(b))
        picture("app-update")
        tap("Update")
        check("it asks first", "Update A 1?" in texts(plane), texts(plane))
        tap("Yes")
        check("and then updates the app, without the dialog", "/api/queue?apps=0:0x1" in svc["posts"] and not [c for c in store.childItems() if c.property("selfUpdate") is not None][0].isVisible(), svc["posts"][-3:])
        wait(2)
        [c for c in store.childItems() if c.property("selfUpdate") is not None][0].setProperty("visible", False)
        svc["state"] = "conflict"                               # another app with its ID is installed
        wait(2)
        b = buttons(plane, "Install")
        check("one with the ID of another app offers no update, and says what it conflicts with", len(b) == 1 and b[0].property("active") and not buttons(plane, "Update") and
              any(t.startswith("Conflicts with B") for t in texts(plane)), texts(plane))
        tap("Install")
        t = texts(plane)
        check("it warns before it replaces that app", "This conflicts with an installed app" in t and any("B and its saved data are deleted" in x for x in t) and
              "Replace" in t and "Yes" not in t, t)
        picture("app-conflict")
        n = len(svc["posts"])
        tap("Cancel")
        check("and Cancel leaves all as it is", not any("install" in p for p in svc["posts"][n:]), svc["posts"][n:])
        tap("Install")
        tap("Replace")
        check("Replace says so to the service", "/api/install?repo=0&id=0x1&replace=1" in svc["posts"][n:], svc["posts"][n:])
        wait(2)
        [c for c in store.childItems() if c.property("selfUpdate") is not None][0].setProperty("visible", False)
        svc.update(state="available", newest=False)
        tap("Repositories")
        wait(2)

        # ---- a repository that is switched off
        n = looks()
        tap("Switch off a/b")
        wait(2)
        check("a repository can be switched off: it says so, and nothing is read", "/api/repo/switch?index=0&on=0" in svc["posts"] and looks() == n and
              "Off: its apps are not shown" in texts(plane) and not [t for t in labels(plane) if t.startswith("Branch")], (labels(plane), texts(plane)))
        picture("repo-off")
        tap("Switch on a/b")
        wait(2.5)
        check("and on again: it is read", "/api/repo/switch?index=0&on=1" in svc["posts"] and looks() == n + 1 and "Switch off a/b" in labels(plane), labels(plane))

        # ---- a long list stays where it is when one of them is switched off or on
        def repo(i, name, on=True):
            return {"index": i, "on": on, "apps": 1, "loaded": True, "url": "u%d" % i, "label": "a/r%d" % i, "name": name, "branch": "main", "defaultBranch": "main", "noBranches": False, "branches": ["main"], "error": ""}
        svc["repos"] = [repo(i, "Repository %d" % i) for i in range(14)]
        wait(2)
        long_list = [c for c in plane.findChildren(QQuickItem) if c.isVisible() and c.property("contentY") is not None and c.property("store") is not None][0]
        check("fourteen repositories are listed", long_list.property("count") == 14, long_list.property("count"))
        for where, y in (("far down", 700), ("at the end", 99999), ("less than one row down", 60)):
            end = long_list.property("originY") + long_list.property("contentHeight") - long_list.height()
            long_list.setProperty("contentY", min(long_list.property("originY") + y, end))
            wait(0.3)
            at, i = long_list.property("contentY") - long_list.property("originY"), {700: 7, 99999: 12, 60: 1}[y]
            moved = []
            for on in (False, True):
                svc["repos"] = [dict(r, on=on) if r["index"] == i else r for r in svc["repos"]]
                for _ in range(8):
                    wait(0.25)
                    moved.append(round(long_list.property("contentY") - long_list.property("originY") - at))
                check("%s: repository %d is now %s" % (where, i, "on" if on else "off"), (("Switch off " if on else "Switch on ") + "a/r%d" % i) in labels(plane), labels(plane))
            check("%s: the list stays where it is" % where, at > 50 and all(abs(m) < 2 for m in moved), (at, moved))
        long_list.setProperty("contentY", long_list.property("originY"))

        # ---- the banner while the repositories are read
        def hidden(name, item):
            """the item with this name, also when it is not shown"""
            found = [item] if item.objectName() == name else []
            for c in item.childItems():
                found = found or hidden(name, c)
            return found
        banner = hidden("jobBanner", plane)[0]
        svc["repos"] = [repo(0, "First"), repo(1, "Off", False), repo(2, "Volvo <b>apps</b> of somebody with a rather long name for them"), repo(3, "")]
        wait(2)
        check("no banner while nothing is read", banner.height() == 0 and not banner.isVisible(), banner.height())
        svc.update(phase="checking for updates", long=60)
        tap("Refresh")
        wait(2)
        check("a refresh says that Homebrew itself comes first", {"Refreshing", "Looking for a newer Homebrew"} <= set(texts(plane)) and banner.height() > 0, texts(plane))
        svc.update({"phase": "downloading", "job-app": "u2"})
        wait(1.2)
        t = texts(plane)
        check("then which repository is read, and how many there are without those that are off", any(x.startswith("Reading Volvo <b>apps</b>") for x in t) and "2 of 3" in t, t)
        picture("refreshing")
        svc["job-app"] = "u3"
        wait(1.2)
        check("one without a name goes by its address", {"Reading a/r3", "3 of 3"} <= set(texts(plane)), texts(plane))
        svc["until"] = 0
        wait(2.2)
        check("and the banner goes when it is done", banner.height() == 0 and not banner.isVisible() and "Refreshing" not in texts(plane), banner.height())
        svc.update(repos=True, phase="x", long=0.4)
        svc["job-app"] = "A"
        wait(2)

        # ---- opening the app: it shows that it reads the repositories
        def reopen(tries, *more):
            plane.setProperty("layoutState", 2)
            store.setProperty("lookedAt", time.time() * 1000 - 61000)
            wait(0.5)
            before = looks()
            plane.setProperty("layoutState", 3)
            store.setProperty("lookTries", tries)
            wait(2.5)
            return looks() == before + 1 and store.property("looking")
        svc.update(phase="downloading", long=5)
        check("opening the app shows that it reads the repositories", reopen(0) and "Refreshing" in texts(plane) and banner.height() > 0, texts(plane))
        picture("opening")
        wait(4.5)
        check("and that goes when it is done", banner.height() == 0 and "Refreshing" not in texts(plane), texts(plane))
        check("trying again without a connection does not show each time", reopen(2) and "Refreshing" not in texts(plane) and banner.height() == 0, texts(plane))
        svc["until"] = 0
        svc.update(phase="x", long=0.4)
        wait(2)

        # ---- without a connection: a refresh that hangs is not in the way of removing an app
        svc.update(offline=True, kind="refresh", until=time.time() + 60)
        tap("Installed")
        wait(2)
        check("offline: a refresh in the background keeps nothing waiting", store.property("looking") and not store.property("busy"), texts(plane))
        picture("installed")
        dlg = [c for c in store.childItems() if c.property("selfUpdate") is not None][0]
        svc["removal"] = 3
        tap("Uninstall")
        picture("confirm")
        tap("Yes")
        wait(1.5)
        check("offline: an app can be removed while a refresh hangs", "/api/uninstall?id=0x1" in svc["posts"] and "Uninstalling A" in texts(plane) and banner.height() > 0, (svc["posts"], texts(plane)))
        check("without a dialog: the app itself shows it, and the tabs can be used", not dlg.isVisible() and "Uninstalling" in labels(plane) and "Uninstall" not in labels(plane), labels(plane))
        picture("removing")
        tap("Apps")
        check("another tab can be opened meanwhile", store.property("tab") == "apps" and "Uninstalling A" in texts(plane), texts(plane))
        tap("Installed")
        wait(2.7)
        check("then the banner says that it is gone, still without a dialog", {"A removed", "It disappears after the next restart of the unit."} <= set(texts(plane)) and not dlg.isVisible() and "Uninstalling" not in labels(plane), texts(plane))
        picture("removed")
        wait(8.5)
        check("which goes by itself", banner.height() == 0, texts(plane))

        # ---- when it fails, and only then, there is the dialog
        svc.update({"offline": False, "installed": True, "removal": 0.4, "job-error": "Some files could not be removed."})
        wait(2)
        tap("Uninstall")
        tap("Yes")
        wait(2.2)
        check("a removal that fails opens the dialog, with the reason", dlg.isVisible() and dlg.property("title") == "A was not removed" and dlg.property("result") == "Some files could not be removed." and banner.height() == 0,
              (dlg.property("title"), dlg.property("result"), banner.height()))
        picture("not-removed")
        tap("OK")
        check("and the app can be uninstalled again", not dlg.isVisible() and "Uninstall" in labels(plane) and "Uninstalling" not in labels(plane), labels(plane))
        svc["job-error"], svc["refuses"] = "", "Another job is running."
        tap("Uninstall")
        tap("Don't show again")
        tap("Yes")
        wait(1)
        check("so does one that the service refuses", dlg.isVisible() and dlg.property("result") == "Another job is running." and "Uninstalling" not in labels(plane), dlg.property("result"))
        tap("OK")
        del svc["refuses"]
        check("Don't show again counts for uninstalling alone", svc["ask-uninstall"] is False and svc.get("ask-install", True) and svc.get("ask", True))
        wait(1.7)
        n = len(svc["posts"])
        tap("Uninstall")
        wait(2)
        check("after that a tap is enough", "/api/uninstall?id=0x1" in svc["posts"][n:] and "A removed" in texts(plane) and not dlg.isVisible(), (svc["posts"][n:], texts(plane)))
        svc["ask-uninstall"] = True
        store.setProperty("outcome", None)

        # ---- the place on the home screen, as the test car gives it: a banner of the unit covers the top 179 of 576 pixels
        svc.update(offline=False, kind="refresh", until=0, installed=True)
        store.setProperty("notice", "")
        for k, v in (("safeX", 8), ("safeY", 320), ("safeWidth", 748), ("safeHeight", 576), ("touchY", 499)):
            plane.setProperty(k, v)
        wait(2)
        places = {}
        for b in ("Apps", "Installed", "Repositories", "Full screen"):
            places[b] = button(b)[1].y()
        i = named("infoIcon")
        places["info"] = i.mapToScene(QPointF(0, 0)).y()
        places["settings"] = named("settingsIcon").mapToScene(QPointF(0, 0)).y()
        check("home screen: everything to tap is below the unit's banner", all(499 < y < 896 for y in places.values()), places)
        t = named("bannerTitle")
        check("home screen: Homebrew's own banner fills the part above", t is not None and 320 < t.mapToScene(QPointF(0, 0)).y() < 499 and
              "1 installed, 1 available" in texts(plane), texts(plane))
        pic = named("bannerLogo")
        check("home screen: with the logo to the left of the name", pic.implicitWidth() == 240 and pic.x() + pic.width() < t.mapToScene(QPointF(0, 0)).x(), pic.implicitWidth())
        svc.update({"phase": "downloading", "job-app": "u", "long": 60})
        tap("Repositories")
        tap("Refresh")
        wait(2)
        check("home screen: the refresh is one line", "Reading n" in texts(plane) and "Refreshing" not in texts(plane) and 0 < banner.height() < 60, (texts(plane), banner.height()))
        picture("small-refreshing")
        svc.update({"phase": "x", "job-app": "A", "until": 0, "long": 0.4})
        wait(2.2)
        for name in ("Repositories", "Installed", "Apps"):
            tap(name)
            picture("small-" + name.lower())
            if name == "Repositories":
                p = button("Edit")[1].y()
                tap([t for t in labels(plane) if t.startswith("Branch")][0])
                picture("small-branches")
                check("home screen: the branches fit", 499 < button("dev")[1].y() < button("Cancel")[1].y() < 880)
                [c for c in store.childItems() if c.property("repo") is not None][0].setProperty("visible", False)
                check("home screen: a repository's buttons can be reached", store.property("tab") == "repos" and 499 < p < button("Full screen")[1].y() - 40, p)
        p = button("Install")[1].y()
        check("home screen: an app's button can be reached", store.property("tab") == "apps" and 499 < p < button("Full screen")[1].y() - 40, p)
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, QPoint(int(i.mapToScene(QPointF(i.width() / 2, 0)).x()), int(i.mapToScene(QPointF(0, i.height() / 2)).y())))
        wait(0.3)
        p = button("Close")[1].y()
        check("home screen: the info page fits", 499 < p < 880 and "About this unit" in texts(plane), p)
        picture("small-info")
        tap("Close")
        svc["can"] = "3.1, 3.2"
        wait(2)
        tap_item("settingsIcon")
        ys = [button(b)[1].y() for b in ("Close", "Change", "Update in the background")]
        check("home screen: the settings fit", ys == sorted(ys) and 499 < ys[0] and ys[-1] < 866 and
              named("settingsPage") and [x for x in texts(plane) if x == "Settings"], ys)
        picture("small-settings")
        flick = named("settingsList")
        flick.setProperty("contentY", flick.property("contentHeight") - flick.height())
        wait(0.3)
        days = "Never" if svc.get("log-days") == 0 else "30 days"
        ys = [button(b)[1].y() for b in ("Close", days, "Clear")]
        check("home screen: the last settings can be scrolled to", flick.property("contentHeight") > flick.height() and 499 < ys[0] < ys[1] < ys[2] < 866, ys)
        picture("small-settings-end")
        tap(days)
        ys = [button(b)[1].y() for b in ("After 1 day", "Cancel")]
        check("home screen: the days fit", 499 < ys[0] < ys[1] < 880, ys)
        picture("small-log-days")
        tap("Cancel")
        tap_item("settingsIcon")
        tap("Close")
        svc["can"] = "3.2"
        wait(2)
        tap_item("infoIcon")
        tap("Logs")
        picture("small-logs")
        p = button("Save to USB")[1].y()
        check("home screen: the logs can be saved", 499 < p < 880, p)
        diag.setProperty("visible", False)
        store.setProperty("trusted", {})
        tap("Install")
        picture("small-confirm")
        check("home screen: a question fits", 499 < button("Yes")[1].y() < 880)
        tap("Cancel")
        for k in ("safeY", "touchY"):
            plane.setProperty(k, 56)
        plane.setProperty("safeHeight", 856)
        plane.setProperty("layoutState", 4)
        wait(0.5)
        check("full screen: the app has its whole place again", named("bannerTitle") is None and store.y() == 56 and store.height() == 856, (store.y(), store.height()))
        for k in ("safeX", "safeY", "safeWidth", "safeHeight", "touchY"):
            plane.setProperty(k, 0)
        plane.setProperty("layoutState", 3)
        wait(1)
        svc["offline"] = True


    def share_checks():
        page = lambda: named("telemetryPage")
        flick = lambda: [c for c in page().childItems()[1].childItems() if c.property("contentY") is not None][0]
        inside = lambda y0, y1, *names: all(y0 < button(n)[1].y() < y1 for n in names)
        check("without telemetry in the build nothing is asked", page() is None and "/api/telemetry/look" not in svc["posts"])
        tap_item("settingsIcon")
        check("and the settings do not name it", "Share car metrics" not in texts(plane) and "What is shared" not in texts(plane))
        tap("Close")
        svc["telemetry"] = {"preview": False, "asked": False, "on": False, "state": "", "before": False, "again": False, "report": ""}
        wait(2)
        seen = " ".join(texts(page())) if page() else ""
        check("the question comes, and says what is never sent", "Help Us Help You" in seen and "Never your VIN" in seen and "test version" not in seen, seen)
        check("nothing is agreed to by that", not any(p.startswith("/api/telemetry?") for p in svc["posts"]))
        picture("share")
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, QPoint(4, 500))
        wait(0.3)
        check("a touch beside it is no answer", page() is not None)
        tap("See what is sent")
        shown = named("telemetryText").property("text")
        check("it shows the whole report, value for value", json.loads(shown.split("\n\n")[0]) == json.loads(REPORT) and "worked out in the car from the VIN" in shown and "docs/telemetry.md" in shown, shown)
        picture("share-report")
        tap("Back")
        tap("No thanks")
        wait(1)
        check("a no is told to the service", page() is None and svc["posts"][-1] == "/api/telemetry?on=0", svc["posts"][-3:])
        wait(2)
        check("and it does not ask again", page() is None)
        def open_page():                                    # at its end, where these settings are
            tap_item("settingsIcon")
            rows = named("settingsList")
            rows.setProperty("contentY", max(0, rows.property("contentHeight") - rows.height()))
            wait(0.2)
        open_page()
        tap("Share car metrics")
        wait(2)
        check("the settings switch it on, without another question", svc["posts"][-1] == "/api/telemetry?on=1" and svc["telemetry"]["on"] and page() is None, svc["posts"][-3:])
        check("the settings say that it was sent", any("Sent. Not sent again" in t for t in texts(plane)), texts(plane))
        picture("share-settings")
        tap("Show")
        check("the report can be looked at later, without a question", there("Close") and not there("Share") and not there("No thanks") and json.loads(named("telemetryText").property("text").split("\n\n")[0]) == json.loads(REPORT))
        tap("Close")
        open_page()
        tap("Share car metrics")
        wait(0.5)
        check("one tap switches it off", svc["posts"][-1] == "/api/telemetry?on=0", svc["posts"][-3:])
        tap("Close")

        # ---- once more, with another version
        tap_item("infoIcon")
        check("the info page has no button for it while this version has sent it", not there("Share car metrics again"))
        tap("Close")
        svc["telemetry"].update(again=True, on=False)
        wait(2)
        check("another version does not ask by itself", page() is None)
        tap_item("infoIcon")
        check("but the info page has a button", there("Share car metrics again"))
        picture("share-info")
        n = len(svc["posts"])
        tap("Share car metrics again")
        check("which asks first", page() is not None and "Share car metrics again?" in texts(page()) and "/api/telemetry/again" not in svc["posts"])
        picture("share-again")
        tap("Cancel")
        check("Cancel changes nothing", page() is None and not [p for p in svc["posts"][n:] if p != "/api/telemetry/look"], svc["posts"][n:])
        tap_item("infoIcon")
        tap("Share car metrics again")
        tap("Share")
        wait(1)
        check("Share sends it, and says so", svc["posts"][-1] == "/api/telemetry/again" and "The car metrics were shared. Thank you." in texts(plane), (svc["posts"][-2:], store.property("notice")))
        picture("share-thanks")
        for state, said in (("failed", "The next version of Homebrew can try again"), ("waiting", "There is no internet connection")):
            svc["share-state"] = state
            svc["telemetry"].update(again=True, state="sent")
            wait(2)
            tap_item("infoIcon")
            tap("Share car metrics again")
            tap("Share")
            wait(6 if state == "waiting" else 2.5)
            check("it says when that did not work: " + state, said in (store.property("notice") or ""), store.property("notice"))
        svc["telemetry"].update(before=False, on=True, state="failed")
        wait(2)
        open_page()
        check("the settings say it too", any("could not be sent" in t for t in texts(plane)))
        tap("Close")
        store.setProperty("notice", "")
        del svc["share-state"]

        # the place on the home screen
        plane.setProperty("layoutState", 3)
        for k, v in dict(safeX=8, safeY=499, safeWidth=748, safeHeight=397, touchY=499).items():
            plane.setProperty(k, v)
        svc["telemetry"].update(before=True, again=True)
        wait(2)
        tap_item("infoIcon")
        check("home screen: the info page fits with the button", inside(499, 880, "Share car metrics again", "Logs", "Close"))
        picture("small-share-info")
        tap("Close")
        store.setProperty("shareAsked", False)
        svc["telemetry"] = {"preview": True, "asked": False, "on": False, "state": "", "before": False, "again": False, "report": ""}
        wait(2)
        check("home screen: the question fits, with its buttons", page() is not None and inside(499, 880, "See what is sent", "No thanks", "Share"))
        check("home screen: a build that sends nothing says so", any("sends nothing yet" in t for t in texts(page())))
        check("home screen: its text is there to read", flick().height() > 100, flick().height())
        picture("small-share")
        flick().setProperty("contentY", flick().property("contentHeight") - flick().height())
        wait(0.2)
        picture("small-share-end")
        tap("See what is sent")
        check("home screen: the report can be scrolled", flick().property("contentHeight") > flick().height() > 100, (flick().height(), flick().property("contentHeight")))
        picture("small-share-report")
        tap("No thanks")
        for k in ("safeX", "safeY", "safeWidth", "safeHeight", "touchY"):
            plane.setProperty(k, 0)
        svc["telemetry"] = None
        wait(2)

    checks = dict(zip(PARTS, (usb_checks, retry_checks, discover_checks, info_checks, version_checks, list_checks, app_checks, queue_checks, share_checks)))
    for i, name in enumerate([part] if part else ("info", "usb", "discover", "apps", "versions", "lists", "queue", "share", "retry")):
        if i:
            store.setProperty("trusted", {})         # and is asked at the first app of a repository again
            svc["posts"].clear()                     # each part counts what it asked for itself
        checks[name]()
    check("the QML gives no warnings", not warnings, warnings)
    print("%d of %d checks passed" % (sum(results), len(results)))
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())

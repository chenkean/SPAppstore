// SPAppstore - shown when main.qml cannot be loaded on this unit (view/main.cpp), so that there is never just a
// black tile: it says so, and can update Homebrew. It uses no other file and only the plainest items.
import QtQuick 2.0

Item {
    id: plane
    width: 768; height: 1024
    property int safeX: 0
    property int safeY: 0
    property int safeWidth: 0
    property int safeHeight: 0
    property int touchY: 0
    property int layoutState: 0
    signal fullScreenAsked()

    property int freeY: touchY > safeY && layoutState === 3 ? touchY : safeY
    property string said: "当前界面与本机不兼容，请检查更新。"
    property bool working: false
    property bool installing: false

    function request(method, path, done) {
        var xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== 4) return
            var o = null
            try { o = JSON.parse(xhr.responseText) } catch (e) { o = null }
            done(o)
        }
        xhr.open(method, "http://127.0.0.1:47112" + path)
        if (method === "POST") xhr.setRequestHeader("X-Sensus-View", "1")
        xhr.send()
    }
    function start() {
        working = true; installing = false; said = "正在检查更新…"
        request("POST", "/api/refresh", function (r) { look.start() })
    }
    function stop(text) { look.stop(); working = false; said = text }
    Timer {
        id: look
        interval: 1500; repeat: true
        onTriggered: plane.request("GET", "/api/state", function (s) {
            if (!plane.working) return
            if (!s) { plane.said = "正在等待商店服务…"; return }
            if (s.job.running) { plane.said = plane.installing ? "正在更新 " + s.job.phase : "正在检查更新…"; return }
            if (plane.installing) { plane.stop(s.job.error !== "" ? s.job.error : "已更新，请关闭并重新打开商店。"); return }
            if (!s.update.available) { plane.stop(s.update.error !== "" ? s.update.error : "当前已是最新版本 " + s.version + "。"); return }
            plane.installing = true
            plane.request("POST", "/api/selfupdate", function (r) { if (r && !r.ok) plane.stop(r.error) })
        })
    }

    Rectangle {
        x: plane.safeX; y: plane.safeY; color: "#131314"
        width: plane.safeWidth > 0 ? plane.safeWidth : plane.width
        height: plane.safeHeight > 0 ? plane.safeHeight : plane.height
    }
    Column {
        x: plane.safeX + 40; y: plane.freeY + 40; spacing: 24
        width: (plane.safeWidth > 0 ? plane.safeWidth : plane.width) - 80
        Text { textFormat: Text.PlainText; text: "App Store"; color: "#e3e3e3"; font.pixelSize: 40 }
        Text { textFormat: Text.PlainText; objectName: "said"; width: parent.width; wrapMode: Text.WordWrap; text: plane.said; color: "#c4c7c5"; font.pixelSize: 28 }
        Rectangle {
            objectName: "update"
            width: 300; height: 84; radius: 42; color: plane.working ? "#2b2c2e" : "#a8c7fa"
            Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: "更新"; color: plane.working ? "#8e918f" : "#062e6f"; font.pixelSize: 28 }
            MouseArea { anchors.fill: parent; onClicked: if (!plane.working) plane.start() }
        }
    }
}

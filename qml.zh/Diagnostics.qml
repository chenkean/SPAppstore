// SPAppstore - the Store's own log files, shown on the screen.
// The files are read straight from the unit's disk, so that works even when the Store service does not
// answer. Saving them to a USB stick is done by the service (core/store/logs.c).
import QtQuick 2.0

Rectangle {
    id: diag
    visible: false
    color: plane.storeColors.surface

    property real u: 1
    property var store                            // Store.qml: to ask the service
    property bool saving: false
    property string said: ""                      // how the saving went
    property bool saved: false
    property int which: 0
    property string shown: ""
    property string found: ""
    property var files: [
        { "name": "服务", "paths": ["../../data/store.log", "../data/store.log"] },
        { "name": "界面", "paths": ["../../data/view.log", "../data/view.log"] }
    ]

    function open() { said = ""; visible = true; load(which) }

    function save() {
        saving = true; saved = false; said = "正在保存…"
        store.request("POST", "/api/logs/save", function (r) {
            saving = false
            saved = !!(r && r.ok)
            said = !r ? "商店服务未响应，请拍照保留日志。" : r.ok ? r.said : r.error
        })
    }

    function load(i) {
        which = i
        shown = "reading..."
        found = ""
        attempt(files[i].paths, 0, "")
    }

    // tries each place in turn; shows the end of the first file that has something in it
    function attempt(paths, n, tried) {
        if (n >= paths.length) { shown = "未找到日志，已检查以下目录" + tried; return }
        var url = paths[n].indexOf("file:") === 0 ? paths[n] : Qt.resolvedUrl(paths[n])
        var xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== 4) return
            var text = xhr.responseText
            if (text && text.length > 0) {
                var lines = text.split("\n")
                found = url + "  (" + lines.length + " 行，显示最近 " + Math.min(lines.length, 90) + " 行）"
                shown = lines.slice(Math.max(0, lines.length - 90)).join("\n")
                flick.contentY = Math.max(0, logText.height - flick.height)
            } else attempt(paths, n + 1, tried + "\n  " + url)
        }
        try { xhr.open("GET", url); xhr.send() } catch (e) { attempt(paths, n + 1, tried + "\n  " + url + "  (" + e + ")") }
    }

    MouseArea { anchors.fill: parent }                     // nothing behind it can be touched

    Row {
        id: bar
        x: 16 * u; y: 16 * u; spacing: 10 * u
        Repeater {
            model: diag.files
            StoreButton {
                u: diag.u; width: 140 * u; height: 64 * u; textSize: 24
                kind: diag.which === index ? "filled" : "tonal"
                label: modelData.name
                onClicked: diag.load(index)
            }
        }
        StoreButton { u: diag.u; width: 124 * u; height: 64 * u; textSize: 24; kind: "text"; label: "重新读取"; onClicked: diag.load(diag.which) }
        StoreButton { u: diag.u; width: 124 * u; height: 64 * u; textSize: 24; kind: "text"; label: "关闭"; onClicked: diag.visible = false }
    }
    StoreButton {
        id: saveButton
        u: diag.u
        anchors.top: bar.bottom; anchors.topMargin: 10 * u; x: 16 * u
        width: 260 * u; height: 64 * u
        label: "保存到 U 盘"; textSize: 24
        active: !diag.saving
        onClicked: diag.save()
    }
    Text { textFormat: Text.PlainText;
        objectName: "logsSaid"
        anchors.left: saveButton.right; anchors.leftMargin: 14 * u; anchors.right: parent.right; anchors.rightMargin: 16 * u
        anchors.verticalCenter: saveButton.verticalCenter
        wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight; font.pixelSize: 19 * u
        color: diag.saving ? plane.storeColors.text2 : diag.saved ? plane.storeColors.good : plane.storeColors.danger
        text: diag.said
    }
    Text { textFormat: Text.PlainText;
        id: where
        anchors.top: saveButton.bottom; anchors.topMargin: 10 * u; x: 16 * u; width: parent.width - 32 * u
        wrapMode: Text.WrapAnywhere; color: plane.storeColors.text2; font.pixelSize: 16 * u
        text: "界面　" + Qt.resolvedUrl("main.qml") + (diag.found !== "" ? "\n文件　" + diag.found : "")
    }
    Flickable {
        id: flick
        anchors.top: where.bottom; anchors.topMargin: 10 * u; anchors.bottom: parent.bottom; anchors.bottomMargin: 10 * u
        x: 16 * u; width: parent.width - 32 * u; clip: true
        contentWidth: width; contentHeight: logText.height
        Text { textFormat: Text.PlainText;
            id: logText
            width: flick.width; wrapMode: Text.WrapAnywhere
            color: plane.storeColors.text; font.pixelSize: 17 * u
            text: diag.shown
        }
    }
}

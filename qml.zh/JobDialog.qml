// SPAppstore - the dialog shown while an app is installed, updated or removed:
// what is happening, a spinner, a progress bar, and the outcome at the end.
// QtQuick 2.0 items only (no Canvas, no Shapes), as everything on this screen.
import QtQuick 2.0

Rectangle {
    id: dlg
    objectName: "jobDialog"
    visible: false
    color: plane.storeColors.scrim

    property real u: 1
    property string title: ""
    property string phase: ""               // the service's word for the current step
    property real done: 0
    property real total: 0                  // bytes of the current step; 0 = not known
    property bool running: false
    property bool selfUpdate: false         // Homebrew itself: the unit closes it on the way
    property bool forced: false             // mandatory Store update: no dismiss button while waiting to retry
    property string note: ""
    property bool failed: false
    property string result: ""              // what is said when it is over

    function start(what, keepForced) { jobScroll.contentY = 0; title = what; phase = "starting"; done = 0; total = 0; failed = false; result = ""; note = ""; forced = !!keepForced; running = true; visible = true }
    function finish(text, isError, waitForRetry) { jobScroll.contentY = 0; result = text; failed = isError; running = false; visible = true; forced = !!waitForRetry; note = waitForRetry ? "即将自动重试，请保持联网和车机开启。" : "" }

    function sizeText(n) {
        if (n >= 1048576) return (n / 1048576).toFixed(1) + " MB"
        return Math.max(1, Math.round(n / 1024)) + " KB"
    }
    function phaseText() {
        var p = phase === "starting" && selfUpdate ? "正在连接更新服务器"
              : phase === "downloading" ? (selfUpdate ? "正在下载新版 App Store" : "正在下载应用") : phase === "verifying" ? "正在校验下载内容"
              : phase === "unpacking" ? "正在解压" : phase === "installing" ? "正在写入应用目录"
              : phase === "handing over" ? "车机正在安装"
              : phase === "removing" ? "正在卸载" : "正在启动"
        if (total > 0 && (phase === "downloading" || phase === "unpacking")) p += "  " + sizeText(done) + " / " + sizeText(total)
        return p
    }

    MouseArea { anchors.fill: parent }                     // nothing behind the dialog can be touched

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: parent.width - 96 * u; height: Math.min(parent.height - 24 * u, body.height + 64 * u)
        radius: 28 * u; color: plane.storeColors.dialog

        Flickable {
            id: jobScroll
            anchors.fill: parent; anchors.margins: 32 * u; clip: true
            contentWidth: width; contentHeight: body.height
            interactive: contentHeight > height; boundsBehavior: Flickable.StopAtBounds
            Column {
                id: body
                width: jobScroll.width; spacing: 22 * u

                Row {
                    width: parent.width; spacing: 24 * u

                    // ---- spinner while it runs, then a tick or an exclamation mark ----
                    Item {
                        id: badge
                        width: 84 * u; height: 84 * u
                        Item {
                            id: spinner
                            anchors.fill: parent
                            visible: dlg.running
                            Repeater {
                                model: 12
                                Item {                         // one spoke: a dot at the rim, fading round the circle
                                    width: spinner.width; height: spinner.height
                                    rotation: index * 30
                                    Rectangle {
                                        width: 11 * u; height: 11 * u; radius: 6 * u
                                        anchors.horizontalCenter: parent.horizontalCenter; y: 3 * u
                                        color: plane.storeColors.primary; opacity: 0.15 + 0.85 * index / 11
                                    }
                                }
                            }
                            NumberAnimation on rotation { from: 0; to: 360; duration: 1100; loops: Animation.Infinite; running: dlg.visible && dlg.running }
                        }
                        Rectangle {
                            anchors.fill: parent; radius: width / 2
                            visible: !dlg.running
                            color: dlg.failed ? plane.storeColors.danger : plane.storeColors.good
                            Item {                             // the tick: two bars
                                visible: !dlg.failed
                                anchors.centerIn: parent; width: 44 * u; height: 44 * u; rotation: 45
                                Rectangle { x: 26 * u; y: 2 * u; width: 8 * u; height: 38 * u; radius: 4 * u; color: plane.storeColors.onGood }
                                Rectangle { x: 10 * u; y: 32 * u; width: 24 * u; height: 8 * u; radius: 4 * u; color: plane.storeColors.onGood }
                            }
                            Text { textFormat: Text.PlainText; visible: dlg.failed; anchors.centerIn: parent; text: "!"; color: plane.storeColors.onDanger; font.pixelSize: 54 * u; font.bold: true }
                        }
                    }

                    Column {
                        width: parent.width - badge.width - 24 * u; spacing: 8 * u
                        anchors.verticalCenter: parent.verticalCenter
                        Text { textFormat: Text.PlainText; width: parent.width; wrapMode: Text.Wrap; color: plane.storeColors.text; font.pixelSize: 29 * u; font.bold: true
                               text: dlg.title }
                        Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; color: plane.storeColors.text2; font.pixelSize: 24 * u
                               visible: dlg.running; text: dlg.phaseText() }
                    }
                }

                // ---- progress: a filling bar when the size is known, a moving one when not ----
                Item {
                    width: parent.width; height: 44 * u
                    visible: dlg.running
                    Rectangle {
                        id: track
                        width: parent.width - 96 * u; height: 10 * u; radius: 5 * u; color: plane.storeColors.line
                        anchors.verticalCenter: parent.verticalCenter; clip: true
                        Rectangle {
                            visible: dlg.total > 0
                            height: parent.height; radius: 5 * u; color: plane.storeColors.primary
                            width: Math.max(parent.height, parent.width * Math.min(1, dlg.total > 0 ? dlg.done / dlg.total : 0))
                            Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                        }
                        Rectangle {
                            id: runner
                            visible: dlg.total <= 0
                            width: parent.width * 0.3; height: parent.height; radius: 5 * u; color: plane.storeColors.primary
                            SequentialAnimation on x {
                                running: dlg.visible && dlg.running && dlg.total <= 0; loops: Animation.Infinite
                                NumberAnimation { from: -runner.width; to: track.width; duration: 1200; easing.type: Easing.InOutQuad }
                            }
                        }
                    }
                    Text { textFormat: Text.PlainText;
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        color: plane.storeColors.text; font.pixelSize: 26 * u
                        text: dlg.total > 0 ? Math.floor(Math.min(1, dlg.done / dlg.total) * 100) + "%" : ""
                    }
                }
                Text { textFormat: Text.PlainText;
                    width: parent.width; visible: dlg.running; wrapMode: Text.Wrap; color: plane.storeColors.text3; font.pixelSize: 20 * u
                    text: dlg.selfUpdate && dlg.phase === "handing over" ? "商店即将关闭，请稍后重新打开。"
                                                                        : "操作完成前，请保持车机开启。"
                }

                // ---- the outcome ----
                Text { textFormat: Text.PlainText;
                    width: parent.width; visible: !dlg.running; wrapMode: Text.Wrap
                    color: dlg.failed ? plane.storeColors.danger : plane.storeColors.text2; font.pixelSize: 24 * u
                    text: dlg.result
                }
                Text { textFormat: Text.PlainText;
                    width: parent.width; visible: !dlg.running && dlg.note !== ""; wrapMode: Text.Wrap
                    color: plane.storeColors.onWarnCard; font.pixelSize: 24 * u
                    text: dlg.note
                }
                StoreButton {
                    u: dlg.u
                    visible: !dlg.running && !dlg.forced
                    anchors.right: parent.right
                    width: 156 * u; height: 60 * u
                    label: "好"
                    onClicked: dlg.visible = false
                }
            }
        }
    }
}

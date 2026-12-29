// SPAppstore - what the Store found out about this unit: opened with the "i" in the header.
import QtQuick 2.0

Rectangle {
    id: info
    property var store                            // Store.qml: the state, and what can be asked of it
    property real u: store.u
    property var s: store.st ? store.st : ({})
    property var lines: [["车辆 ID", s.identity ? s.identity : "未分配（联网后自动获取）"],
                         ["车机版本", s.ihu ? s.ihu.replace(", ", " 或 ") : "未知"],
                         ["主板", s.board ? s.board : "未知"],
                         ["商店版本", s.version ? s.version : "服务未启动"],
                         ["可用空间", s.freeMb >= 0 ? s.freeMb + " MB" : "未知"]]

    visible: false
    color: plane.storeColors.scrim
    signal logsAsked()
    signal versionsAsked()
    function open() { scroller.contentY = 0; visible = true }

    MouseArea { anchors.fill: parent; onClicked: info.visible = false }
    Rectangle {
        id: dialog
        objectName: "aboutDialog"
        anchors.centerIn: parent
        width: parent.width - 70 * info.u
        height: Math.min(body.height + heading.height + footer.height + 32 * info.u, parent.height - 32 * info.u)
        radius: 30 * info.u; color: plane.storeColors.surface
        MouseArea { anchors.fill: parent }
        Item {
            id: heading
            width: parent.width; height: 82 * info.u
            Image {
                id: brand; x: 24 * info.u; anchors.verticalCenter: parent.verticalCenter
                width: 48 * info.u; height: width; source: "logo.png"; smooth: true
            }
            Text {
                anchors.left: brand.right; anchors.leftMargin: 14 * info.u
                anchors.verticalCenter: parent.verticalCenter
                text: "关于本机"; color: plane.storeColors.text; font.pixelSize: 29 * info.u; font.bold: true
            }
            StoreButton {
                anchors.right: parent.right; anchors.rightMargin: 12 * info.u; anchors.verticalCenter: parent.verticalCenter
                width: 100 * info.u; height: 64 * info.u; u: info.u
                label: "关闭"; kind: "text"; onClicked: info.visible = false
            }
        }
        Flickable {
            id: scroller
            anchors.top: heading.bottom; anchors.bottom: footer.top
            x: 22 * info.u; width: parent.width - 2 * x
            contentWidth: width; contentHeight: body.height + 16 * info.u
            boundsBehavior: Flickable.StopAtBounds; clip: true
            Column {
                id: body
                width: scroller.width; spacing: 16 * info.u
                Rectangle {
                    width: parent.width; height: facts.height; radius: 20 * info.u; color: plane.storeColors.card
                    Column {
                        id: facts
                        width: parent.width
                        Repeater {
                            model: info.lines
                            Item {
                                width: facts.width; height: 51 * info.u
                                Text {
                                    textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter
                                    x: 22 * info.u; text: modelData[0]; color: plane.storeColors.text; font.pixelSize: 21 * info.u
                                }
                                Text {
                                    textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter
                                    x: 168 * info.u; width: parent.width - x - 22 * info.u
                                    horizontalAlignment: Text.AlignRight; elide: Text.ElideMiddle
                                    text: modelData[1]; color: plane.storeColors.text2; font.pixelSize: 21 * info.u
                                }
                                Rectangle {
                                    x: 22 * info.u; height: 1; width: parent.width - x
                                    color: plane.storeColors.line; visible: index > 0
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    id: donateCard
                    objectName: "donateCard"
                    width: parent.width; height: 224 * info.u; radius: 20 * info.u; color: plane.storeColors.card
                    Image {
                        id: qr
                        objectName: "donateQr"
                        anchors.right: parent.right; anchors.rightMargin: 14 * info.u
                        anchors.verticalCenter: parent.verticalCenter
                        source: "donate_qr.png"; sourceSize.width: 884; sourceSize.height: 884
                        width: 204 * info.u; height: width; smooth: true; fillMode: Image.PreserveAspectFit
                    }
                    Column {
                        x: 22 * info.u; width: qr.x - x - 8 * info.u
                        anchors.verticalCenter: parent.verticalCenter; spacing: 10 * info.u
                        Text { text: "超级好编译"; color: plane.storeColors.text; font.pixelSize: 27 * info.u; font.bold: true }
                        Text { text: "如果你对我们的努力看在眼里"; color: plane.storeColors.text2; font.pixelSize: 20 * info.u }
                        Text { text: "支付宝扫码 · 感谢支持"; color: plane.storeColors.primary; font.pixelSize: 20 * info.u }
                    }
                }
                Rectangle {
                    width: parent.width; height: anyText.height + 36 * info.u; radius: 20 * info.u; color: plane.storeColors.card
                    Column {
                        id: anyText
                        x: 22 * info.u; width: parent.width - 158 * info.u; spacing: 5 * info.u
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: "忽略车机兼容性检查"; color: plane.storeColors.text; font.pixelSize: 22 * info.u; font.bold: true }
                        Text {
                            width: parent.width; wrapMode: Text.Wrap; color: plane.storeColors.text2; font.pixelSize: 19 * info.u
                            text: "允许安装未声明支持本机的应用，可能导致运行异常。"
                        }
                    }
                    StoreSwitch {
                        objectName: "ihuAnySwitch"
                        u: info.u; on: info.s.ihuAny === true; active: store.online
                        width: 106 * info.u; height: 72 * info.u
                        anchors.right: parent.right; anchors.rightMargin: 10 * info.u
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: store.act("/api/ihu-any?on=" + (on ? "0" : "1"))
                    }
                }
            }
        }
        Item {
            id: footer
            anchors.bottom: parent.bottom; width: parent.width; height: 88 * info.u
            Rectangle { width: parent.width; height: 1; color: plane.storeColors.line }
            Row {
                anchors.centerIn: parent; spacing: 14 * info.u
                StoreButton {
                    u: info.u; width: 150 * info.u; height: 58 * info.u; kind: "tonal"
                    label: "日志"; textSize: 22
                    onClicked: { info.visible = false; info.logsAsked() }
                }
                StoreButton {
                    u: info.u; visible: store.ownVersions !== null
                    width: 150 * info.u; height: 58 * info.u; kind: "tonal"
                    label: "版本"; textSize: 22; active: !store.busy
                    onClicked: { info.visible = false; info.versionsAsked() }
                }
                StoreButton {
                    u: info.u; visible: store.ihuOpen
                    width: 168 * info.u; height: 58 * info.u; kind: "tonal"
                    label: "选择车机"; textSize: 22
                    onClicked: { info.visible = false; store.ihuAsk = true }
                }
            }
        }
    }
}

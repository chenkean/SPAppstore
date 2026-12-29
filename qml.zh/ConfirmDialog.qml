// SPAppstore - a question with Cancel and Yes, before anything that changes the unit. Without an action it is
// a message with OK.
import QtQuick 2.0

Rectangle {
    id: confirm
    visible: false
    color: plane.storeColors.scrim
    property real u: 1
    signal accepted(string action, string doing)
    property string action: ""
    property string acceptText: "确定"
    property string doing: ""                          // title for the progress dialog; "" = no dialog
    function ask(title, detail, path, working) {
        confirmTitle.text = title; confirmDetail.text = detail; action = path; doing = working ? working : ""; detailView.contentY = 0; visible = true
    }
    property bool destructive: action === "reboot-unit" || action.indexOf("/api/uninstall?") === 0
    MouseArea { anchors.fill: parent }
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - 60 * confirm.u, 614 * confirm.u)
        height: Math.min(parent.height - 24 * confirm.u, body.height + buttons.height + 64 * confirm.u)
        radius: 30 * confirm.u; color: plane.storeColors.dialog
        Flickable {
            id: detailView
            x: 32 * confirm.u; y: 32 * confirm.u
            width: card.width - 2 * x
            height: Math.max(0, buttons.y - 2 * y)
            clip: true; boundsBehavior: Flickable.StopAtBounds
            contentWidth: width; contentHeight: body.height
            interactive: contentHeight > height
            Column {
                id: body
                width: detailView.width; spacing: 16 * confirm.u
                Text {
                    id: confirmTitle
                    textFormat: Text.PlainText; width: parent.width; wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    color: plane.storeColors.text; font.pixelSize: 29 * confirm.u; font.bold: true
                }
                Text {
                    id: confirmDetail
                    textFormat: Text.PlainText; width: parent.width; wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    color: plane.storeColors.text2; font.pixelSize: 22 * confirm.u
                }
            }
        }
        Item {
            id: buttons
            anchors.bottom: parent.bottom
            width: parent.width; height: 76 * confirm.u
            StoreButton {
                id: cancel
                u: confirm.u; visible: confirm.action !== ""
                width: parent.width / 2; height: parent.height
                label: "取消"; kind: "text"
                onClicked: confirm.visible = false
            }
            StoreButton {
                u: confirm.u; anchors.right: parent.right
                width: cancel.visible ? parent.width / 2 : parent.width
                height: parent.height
                kind: confirm.destructive ? "destructive" : "text"
                label: confirm.action !== "" ? confirm.acceptText : "好"
                onClicked: { confirm.visible = false; if (confirm.action !== "") confirm.accepted(confirm.action, confirm.doing) }
            }
            Rectangle { width: parent.width; height: 1; color: plane.storeColors.line }
            Rectangle { visible: cancel.visible; x: cancel.width; height: parent.height; width: 1; color: plane.storeColors.line }
        }
    }
}

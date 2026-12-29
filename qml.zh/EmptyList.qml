import QtQuick 2.0

Item {
    id: empty
    property real u: 1
    property string title
    property string detail
    Column {
        width: parent.width - 48 * empty.u
        anchors.centerIn: parent
        spacing: 10 * empty.u
        Image {
            source: plane.iconFile("empty")
            visible: empty.height > 175 * empty.u
            anchors.horizontalCenter: parent.horizontalCenter; width: 54 * empty.u; height: width; smooth: true
        }
        Text {
            text: empty.title; textFormat: Text.PlainText; width: parent.width
            horizontalAlignment: Text.AlignHCenter; font.pixelSize: 25 * empty.u; font.bold: true
            color: plane.storeColors.text; elide: Text.ElideRight
        }
        Text {
            visible: empty.detail !== ""; text: empty.detail; textFormat: Text.PlainText; width: parent.width
            horizontalAlignment: Text.AlignHCenter; font.pixelSize: 20 * empty.u
            color: plane.storeColors.text2; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
        }
    }
}

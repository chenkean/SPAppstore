import QtQuick 2.0
import "Material.js" as M

Item {
    id: tile
    property real u: 1
    property string name: ""
    property string appId: ""
    property string picture: ""
    property bool dim: false
    property bool shown: image.status === Image.Ready
    width: 82 * u; height: width; opacity: dim ? 0.53 : 1
    Rectangle {
        visible: !tile.shown
        anchors.fill: parent; radius: width * 0.23
        gradient: Gradient {
            GradientStop { position: 0; color: M.tone(tile.appId)[0] }
            GradientStop { position: 1; color: M.tone(tile.appId)[1] }
        }
        Text {
            anchors.centerIn: parent; textFormat: Text.PlainText; color: "#FFFFFF"
            text: tile.name.charAt(0).toUpperCase(); font.pixelSize: tile.width * 0.5; font.bold: true
        }
    }
    Image {
        id: image; anchors.fill: parent; source: tile.picture; visible: tile.shown
        fillMode: Image.PreserveAspectFit; smooth: true; sourceSize.width: 136; sourceSize.height: 136
    }
}

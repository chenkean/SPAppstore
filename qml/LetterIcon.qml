// SPAppstore - an app's picture, or, where it has none, its first letter on a colour of its own.
import QtQuick 2.0
import "Material.js" as M
import "i18n.js" as I18n

Rectangle {
    id: tile
    property real u: 1
    property string name: ""
    property string appId: ""
    property string picture: ""                    // its address, or ""
    property bool dim: false
    property real size: 68
    property bool shown: image.status === Image.Ready
    width: size * u; height: width; radius: width * 0.29
    color: shown ? "transparent" : dim ? M.dialog : M.tone(appId)[0]
    Text { anchors.centerIn: parent; visible: !tile.shown; text: tile.name.charAt(0).toUpperCase(); color: tile.dim ? M.text3 : M.tone(tile.appId)[1]
           font.pixelSize: tile.width / 2; font.bold: true }
    Image { id: image; anchors.fill: parent; source: tile.picture; visible: tile.shown; opacity: tile.dim ? 0.4 : 1
            fillMode: Image.PreserveAspectFit; smooth: true; sourceSize.width: 136; sourceSize.height: 136 }
}

import QtQuick 2.0

Item {
    id: header
    property var store
    property real u: store.u
    height: store.compact ? 86 * u : 174 * u
    Banner { anchors.fill: parent; store: header.store; visible: !header.store.compact }
    Row {
        visible: header.store.compact
        anchors.verticalCenter: parent.verticalCenter
        x: 28 * header.u
        spacing: 16 * header.u
        Image { width: 60 * header.u; height: width; source: "logo.png"; smooth: true }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "App Store"; color: plane.storeColors.text; font.pixelSize: 34 * header.u; font.bold: true
        }
    }
}

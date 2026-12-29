import QtQuick 2.0

Rectangle {
    id: icon
    property real u: 1
    property string glyph: "info"
    property bool active: true
    signal clicked()
    objectName: glyph === "info" ? "infoIcon" : "refreshIcon"
    width: 56 * u; height: width; radius: width / 2
    color: touch.pressed ? plane.storeColors.tonal : plane.storeColors.card
    border.width: 1; border.color: plane.storeColors.line
    Image {
        anchors.centerIn: parent
        width: 29 * icon.u; height: width; smooth: true
        source: plane.iconFile(icon.glyph)
        opacity: icon.active ? 1 : 0.42
    }
    MouseArea { id: touch; anchors.fill: parent; enabled: icon.active; onClicked: icon.clicked() }
}

import QtQuick 2.0

Rectangle {
    id: button
    property real u: 1
    property string label: ""
    property string icon: ""
    property string kind: "filled"
    property color ink: !active ? plane.storeColors.text3 : kind === "tonal" || kind === "text" ? plane.storeColors.onTonal
                        : kind === "good" ? plane.storeColors.onGood : kind === "danger" ? plane.storeColors.onDanger
                        : kind === "red" || kind === "destructive" ? plane.storeColors.onRed : plane.storeColors.onPrimary
    property real textSize: 24
    property bool active: true
    property bool flat: kind === "text" || kind === "destructive"
    signal clicked()

    radius: flat ? 0 : height / 2
    color: flat ? "transparent" : !active ? plane.storeColors.disabled : kind === "tonal" ? plane.storeColors.tonal
           : kind === "good" ? plane.storeColors.good : kind === "danger" ? plane.storeColors.danger : kind === "red" ? plane.storeColors.red : plane.storeColors.primary
    Rectangle {
        anchors.fill: parent; radius: parent.radius; color: button.ink
        opacity: touch.pressed ? 0.13 : 0
        Behavior on opacity { NumberAnimation { duration: 100 } }
    }
    Row {
        anchors.centerIn: parent
        spacing: 8 * button.u
        Image {
            id: symbol
            anchors.verticalCenter: parent.verticalCenter
            width: button.textSize * button.u; height: width; smooth: true
            visible: button.icon !== ""; source: button.icon; opacity: button.active ? 1 : 0.45
        }
        Text {
            textFormat: Text.PlainText; visible: button.label !== ""
            width: Math.min(implicitWidth, button.width - (symbol.visible ? symbol.width + 20 * button.u : 14 * button.u))
            elide: Text.ElideRight; text: button.label; color: button.ink
            font.pixelSize: button.textSize * button.u; font.bold: button.active && button.kind !== "text"
        }
    }
    MouseArea {
        id: touch
        property var at: ({ "x": 0, "y": 0 })
        anchors.fill: parent; enabled: button.active
        onPressed: at = mapToItem(null, mouse.x, mouse.y)
        onClicked: {
            var p = mapToItem(null, mouse.x, mouse.y)
            if (Math.abs(p.x - at.x) < 30 * u && Math.abs(p.y - at.y) < 30 * u) button.clicked()
        }
    }
}

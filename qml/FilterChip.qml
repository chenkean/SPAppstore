// SPAppstore - a filter of a list, beside its search: filled and with a tick while it is on. It does not change by itself.
import QtQuick 2.0
import "Material.js" as M

Rectangle {
    id: filter
    property real u: 1
    property string text: ""
    property string label: text
    property bool on: false
    signal clicked()

    width: name.width + 82 * u; height: 72 * u; radius: height / 2
    color: on ? M.tonal : "transparent"; border.color: M.text3; border.width: on ? 0 : Math.max(1, 1.5 * u)
    Rectangle { anchors.fill: parent; radius: parent.radius; color: M.onTonal; opacity: touch.pressed ? 0.18 : 0
                Behavior on opacity { NumberAnimation { duration: 140 } } }
    Image { x: 20 * u; anchors.verticalCenter: parent.verticalCenter; width: 28 * u; height: 28 * u; smooth: true; visible: filter.on; source: "icon-tick.png" }
    Text { id: name; x: filter.on ? 56 * u : (parent.width - width) / 2; anchors.verticalCenter: parent.verticalCenter
           textFormat: Text.PlainText; text: filter.text; color: filter.on ? M.onTonal : M.text2; font.pixelSize: 24 * u }
    MouseArea { id: touch; anchors.fill: parent; onClicked: filter.clicked() }
}

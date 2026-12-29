// SPAppstore - the versions of an app, or of Homebrew itself, to go back to an older one (or forward again).
import QtQuick 2.0

Rectangle {
    id: versions
    property var store                            // Store.qml: the state, and what can be asked of it
    property real u: store.u
    property var about: ({ "name": "", "code": 0, "list": [], "path": "", "self": false })

    visible: false
    color: plane.storeColors.scrim
    function open(what) { about = what; list.positionViewAtBeginning(); visible = true }

    MouseArea { anchors.fill: parent; onClicked: versions.visible = false }
    Rectangle {
        anchors.centerIn: parent; width: parent.width - 80 * u
        height: Math.min(parent.height - 24 * u, 224 * u + list.contentHeight)
        radius: 28 * u; color: plane.storeColors.dialog
        MouseArea { anchors.fill: parent }        // a touch on the box does not close it
        Text { textFormat: Text.PlainText; id: title; x: 28 * u; y: 24 * u; width: parent.width - 56 * u; elide: Text.ElideRight
               text: "选择版本"; color: plane.storeColors.text; font.pixelSize: 30 * u; font.bold: true }
        Text { textFormat: Text.PlainText; id: name; anchors.top: title.bottom; anchors.topMargin: 6 * u; x: 28 * u; width: parent.width - 56 * u; elide: Text.ElideRight
               text: versions.about.name; color: plane.storeColors.text2; font.pixelSize: 22 * u }
        ListView {
            id: list
            anchors.top: name.bottom; anchors.topMargin: 16 * u; anchors.bottom: close.top; anchors.bottomMargin: 16 * u
            x: 28 * u; width: parent.width - 56 * u; clip: true; spacing: 10 * u
            model: versions.about.list
            delegate: StoreButton {
                property bool current: modelData.versionCode === versions.about.code
                u: versions.u
                width: list.width; height: 66 * u; kind: current ? "filled" : "tonal"
                label: modelData.version + (current ? "（已安装）" : modelData.supported ? "" : "（不兼容本机）")
                textSize: 24
                active: current || (modelData.supported && !store.busy)
                onClicked: { versions.visible = false; if (!current) store.changeVersion(versions.about, modelData) }
            }
        }
        StoreButton {
            id: close
            u: versions.u
            anchors.bottom: parent.bottom; anchors.bottomMargin: 24 * u; anchors.right: parent.right; anchors.rightMargin: 28 * u
            width: 128 * u; height: 64 * u; kind: "text"
            label: "取消"
            onClicked: versions.visible = false
        }
    }
}

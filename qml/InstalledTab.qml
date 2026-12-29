// SPAppstore - the apps the Store has installed.
import QtQuick 2.0
import "Material.js" as M
import "i18n.js" as I18n

SwipeList {
    id: tabList
    signal versionsAsked(var item)
    rows: store.installed
    delegate: Rectangle {
        id: row
        property bool auto: store.st && parseInt(store.st.autostart) === parseInt(modelData.id)      // it is the one that starts with the car
        property bool leaves: store.removing !== "" && parseInt(store.removing) === parseInt(modelData.id)       // it is being removed
        property bool open: store.details && tabList.opened === modelData.id
        property real full: 180 * u + (open ? more.height + 24 * u : 0)
        x: tabList.rowX; width: tabList.width; height: full; radius: 24 * u; color: M.card; clip: true
        Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Rectangle { anchors.fill: parent; radius: parent.radius; color: M.primary; opacity: touch.pressed ? 0.08 : 0
                    Behavior on opacity { NumberAnimation { duration: 140 } } }
        MouseArea { id: touch; property string label: I18n.tr("Details of ", store.lang) + modelData.name; visible: store.details; width: parent.width; height: 180 * u; onClicked: tabList.toggle(modelData.id, row) }
        Chevron { u: store.u; visible: store.details; open: row.open; anchors.right: parent.right; anchors.rightMargin: 36 * u; y: 24 * u }
        AppDetails {
            id: more
            u: store.u
            visible: row.open
            x: 24 * u; y: 180 * u; width: parent.width - 48 * u
            facts: row.open ? store.factsOf(store.listedAs(modelData), modelData, true) : []
        }
        LetterIcon { u: store.u; x: 20 * u; y: 16 * u; picture: store.pictureOf(modelData); name: modelData.name; appId: modelData.id }
        Text { id: title; x: 106 * u; y: 12 * u; width: Math.min(implicitWidth, parent.width - (store.details ? 196 : 138) * u - versionChip.width); elide: Text.ElideRight
               textFormat: Text.PlainText; text: modelData.name; color: M.text; font.pixelSize: 29 * u; font.bold: true }
        VersionChip { id: versionChip; u: store.u; x: title.x + title.width + 12 * u; anchors.verticalCenter: title.verticalCenter; version: modelData.version }
        Text { x: 106 * u; y: 56 * u; width: parent.width - (store.details ? 184 : 126) * u; elide: Text.ElideMiddle
               text: modelData.id + "  |  " + (modelData.repoLabel ? modelData.repoLabel : modelData.repo); color: M.text2; font.pixelSize: 20 * u }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 18 * u; y: 96 * u; spacing: 10 * u
            StoreButton {                         // not offered any more: only there to switch it off where it is on
                u: store.u
                visible: row.auto
                width: 230 * u; height: 72 * u; textSize: 24; kind: "filled"
                label: "Starts with car"
                active: store.online
                onClicked: store.act("/api/autostart?id=0")
            }
            StoreButton {                         // only where there is something to choose
                u: store.u
                visible: store.versionsOf(modelData) !== null
                width: 72 * u; height: 72 * u; kind: "tonal"
                label: "Versions"; icon: "icon-versions.png"
                active: !store.busy
                onClicked: tabList.versionsAsked(modelData)
            }
            StoreButton {
                u: store.u
                visible: !row.leaves
                width: 72 * u; height: 72 * u; kind: "red"
                label: "Uninstall"; icon: "icon-remove.png"
                active: store.canRemove && store.removing === ""
                onClicked: store.uninstall(modelData)
            }
            ProgressRing { u: store.u; visible: row.leaves; width: 72 * u; height: 72 * u; label: "Uninstalling"; picture: "icon-remove.png" }
        }
    }
    Text {
        visible: store.online && store.installed.length === 0
        x: tabList.rowX; width: tabList.width; wrapMode: Text.WordWrap; color: M.text2; font.pixelSize: 26 * u
        text: I18n.tr("Nothing installed by the Store yet. Apps that came with the unit are not listed here and are never changed.", store.lang)
    }
}

// SPAppstore - what the Store found out about this unit: opened with the "i" in the header.
import QtQuick 2.0
import "Material.js" as M
import "i18n.js" as I18n

Rectangle {
    id: info
    property var store                            // Store.qml: the state, and what can be asked of it
    property real u: store.u
    property var s: store.st ? store.st : ({})
    property var lines: [[I18n.tr("IHU version", store.lang), s.ihu ? s.ihu.replace(", ", I18n.tr(" or ", store.lang)) : I18n.tr("not known", store.lang)],
                         [I18n.tr("Board", store.lang), s.board ? s.board : I18n.tr("not known", store.lang)],
                         [I18n.tr("Homebrew version", store.lang), s.version ? s.version : I18n.tr("service not running", store.lang)],
                         [I18n.tr("Free storage", store.lang), s.freeMb >= 0 ? s.freeMb + I18n.tr(" MB", store.lang) : I18n.tr("not known", store.lang)]]

    visible: false
    color: M.scrim
    signal logsAsked()
    signal versionsAsked()
    signal shareAsked()
    function open() { visible = true }

    MouseArea { anchors.fill: parent; onClicked: info.visible = false }
    Rectangle {
        anchors.centerIn: parent; width: parent.width - 80 * u; height: body.height + 56 * u; radius: 28 * u; color: M.dialog
        MouseArea { anchors.fill: parent }        // a touch on the box does not close it
        Column {
            id: body
            x: 28 * u; y: 28 * u; width: parent.width - 56 * u; spacing: 18 * u
            Text { text: I18n.tr("About this unit", store.lang); color: M.text; font.pixelSize: 34 * u }
            Repeater {
                model: info.lines
                Item {
                    width: body.width; height: 34 * u
                    Text { text: modelData[0]; color: M.text2; font.pixelSize: 24 * u }
                    Text { x: 230 * u; width: parent.width - x; elide: Text.ElideRight; text: modelData[1]; color: M.text; font.pixelSize: 24 * u }
                }
            }
            StoreButton {                         // they were shared by another version than this one: once more, if the user likes to
                u: info.u
                visible: store.telemetry !== null && store.telemetry.again === true
                width: parent.width; height: 72 * u; kind: "tonal"
                label: I18n.tr("Share car metrics again", store.lang)
                onClicked: { info.visible = false; info.shareAsked() }
            }
            Row {
                anchors.right: parent.right; spacing: 8 * u
                StoreButton {                     // the log files, and saving them to a USB stick
                    u: info.u
                    width: 130 * u; height: 72 * u; kind: "tonal"
                    label: I18n.tr("Logs", store.lang)
                    onClicked: { info.visible = false; info.logsAsked() }
                }
                StoreButton {                     // going back to an older Homebrew, where its update source lists some
                    u: info.u
                    visible: store.ownVersions !== null
                    width: 160 * u; height: 72 * u; kind: "tonal"
                    label: I18n.tr("Versions", store.lang)
                    active: !store.busy
                    onClicked: { info.visible = false; info.versionsAsked() }
                }
                StoreButton {
                    u: info.u
                    width: 130 * u; height: 72 * u
                    label: I18n.tr("Close", store.lang)
                    onClicked: info.visible = false
                }
            }
        }
    }
}

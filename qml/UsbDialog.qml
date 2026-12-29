// SPAppstore - the VBFs on a USB stick, folder by folder: what is in them, and a button to install each.
// The service reads the stick (core/store/usb.c). While none is found this looks again every few seconds.
import QtQuick 2.0
import "Material.js" as M
import "i18n.js" as I18n

Rectangle {
    id: dialog
    property var store                            // Store.qml: the state, and what can be asked of it
    property real u: store.u
    property var usb: store.usb ? store.usb : ({ "stick": false, "looking": false, "look": 0, "more": 0, "dir": "", "folders": [], "files": [] })
    property var files: []                        // the rows: the folders first
    property string filesKey: ""
    property bool fresh: false                    // what is shown was read since this was opened
    onUsbChanged: {                               // only when it is another list: the rows and their pictures stay
        if (!usb.looking && usb.look !== askedAt) fresh = true
        var k = JSON.stringify([usb.dir, usb.folders, usb.files]), moved = usb.dir !== dir
        if (k === filesKey) return
        filesKey = k
        dir = usb.dir
        files = usb.folders.map(function (name, i) {
            return { "n": i, "state": "folder", "name": name, "file": name, "id": "", "version": "", "size": 0, "icon": "", "problem": "", "conflict": "", "supported": true, "self": false }
        }).concat(usb.files)
        if (moved) list.positionViewAtBeginning()
    }
    property string dir: ""                       // the folder shown, "" for the top
    property real askedAt: 0

    visible: false
    color: M.scrim
    function open() { fresh = false; visible = true; look() }
    function look(where) { askedAt = usb.look; store.act("/api/usb/look" + (where ? where : "")) }
    function enter(f) { if (!usb.looking) look("?look=" + usb.look + "&open=" + f.n) }
    Timer { interval: 4000; repeat: true; running: dialog.visible && dialog.fresh && dialog.files.length === 0 && !store.busy
            onTriggered: if (!dialog.usb.looking) store.act("/api/usb/look") }

    function about(f) {
        return f.state === "folder" ? I18n.tr("Folder", store.lang) : f.state === "bad" ? f.problem
             : !f.supported ? I18n.tr("Your IHU is not supported for this application", store.lang)
             : f.state === "foreign" ? I18n.tr("Already on the unit, not installed by Homebrew, which leaves it alone.", store.lang)
             : f.state === "conflict" ? I18n.tr("Conflicts with ", store.lang) + f.conflict + I18n.tr(", which is installed: both have the same ID.", store.lang)
             : f.state === "update" || f.state === "older" ? I18n.tr("Version ", store.lang) + f.installedVersion + I18n.tr(" is installed.", store.lang)
             : f.state === "installed" ? I18n.tr("This version is installed.", store.lang) : I18n.tr("Not installed yet.", store.lang)
    }

    MouseArea { anchors.fill: parent; onClicked: dialog.visible = false }
    Rectangle {
        id: box
        anchors.centerIn: parent; width: parent.width - 40 * u; height: parent.height - 40 * u
        radius: 28 * u; color: M.dialog
        MouseArea { anchors.fill: parent }        // a touch on the box does not close it
        Text { id: title; x: 28 * u; y: 32 * u; width: parent.width - 420 * u; elide: Text.ElideRight
               text: I18n.tr("Install from USB", store.lang); color: M.text; font.pixelSize: 34 * u }
        Text { objectName: "usbDir"; visible: dialog.dir !== ""; anchors.top: title.bottom; anchors.topMargin: 2 * u; x: 28 * u; width: parent.width - 56 * u; elide: Text.ElideLeft
               text: dialog.dir.split("\\").join(" / "); color: M.primary; font.pixelSize: 22 * u }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 24 * u; y: 20 * u; spacing: 10 * u
            StoreButton {
                u: dialog.u
                visible: dialog.dir !== ""
                width: 120 * u; height: 72 * u; kind: "tonal"
                label: I18n.tr("Back", store.lang)
                active: store.online && !dialog.usb.looking
                onClicked: dialog.look("?up=1")
            }
            StoreButton {
                u: dialog.u
                width: 72 * u; height: 72 * u; kind: "tonal"
                label: I18n.tr("Look again", store.lang); icon: "icon-refresh.png"
                active: store.online && !dialog.usb.looking
                onClicked: { dialog.fresh = false; dialog.look() }
            }
            StoreButton {
                u: dialog.u
                width: 150 * u; height: 72 * u; kind: "text"
                label: I18n.tr("Close", store.lang)
                onClicked: dialog.visible = false
            }
        }
        Text {
            objectName: "usbSaid"
            anchors.top: title.bottom; anchors.topMargin: 44 * u; x: 28 * u; width: parent.width - 56 * u; wrapMode: Text.WordWrap
            visible: !dialog.fresh || dialog.files.length === 0; color: M.text2; font.pixelSize: 26 * u
            text: !dialog.fresh ? I18n.tr("Reading the USB stick...", store.lang)
                  : dialog.dir !== "" ? I18n.tr("There are no .vbf files and no folders in here.", store.lang)
                  : !dialog.usb.stick ? I18n.tr("No USB stick found. Plug one in: its .vbf files and folders are listed here after a few seconds.", store.lang)
                                      : I18n.tr("There are no .vbf files on the USB stick, and no folders.", store.lang)
        }
        ListView {
            id: list
            visible: dialog.fresh
            anchors.top: title.bottom; anchors.topMargin: 36 * u; anchors.bottom: parent.bottom; anchors.bottomMargin: 24 * u
            x: 20 * u; width: parent.width - 40 * u; clip: true; spacing: 12 * u
            model: dialog.files
            delegate: Rectangle {
                id: row
                property bool folder: modelData.state === "folder"
                property bool usable: modelData.state !== "bad" && modelData.state !== "foreign" && modelData.supported
                width: list.width; height: (folder ? 108 : 160) * u; radius: 24 * u; color: usable ? M.card : "#18191a"
                MouseArea { anchors.fill: parent; enabled: row.folder; onClicked: dialog.enter(modelData) }
                Item {                            // a drawn folder
                    visible: row.folder
                    x: 18 * u; y: 20 * u; width: 68 * u; height: 68 * u
                    Rectangle { x: 6 * u; y: 10 * u; width: 28 * u; height: 20 * u; radius: 5 * u; color: M.primary }
                    Rectangle { x: 6 * u; y: 18 * u; width: 56 * u; height: 40 * u; radius: 5 * u; color: M.primary }
                }
                LetterIcon { visible: !row.folder; u: dialog.u; x: 18 * u; y: 20 * u; picture: store.pictureOf(modelData); name: modelData.name; appId: modelData.id; dim: !row.usable }
                Text { x: 102 * u; y: (row.folder ? 34 : 12) * u; width: parent.width - 306 * u; elide: Text.ElideRight
                       text: modelData.name; color: row.usable ? M.text : M.text3; font.pixelSize: 29 * u }
                Text { visible: !row.folder; x: 102 * u; y: 52 * u; width: parent.width - 306 * u; elide: Text.ElideMiddle
                       text: (modelData.version !== "" ? modelData.version + I18n.tr("  |  ", store.lang) : "") + store.sizeText(modelData.size) + (modelData.name !== modelData.file ? I18n.tr("  |  ", store.lang) + modelData.file : "")
                       color: row.usable ? M.text2 : "#6b6e6d"; font.pixelSize: 20 * u }
                Text { visible: !row.folder; x: 102 * u; y: 82 * u; width: parent.width - 306 * u; height: 70 * u; wrapMode: Text.WordWrap
                       maximumLineCount: 2; elide: Text.ElideRight
                       text: dialog.about(modelData); color: modelData.state === "bad" ? M.danger : M.text2; font.pixelSize: 21 * u }
                StoreButton {
                    u: dialog.u
                    anchors.right: parent.right; anchors.rightMargin: 16 * u; anchors.verticalCenter: parent.verticalCenter
                    width: 176 * u; height: 72 * u; textSize: 24
                    kind: modelData.state === "update" ? "good" : modelData.state === "available" || modelData.state === "conflict" ? "filled" : "tonal"
                    label: row.folder ? I18n.tr("Open", store.lang) : !row.usable ? I18n.tr("Not usable", store.lang) : modelData.state === "update" ? I18n.tr("Update", store.lang) : modelData.state === "older" ? I18n.tr("Go back", store.lang)
                           : modelData.state === "installed" ? (modelData.self ? I18n.tr("Installed", store.lang) : I18n.tr("Reinstall", store.lang)) : I18n.tr("Install", store.lang)
                    active: row.folder ? !dialog.usb.looking : row.usable && store.canRemove && !(modelData.self && modelData.state === "installed")
                    onClicked: { if (row.folder) dialog.enter(modelData); else store.installUsb(modelData) }
                }
            }
            footer: Text { width: list.width; height: dialog.usb.more > 0 ? 60 * u : 0; visible: dialog.usb.more > 0; verticalAlignment: Text.AlignVCenter
                           text: I18n.tr("and ", store.lang) + dialog.usb.more + I18n.tr(" more, which are not shown", store.lang); color: M.text2; font.pixelSize: 21 * u }
        }
    }
}

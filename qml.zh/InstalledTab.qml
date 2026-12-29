import QtQuick 2.0

SwipeList {
    id: tabList
    signal versionsAsked(var item)
    model: store.installed
    delegate: StoreRow {
        id: cell
        list: tabList; position: index
        LetterIcon {
            u: cell.u; x: cell.inset; width: cell.iconSize; anchors.verticalCenter: parent.verticalCenter
            picture: store.pictureOf(modelData); name: modelData.name; appId: modelData.id
        }
        Column {
            x: cell.labelX; width: actions.x - x - 14 * cell.u; spacing: 5 * cell.u
            anchors.verticalCenter: parent.verticalCenter
            Text {
                width: parent.width; textFormat: Text.PlainText; elide: Text.ElideRight
                text: modelData.name; color: plane.storeColors.text; font.pixelSize: 26 * cell.u; font.bold: true
            }
            Text {
                width: parent.width; textFormat: Text.PlainText; elide: Text.ElideRight
                text: modelData.version + "  ·  内置应用中心"; color: plane.storeColors.text2; font.pixelSize: 19 * cell.u
            }
            Text {
                width: parent.width; textFormat: Text.PlainText; elide: Text.ElideMiddle
                text: modelData.id; color: plane.storeColors.text3; font.pixelSize: 17 * cell.u
            }
        }
        Row {
            id: actions
            anchors.right: parent.right; anchors.rightMargin: cell.inset
            anchors.verticalCenter: parent.verticalCenter; spacing: 12 * cell.u
            StoreButton {
                u: cell.u
                visible: store.versionsOf(modelData) !== null
                width: 100 * cell.u; height: (store.widget ? 60 : 52) * cell.u; textSize: 22
                kind: "tonal"; label: "版本"; active: !store.busy
                onClicked: tabList.versionsAsked(modelData)
            }
            StoreButton {
                u: cell.u
                width: 100 * cell.u; height: (store.widget ? 60 : 52) * cell.u; textSize: 22
                kind: "red"; label: "卸载"; active: store.canRemove
                onClicked: store.ask("卸载 " + modelData.name + "？", "将删除此应用及其保存的数据，无法撤销。",
                                     "/api/uninstall?id=" + modelData.id, "正在卸载 " + modelData.name)
            }
        }
    }
    EmptyList {
        anchors.fill: parent; u: tabList.u
        visible: store.online && store.installed.length === 0
        title: "暂无已安装应用"
        detail: "这里只显示通过商店安装的应用。"
    }
}

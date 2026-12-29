import QtQuick 2.0

SwipeList {
    id: tabList
    model: store.apps
    pullEnabled: true
    onPullRefresh: store.refreshNow()
    function emptyReason(sources) {
        for (var i=0; i<sources.length; ++i)
            if (sources[i].on && sources[i].error) return sources[i].error
        return "下拉列表或点按刷新按钮，重新获取应用。"
    }
    Rectangle {
        z: 20; visible: tabList.pulling
        x: (tabList.width - width) / 2
        y: Math.max(2, (tabList.pullDistance - height) / 2)
        width: 200 * u; height: 46 * u; radius: height / 2
        color: tabList.pullReady ? plane.storeColors.primary : plane.storeColors.tonal
        Text {
            anchors.centerIn: parent; color: tabList.pullReady ? plane.storeColors.onPrimary : plane.storeColors.onTonal
            font.pixelSize: 20 * u; text: tabList.pullReady ? "松开立即刷新" : "向下拉动刷新"
        }
    }
    delegate: StoreRow {
        id: appRow
        list: tabList; position: index
        property bool unsupported: modelData.supported === false && modelData.state !== "self"
        property bool updatable: modelData.state === "update"
        property string summary: unsupported ? (store.st && store.st.ihu ? "此应用不支持当前车机" : "无法读取车机版本，暂时无法安装。")
            : modelData.state === "foreign" ? "车机上已有同包名应用，商店会保留原有安装。"
            : modelData.state === "self" ? "这是 App Store 本身。" : modelData.summary
        LetterIcon {
            u: appRow.u; x: appRow.inset; width: appRow.iconSize
            anchors.verticalCenter: parent.verticalCenter
            picture: store.pictureOf(modelData); name: modelData.name; appId: modelData.id; dim: appRow.unsupported
        }
        Column {
            x: appRow.labelX; width: action.x - x - 14 * appRow.u
            anchors.verticalCenter: parent.verticalCenter
            spacing: (store.widget ? 1 : 3) * appRow.u
            Text {
                width: parent.width; textFormat: Text.PlainText; elide: Text.ElideRight
                text: modelData.name; color: appRow.unsupported ? plane.storeColors.text3 : plane.storeColors.text
                font.pixelSize: 26 * appRow.u; font.bold: true
            }
            Text {
                width: parent.width; textFormat: Text.PlainText; elide: Text.ElideRight
                visible: text !== ""; text: appRow.summary
                wrapMode: Text.Wrap; maximumLineCount: store.widget ? 1 : 2
                color: appRow.unsupported ? plane.storeColors.text3 : plane.storeColors.text2; font.pixelSize: 20 * appRow.u
            }
            Text {
                width: parent.width; textFormat: Text.PlainText; elide: Text.ElideRight
                text: modelData.version + "  ·  " + store.sizeText(modelData.size)
                      + (modelData.ihu ? "  ·  IHU " + modelData.ihu : "")
                      + (modelData.author ? "  ·  " + modelData.author : "")
                color: plane.storeColors.text3; font.pixelSize: 17 * appRow.u
            }
        }
        StoreButton {
            id: action
            property bool canInstall: !appRow.unsupported && (modelData.state === "available" || appRow.updatable)
            u: appRow.u
            anchors.right: parent.right; anchors.rightMargin: appRow.inset
            anchors.verticalCenter: parent.verticalCenter
            width: (label.length > 3 ? 144 : 112) * appRow.u
            height: (store.widget ? 60 : 52) * appRow.u; textSize: 22
            kind: appRow.updatable ? "filled" : "tonal"
            label: modelData.state === "installed" ? "已安装" : appRow.unsupported ? "不兼容"
                   : modelData.state === "available" ? "安装" : appRow.updatable ? "更新" : "暂不可用"
            active: canInstall && !store.busy
            onClicked: store.ask((modelData.state === "update" ? "更新 " : "安装 ") + modelData.name + (modelData.name.slice(-(modelData.version.length+1)) === " " + modelData.version ? "" : " · " + modelData.version) + "？",
                                 "来源　内置应用中心" + (modelData.madeFor === false ? "\n\n此应用不适用于当前车机" + (store.st.ihu ? " " + store.st.ihu.replace(", ", " 或 ") : "") + "，可能无法运行或影响系统稳定性。" : "")
                                 + "\n\n应用拥有较高的车机访问权限，\n请仅安装来源可信的应用。",
                                 "/api/install?repo=" + modelData.repo + "&id=" + modelData.id,
                                 (modelData.state === "update" ? "正在更新 " : "正在安装 ") + modelData.name)
        }
    }
    EmptyList {
        anchors.fill: parent; u: tabList.u
        visible: store.online && store.apps.length === 0 && store.jobText() === "" && !tabList.pulling
        title: store.netError() !== "" ? "无法获取应用" : "暂无可用应用"
        detail: store.netError() !== "" ? "请检查连接后下拉刷新。" : tabList.emptyReason(store.repos)
    }
}

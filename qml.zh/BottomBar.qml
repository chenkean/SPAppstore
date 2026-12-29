import QtQuick 2.0

Rectangle {
    id: bar
    property var store
    property real u: store.u
    property bool pending: !!(store.online && store.st && store.st.restartNeeded)
    visible: !store.compact
    height: visible ? 82 * u : 0
    color: plane.storeColors.surface
    Rectangle { width: parent.width; height: 1; color: plane.storeColors.line }
    StoreButton {
        u: bar.u; visible: store.canFullScreen
        anchors.left: parent.left; anchors.leftMargin: store.pageInset
        anchors.verticalCenter: parent.verticalCenter
        width: 156 * bar.u; height: 60 * bar.u; textSize: 23
        kind: "tonal"; label: "全屏"; icon: plane.iconFile("expand")
        onClicked: store.fullScreenAsked()
    }
    Row {
        visible: !store.canFullScreen
        x: store.pageInset + 4 * bar.u; spacing: 10 * bar.u
        anchors.verticalCenter: parent.verticalCenter
        Image {
            visible: !bar.pending && status.text !== ""
            source: plane.iconFile("drive"); smooth: true; width: 25 * bar.u; height: width
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            id: status
            textFormat: Text.PlainText
            text: bar.pending ? "重启后更新车机应用列表" :
                  store.online && store.st && store.st.freeMb >= 0 ? "可用空间  " + store.st.freeMb + " MB" : ""
            color: bar.pending ? plane.storeColors.onWarnCard : plane.storeColors.text2
            font.pixelSize: 20 * bar.u
        }
    }
    StoreButton {
        id: restart
        objectName: "restartButton"
        u: bar.u
        anchors.right: parent.right; anchors.rightMargin: store.pageInset
        anchors.verticalCenter: parent.verticalCenter
        width: 170 * bar.u; height: 58 * bar.u; textSize: 22
        label: "重启车机"
        icon: bar.pending ? "" : plane.iconFile("power")
        kind: bar.pending ? "filled" : "tonal"
        active: store.restartReady
        onClicked: store.askRestart()
    }
}

import QtQuick 2.0

Item {
    id: bar
    property var store
    property real u: store.u
    property int current: store.tabs.indexOf(store.tab)
    signal infoAsked()
    height: (store.widget ? 80 : 66) * u
    Rectangle {
        id: rail
        anchors.left: parent.left
        anchors.right: appearance.left
        anchors.rightMargin: 16 * bar.u
        anchors.verticalCenter: parent.verticalCenter
        height: refresh.height
        radius: 18 * bar.u
        color: plane.storeColors.raised
        Rectangle {
            id: selected
            x: 4 * bar.u + bar.current * width
            width: (rail.width - 8 * bar.u) / 2
            height: rail.height - 8 * bar.u
            y: 4 * bar.u
            radius: 14 * bar.u
            color: plane.storeColors.selection
            Rectangle {
                anchors.fill: parent; anchors.topMargin: 2 * bar.u; anchors.bottomMargin: -2 * bar.u
                radius: parent.radius; z: -1; color: "#150C284F"
            }
            Behavior on x { NumberAnimation { duration: 185; easing.type: Easing.OutCubic } }
        }
        Row {
            x: 4 * bar.u
            Repeater {
                model: ["全部应用", "已安装"]
                Item {
                    id: segment
                    property bool chosen: index === bar.current
                    width: selected.width; height: rail.height
                    Row {
                        anchors.centerIn: parent; spacing: 10 * bar.u
                        Image {
                            width: 23 * bar.u; height: width; smooth: true
                            anchors.verticalCenter: parent.verticalCenter
                            source: plane.iconFile((index === 0 ? "grid" : "checked") + (segment.chosen ? "" : "-off"))
                        }
                        Text {
                            text: modelData; font.pixelSize: 22 * bar.u; font.bold: segment.chosen
                            color: segment.chosen ? plane.storeColors.primary : plane.storeColors.text2
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: { store.tab = store.tabs[index]; store.notice = "" }
                    }
                }
            }
        }
    }
    InfoButton {
        id: appearance
        objectName: "appearanceButton"
        u: bar.u; width: refresh.width
        glyph: "appearance"
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: refresh.left; anchors.rightMargin: 12 * bar.u
        onClicked: plane.toggleAppearance()
    }
    InfoButton {
        id: refresh
        u: bar.u; glyph: "refresh"; width: (store.widget ? 64 : 56) * bar.u
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: info.left; anchors.rightMargin: 12 * bar.u
        active: store.online && !store.busy && store.restartPhase === 0
        onClicked: store.refreshNow()
    }
    InfoButton {
        id: info
        u: bar.u; width: refresh.width
        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
        onClicked: bar.infoAsked()
    }
}

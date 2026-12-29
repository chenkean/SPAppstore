// A decorative banner only. The car owns touches above touchY.
import QtQuick 2.0

Item {
    id: banner
    property var store
    property real scaleUnit: width / 748
    property bool homePanel: false
    property int updates: {
        var total = 0
        for (var i = 0; i < store.apps.length; ++i)
            if (store.apps[i].state === "update") ++total
        return total
    }
    clip: true
    Image {
        source: plane.nightMode ? "sky-night.png" : "sky.png"
        width: banner.width
        height: Math.max(banner.height, 174 * banner.scaleUnit)
        anchors.bottom: parent.bottom
        smooth: true
    }
    Column {
        id: labels
        x: 32 * banner.scaleUnit
        width: banner.width * 0.51
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: (banner.homePanel ? 22 : -1) * banner.scaleUnit
        spacing: 6 * banner.scaleUnit
        Text {
            objectName: "bannerTitle"
            textFormat: Text.PlainText
            text: "App Store"
            font.pixelSize: 46 * banner.scaleUnit
            font.bold: true
            color: plane.storeColors.text
        }
        Text {
            width: parent.width
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: !store.online ? "正在连接商店服务…"
                : store.apps.length + " 款应用  ·  " + store.installed.length + " 款已安装"
                  + (banner.updates ? "  ·  " + banner.updates + " 款可更新" : "")
            font.pixelSize: (text.length > 29 ? 18 : 20) * banner.scaleUnit
            color: plane.storeColors.text2
        }
    }
}

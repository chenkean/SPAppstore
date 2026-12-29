// SPAppstore - the lines above the lists: what is going on, and what needs an answer.
import QtQuick 2.0

Column {
    property var store                            // Store.qml: the state, and what can be asked of it
    property real u: store.u

    spacing: 10 * u
    Rectangle {                           // 3.1 or 3.2?
        visible: store.online && store.ihuOpen && (store.ihuAsk || store.st.ihu === store.st.ihuCan)
        width: parent.width; height: ihuText.height + 112 * u; radius: 20 * u; color: plane.storeColors.card
        Text { textFormat: Text.PlainText;
            id: ihuText
            x: 24 * u; y: 14 * u; width: parent.width - 48 * u; wrapMode: Text.Wrap
            color: plane.storeColors.text; font.pixelSize: 24 * u
            text: "请选择车机版本。IHU 3.1 仅见于早期 90 系车型，请按实际硬件选择。"
                  + (store.st && store.st.board ? "\n主板 " + store.st.board : "")
        }
        Row {
            anchors.bottom: parent.bottom; anchors.bottomMargin: 14 * u; x: 24 * u; spacing: 14 * u
            Repeater {
                model: ["3.1", "3.2"]
                StoreButton {
                    u: store.u
                    width: 180 * u; height: 64 * u
                    kind: (store.st && store.st.ihu === modelData) ? "good" : "filled"
                    label: "车机 " + modelData
                    onClicked: { store.ihuAsk = false; store.act("/api/ihu?version=" + modelData) }
                }
            }
        }
    }
    Rectangle {                           // offline: the reason, and the switch for the unit's firewall
        visible: store.online && store.netError() !== "" && !store.busy
        width: parent.width; height: Math.max(netText.height, 60 * u) + 24 * u; radius: 20 * u; color: plane.storeColors.errorCard
        Text { textFormat: Text.PlainText;
            id: netText
            x: 24 * u; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 48 * u
            wrapMode: Text.Wrap; color: plane.storeColors.danger; font.pixelSize: 22 * u; text: store.netError()
        }
    }
    Rectangle {
        visible: store.online && store.upd.pending
        width: parent.width; height: pendingText.height + 24 * u; radius: 20 * u; color: plane.storeColors.warnCard
        Text { textFormat: Text.PlainText;
            id: pendingText
            x: 24 * u; y: 12 * u; width: parent.width - 48 * u; wrapMode: Text.Wrap
            color: plane.storeColors.onWarnCard; font.pixelSize: 24 * u
            text: "部分更新将在下次启动商店时继续。"
        }
    }
    Rectangle {
        visible: store.jobText() !== ""
        width: parent.width; height: 56 * u; radius: 18 * u; color: plane.storeColors.card
        Rectangle {
            height: parent.height; radius: 20 * u; color: plane.storeColors.tonal
            width: (store.st && store.st.job.total > 0) ? parent.width * Math.min(1, store.st.job.done / store.st.job.total) : 0
        }
        Text { textFormat: Text.PlainText; x: 24 * u; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 48 * u; elide: Text.ElideRight
               text: store.jobText(); color: plane.storeColors.text; font.pixelSize: 24 * u }
    }
    Text { textFormat: Text.PlainText;
        visible: store.notice !== ""
        width: parent.width; wrapMode: Text.Wrap; text: store.notice; color: plane.storeColors.danger; font.pixelSize: 24 * u
    }
    Text { textFormat: Text.PlainText;
        visible: !store.online && store.misses > 3
        width: parent.width; wrapMode: Text.Wrap; color: plane.storeColors.text2; font.pixelSize: 26 * u
        text: "正在等待商店服务。请点按信息按钮查看日志。"
    }
}

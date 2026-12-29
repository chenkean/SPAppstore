import QtQuick 2.0

Rectangle {
    id: cell
    property var list
    property int position
    property real u: list.u
    property bool first: position === 0
    property bool last: position === list.count - 1
    property real inset: 22 * u
    property real iconSize: (list.store.widget ? 76 : 82) * u
    property real labelX: inset + iconSize + 20 * u
    x: list.rowX; width: list.width; height: list.rowHeight
    color: plane.storeColors.card; radius: first || last ? 24 * u : 0
    Rectangle {
        visible: cell.first !== cell.last
        width: cell.width; height: cell.height / 2
        y: cell.first ? cell.height / 2 : 0
        color: plane.storeColors.card
    }
    Rectangle {
        visible: !cell.last
        x: cell.labelX; width: cell.width - x - cell.inset
        anchors.bottom: parent.bottom
        height: 1; color: plane.storeColors.line
    }
}

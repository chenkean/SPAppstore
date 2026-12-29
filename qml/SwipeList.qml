// SPAppstore - the list on a tab: it scrolls up and down, and a clear swipe to the side changes the tab.
//
// The list follows the finger both ways, so nothing has to take the touch away from it: MouseArea.drag, which
// would do that, does not exist in the unit's Qt (its MouseArea was built without it). The sideways part only
// shows, as "slip", once the movement is clearly sideways; a scroll at a slant stays a scroll. The rows of
// the list have to use x: list.rowX.
import QtQuick 2.0

ListView {
    id: list
    property var store                            // Store.qml: the state, and what can be asked of it
    property real u: store.u
    property bool sideways: false                 // what this movement is: the first of the two that is clear, to its end
    property bool scrolling: false
    property real slip: sideways ? -contentX : 0  // how far the page has moved with the finger
    property real rowX: contentX                  // keeps the rows in place; the page is moved by slip instead
    property real fromY: 0
    property var keyOf: null                      // tells one row from the others, for a list whose rows change places
    property var had: null                        // the rows before
    property var rows                             // the model, for a list that stays where it is when that changes
    property string opened: ""                    // the row that shows more of itself: one at a time

    // row: has "open", and "full", which is its height then
    function toggle(key, row) {
        if (opened === key) { opened = ""; return }
        opened = key
        show.row = row; show.restart()
    }
    Timer {                                       // when its height is known: as much of it as there is room for
        id: show
        property var row: null
        interval: 60
        onTriggered: {
            if (!row || !row.open || list.moving) return
            var under = row.y + row.full - (list.contentY + list.height)
            if (row.y >= list.contentY && under <= 0) return
            reveal.to = row.full > list.height || row.y < list.contentY ? row.y : list.contentY + under
            reveal.restart()
        }
    }
    NumberAnimation { id: reveal; target: list; property: "contentY"; duration: 220; easing.type: Easing.OutCubic }

    // A new model puts a list back to its top. Apps come and go while others are being installed: that must not move what one reads
    onRowsChanged: {
        if (!rows) return                         // the unit's Qt also calls this when the list is made: a list with "model" would lose that
        var at = count > 0 ? indexAt(width / 2, contentY + 1) : -1, y = contentY
        if (at < 0 && count > 0) at = indexAt(width / 2, contentY + spacing + 1)
        var item = at > 0 || at === 0 && contentY > originY + 1 ? itemAt(width / 2, contentY + 1) || itemAt(width / 2, contentY + spacing + 1) : null
        var past = item ? y - item.y : 0, scrolled = !!item, was = had
        had = rows
        // The row at the top may have its place elsewhere now. One that has moved itself is not followed, but the next that has not
        for (var tries = 0; item && keyOf && was && at + tries < was.length && tries < 8; tries++) {
            var key = keyOf(was[at + tries]), to = -1
            for (var i = 0; i < rows.length && to < 0; i++) if (keyOf(rows[i]) === key) to = i
            if (to >= 0) { at = to; past = y - item.y; break }
            item = itemAt(width / 2, item.y + item.height + spacing + 1)
        }
        model = rows
        if (!scrolled || count === 0) return
        positionViewAtIndex(Math.min(at, count - 1), ListView.Beginning)
        var bottom = Math.max(originY, originY + contentHeight - height)
        contentY = Math.max(originY, Math.min(contentY + past, bottom))
    }

    clip: true; spacing: Math.round(12 * u)         // whole pixels: the pictures in the rows stay sharp
    // a scroll that glides on must not drift to the side unseen: the next touch would be taken for a swipe
    flickableDirection: scrolling ? Flickable.VerticalFlick : Flickable.HorizontalAndVerticalFlick
    onScrollingChanged: if (scrolling) contentX = 0

    // Past an end a list only goes half as far as the finger. Sideways it is always past the end.
    function movedY() {
        var top = originY, bottom = Math.max(top, originY + contentHeight - height)
        var over = contentY < top ? top - contentY : contentY > bottom ? contentY - bottom : 0
        return Math.abs(contentY - fromY) + over
    }
    // half the finger's way to the side; the unit's Qt 5.1 moves a list by a third only when it is pulled to the right
    function movedX() { return contentX < 0 ? -contentX * 1.45 : contentX }
    function clearly(far) { return movedX() * 2 > far * u && movedX() > movedY() }

    onDragStarted: { back.stop(); reveal.stop(); fromY = contentY; sideways = false; scrolling = false }
    onContentYChanged: if (dragging && !sideways && !scrolling && movedY() > 14 * u && movedY() > movedX()) scrolling = true
    onContentXChanged: if (dragging && !sideways && !scrolling && clearly(24)) sideways = true
    onDragEnded: {
        if (!sideways) return
        var step = contentX > 0 ? 1 : -1
        if (clearly(100)) store.turn(step)
        settle.start()                            // the list still wants to run on sideways: stopped right after this
    }
    onMovementEnded: if (!dragging) { scrolling = false; if (!settle.running && !back.running && contentX !== 0) back.start() }
    onVisibleChanged: if (!visible) { back.stop(); settle.stop(); cancelFlick(); sideways = false; scrolling = false; contentX = 0 }
    Timer { id: settle; interval: 1; onTriggered: { list.cancelFlick(); back.start() } }
    NumberAnimation { id: back; target: list; property: "contentX"; to: 0; duration: 160; easing.type: Easing.OutCubic }
}

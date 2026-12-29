// SPAppstore - the version of an app, beside its name. It only tells: nothing happens when it is tapped.
import QtQuick 2.0
import "Material.js" as M

Rectangle {
    id: chip
    property real u: 1
    property string version: ""
    property bool newer: false                    // it can be updated to: green, as the button for it is
    property bool dim: false
    property real most: 170 * u                   // how wide it may get: a longer one is cut

    visible: version !== ""
    width: words.width + 22 * u; height: 34 * u; radius: 12 * u
    color: newer ? M.goodCard : dim ? M.dialog : M.raised
    Text { id: words; anchors.centerIn: parent; width: Math.min(implicitWidth, chip.most - 22 * u); elide: Text.ElideRight
           textFormat: Text.PlainText; text: chip.version; color: chip.newer ? M.onGoodCard : chip.dim ? M.text3 : M.text2; font.pixelSize: 20 * u }
}

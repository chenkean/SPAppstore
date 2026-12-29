// SPAppstore - the whole screen of the unit, see-through, with the app inside the area it was given.
//
// The window always covers all 768 x 1024 pixels and never moves (view/shell.cpp). The unit says
// where on it the app may draw: 748 x 576 on the home screen, 748 x 856 in full screen. On the home
// screen the unit's own banner lies over the top 179 pixels of that and takes the touches there; it
// tells where the free part starts (touchY), so the app begins below it, 748 x 397.
// The view process sets the safe... and touchY properties from that; until then the app fills the window.
import QtQuick 2.0
import "Material.js" as M

Item {
    id: plane
    width: 768; height: 1024

    // The native view restores this value before showing the first frame.
    property int nightMode: 0
    property int themeSaveError: 0
    property var storeColors: nightMode ? M.night : M.day
    signal appearanceChosen(int night)
    function toggleAppearance() {
        var saveMessage = "外观已切换，但未能保存到车机。"
        if (themeSaveError > 0) themeSaveError = 0
        nightMode = nightMode ? 0 : 1
        plane.appearanceChosen(nightMode)
        if (themeSaveError) app.notice = saveMessage
        else if (app.notice === saveMessage) app.notice = ""
    }
    function iconFile(name) {
        if (name === "appearance") return nightMode ? "ui-sun-night.png" : "ui-moon.png"
        return "ui-" + name + (nightMode ? "-night" : "") + ".png"
    }

    property int safeX: 0
    property int safeY: 0
    property int safeWidth: 0
    property int safeHeight: 0
    property int touchY: 0
    property int banner: (layoutState === 3 && touchY > safeY && touchY < safeY + safeHeight - 100) ? touchY - safeY : 0
    property int layoutState: 0                   // 3: a place on the home screen, 4: full screen, 0: not told
    property int restartBridge: 0
    property int restartCode: -99
    signal restartAsked()
    onRestartCodeChanged: if (restartCode !== -99) app.restartReported(restartCode)
    signal fullScreenAsked()                      // the view process passes it on to the unit

    Banner {                                      // nothing to press: the unit takes the touches there
        store: app
        homePanel: true
        visible: plane.banner > 0
        x: plane.safeX; y: plane.safeY; width: plane.safeWidth; height: plane.banner
    }
    Store {
        id: app
        x: plane.safeX; y: plane.safeY + plane.banner
        width: plane.safeWidth > 0 ? plane.safeWidth : plane.width
        height: plane.safeHeight > 0 ? plane.safeHeight - plane.banner : plane.height
        canFullScreen: plane.layoutState === 3
        onScreen: plane.layoutState === 0 || plane.layoutState === 3 || plane.layoutState === 4
        onFullScreenAsked: plane.fullScreenAsked()
        bridgeAvailable: plane.restartBridge === 1
        onRestartRequested: {
            plane.restartCode = -99
            plane.restartAsked()
        }
    }
}

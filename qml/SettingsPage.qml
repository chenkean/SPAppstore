// SPAppstore - what the user can choose, as a page of its own: opened with the gear in the header. The service keeps all of it.
// Questions and lists that a line opens come over the page, and it is still there after them.
import QtQuick 2.0
import "Material.js" as M
import "i18n.js" as I18n

Rectangle {
    id: settings
    objectName: "settingsPage"
    property var store                            // Store.qml: the state, and what can be asked of it
    property real u: store.u
    property var s: store.st ? store.st : ({})
    property var tells: store.notify ? store.notify : ({})
    property string before: ""                    // what the page below said already: no news here

    visible: false
    opacity: store.compact ? 0 : 1                // the small tile shows its summary, and the page is back after it
    color: M.surface
    signal channelAsked()
    signal logDaysAsked()
    signal reportAsked()
    function open() { before = store.notice; flick.contentY = 0; visible = true }
    function close() { visible = false }
    function flip(on, path) { store.act(path + "on=" + (on ? "0" : "1")) }

    MouseArea { anchors.fill: parent }            // nothing gets through to what is below
    Item {
        id: top
        width: parent.width; height: (store.widget ? 76 : 96) * u
        StoreButton {
            u: settings.u
            x: 12 * u; anchors.verticalCenter: parent.verticalCenter; width: 72 * u; height: 72 * u; kind: "icon"
            icon: "icon-back.png"; label: "Close"
            onClicked: settings.close()
        }
        Text { x: 100 * u; anchors.verticalCenter: parent.verticalCenter; text: "Settings"; color: M.text; font.pixelSize: (store.widget ? 32 : 38) * u }
    }
    Rectangle {                                   // a choice that could not be kept says so here: the page below is out of sight
        id: trouble
        property bool there: store.notice !== "" && store.notice !== settings.before
        visible: there
        anchors.top: top.bottom
        x: 20 * u; width: parent.width - 40 * u; height: there ? troubleText.height + 28 * u : 0; radius: 20 * u; color: M.infoCard
        Text {
            id: troubleText
            x: 24 * u; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 48 * u; wrapMode: Text.Wrap; textFormat: Text.PlainText
            text: store.notice; color: M.onInfoCard; font.pixelSize: 22 * u
        }
    }
    Rectangle {                                   // how far down
        visible: flick.contentHeight > flick.height + 1
        anchors.right: parent.right; anchors.rightMargin: 6 * u; width: 6 * u; radius: 3 * u; color: M.line
        height: flick.height * flick.height / Math.max(1, flick.contentHeight)
        y: flick.y + (flick.height - height) * Math.max(0, Math.min(1, flick.contentY / Math.max(1, flick.contentHeight - flick.height)))
    }
    Flickable {
        id: flick
        objectName: "settingsList"
        anchors.top: trouble.bottom; anchors.topMargin: trouble.there ? 14 * u : 0; anchors.bottom: parent.bottom
        x: 20 * u; width: parent.width - 40 * u; clip: true
        contentWidth: width; contentHeight: body.height + 28 * u; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: body
            width: parent.width; spacing: (store.widget ? 20 : 28) * u

            SettingGroup {
                u: settings.u; title: I18n.tr("Language", store.lang)
                SettingRow {
                    u: settings.u
                    title: I18n.tr("Language", store.lang)
                    about: I18n.tr("Choose the language of this screen.", store.lang)
                    button: store.lang === "zh" ? "中文" : "English"
                    onClicked: { store.lang = store.lang === "zh" ? "en" : "zh"; store.act("/api/refresh") }   // the service reads user/repo on the other host from now on
                }
            }
            SettingGroup {
                u: settings.u; title: "Updates"
                visible: store.upd.canBeta === true || store.back !== null
                SettingRow {                      // Homebrew's own updates: the releases, or a beta branch
                    u: settings.u
                    visible: store.upd.canBeta === true
                    title: "Updates from: " + (store.upd.channel ? store.upd.channel + " (beta)" : "Releases")
                    about: store.upd.channel ? "Betas are not tried in a car first, and may not work." : "Change this to try a beta of Homebrew."
                    button: "Change"; active: store.online && !store.busy
                    onClicked: settings.channelAsked()
                }
                SettingRow {                      // apps and Homebrew, when the car starts (core/store/background.c)
                    u: settings.u
                    visible: store.back !== null
                    title: "Update in the background"
                    about: store.backText()
                    on: store.back !== null && store.back.state !== "off"; active: store.online
                    onClicked: { if (on) store.act("/api/background?on=0"); else store.backAsk() }
                }
            }
            SettingGroup {                        // core/store/notify.c
                u: settings.u; title: "Notifications"
                visible: store.notify !== null
                SettingRow {
                    u: settings.u
                    title: "Show notifications"
                    about: settings.tells.why ? "Switched off to be safe. " + settings.tells.why : "In the car's own notifications."
                    on: settings.tells.all === true; active: store.online
                    onClicked: settings.flip(on, "/api/notify?what=all&")
                }
                SettingRow {
                    u: settings.u; sub: true
                    visible: settings.tells.all === true
                    title: "Installs and updates"
                    about: "Each app while it downloads, and when it is ready."
                    on: settings.tells.updating === true; active: store.online
                    onClicked: settings.flip(on, "/api/notify?what=updating&")
                }
                SettingRow {
                    u: settings.u; sub: true
                    visible: settings.tells.all === true
                    title: "Updates ready"
                    about: "When there are newer versions of your apps."
                    on: settings.tells.ready === true; active: store.online
                    onClicked: settings.flip(on, "/api/notify?what=ready&")
                }
                SettingRow {
                    u: settings.u; sub: true
                    visible: settings.tells.all === true
                    title: "New apps"
                    about: "When one of your repositories has a new app."
                    on: settings.tells.apps === true; active: store.online
                    onClicked: settings.flip(on, "/api/notify?what=apps&")
                }
                SettingRow {
                    u: settings.u; sub: true
                    visible: settings.tells.all === true
                    title: "New repositories"
                    about: "Discover looks for them once a day."
                    on: settings.tells.repos === true; active: store.online
                    onClicked: settings.flip(on, "/api/notify?what=repos&")
                }
                SettingSlider {
                    u: settings.u
                    visible: settings.tells.all === true && settings.tells.duration !== undefined
                    title: "Notification duration"
                    about: "How long one stays. Let go to see one."
                    value: settings.tells.duration !== undefined ? settings.tells.duration : 2; names: ["Short", "Medium", "Long", "Extra long"]; active: store.online
                    onPicked: store.act("/api/notify/duration?step=" + step)
                }
            }
            SettingGroup {
                u: settings.u; title: "Apps"
                SettingRow {
                    u: settings.u
                    title: "Ask before installing apps"
                    about: "Shows a warning at the first app from each repository, every time Homebrew starts."
                    on: store.installAsk; active: store.online
                    onClicked: { store.trusted = {}; settings.flip(on, "/api/ask?what=install&") }
                }
                SettingRow {
                    u: settings.u
                    visible: settings.s.uninstallAsk !== undefined
                    title: "Ask before uninstalling apps"
                    about: "Uninstalling deletes the app and its saved data."
                    on: store.uninstallAsk; active: store.online
                    onClicked: settings.flip(on, "/api/ask?what=uninstall&")
                }
                SettingRow {
                    u: settings.u
                    visible: settings.s.details !== undefined
                    title: "Show app details"
                    about: "Tap an app to see its size, IHU versions, ID, package address and more."
                    on: store.details; active: store.online
                    onClicked: settings.flip(on, "/api/details?")
                }
            }
            SettingGroup {
                u: settings.u; title: "Repositories"
                visible: store.canAuto || store.discover !== null
                SettingRow {                      // the same switch is on the Repositories tab
                    u: settings.u
                    visible: store.canAuto
                    title: "Add repositories automatically"
                    about: "Everything Discover finds is added. One you remove stays away."
                    on: store.autoAdd; active: store.online
                    onClicked: settings.flip(on, "/api/auto-add?")
                }
                SettingRow {
                    u: settings.u
                    visible: store.discover !== null
                    title: "Ask before adding repositories"
                    about: "Shows a warning before one from Discover is added."
                    on: store.addAsk; active: store.online
                    onClicked: settings.flip(on, "/api/ask?what=add&")
                }
            }
            SettingGroup {
                u: settings.u; title: "This car"
                SettingRow {                      // only where the hardware leaves the version open
                    u: settings.u
                    visible: store.ihuOpen
                    title: "IHU version: " + (settings.s.ihu ? settings.s.ihu.replace(", ", " or ") : "not known")
                    about: "This car's hardware does not say which one it is."
                    button: "Change IHU"; active: store.online
                    onClicked: { settings.close(); store.ihuAsk = true }      // the question is on the page below
                }
                SettingRow {
                    u: settings.u
                    title: "Override IHU checks"
                    about: "Lets you install apps that are not made for this IHU. They may not work."
                    on: settings.s.ihuAny === true; active: store.online
                    onClicked: settings.flip(on, "/api/ihu-any?")
                }
            }
            SettingGroup {                        // core/store/telemetry.c
                u: settings.u; title: "Privacy"
                visible: store.telemetry !== null
                SettingRow {
                    u: settings.u
                    title: "Share car metrics"
                    about: { var t = store.telemetry, s = t ? t.state : ""
                             return t && t.preview ? "About this IHU and car. This test version sends nothing yet."
                                  : t && t.on && s === "sent" ? "Sent. Not sent again, unless we change what we ask for."
                                  : t && t.on && s === "failed" ? "They could not be sent. The next version of Homebrew tries again."
                                  : t && t.on && s === "waiting" ? "Sent as soon as there is an internet connection."
                                  : "Helps us improve Homebrew. About this IHU and car, never the VIN or your location." }
                    on: store.telemetry !== null && store.telemetry.on; active: store.online
                    onClicked: settings.flip(on, "/api/telemetry?")
                }
                SettingRow {
                    u: settings.u
                    title: "What is shared"
                    about: "Shows the whole report, word for word."
                    button: "Show"; active: store.online
                    onClicked: settings.reportAsked()
                }
            }
            SettingGroup {
                u: settings.u; title: "Storage"
                SettingRow {
                    u: settings.u
                    visible: settings.s.logDays !== undefined
                    title: "Delete old logs"
                    about: "Logs of homebrew apps on the unit go after this time."
                    button: settings.s.logDays ? store.count(settings.s.logDays, "day") : "Never"; active: store.online
                    onClicked: settings.logDaysAsked()
                }
                SettingRow {
                    u: settings.u
                    title: "Clear cache and logs"
                    about: "Deletes the saved app lists, the pictures and the logs of homebrew apps."
                    button: "Clear"; active: store.online && !store.busy
                    onClicked: store.ask("Clear cache and logs?", "The saved app lists, the repositories Discover found and the app pictures are deleted, then read again. That needs an internet connection: without one the Apps tab stays empty.\n\n"
                                         + "The logs of homebrew apps on the unit are deleted for good, apart from any that are being written right now.\n\n"
                                         + "Your repositories, installed apps and settings stay.", "/api/cache/clear", "", "Clear")
                }
            }
        }
    }
}

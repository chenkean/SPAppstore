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
            icon: "icon-back.png"; label: I18n.tr("Close", store.lang)
            onClicked: settings.close()
        }
        Text { x: 100 * u; anchors.verticalCenter: parent.verticalCenter; text: I18n.tr("Settings", store.lang); color: M.text; font.pixelSize: (store.widget ? 32 : 38) * u }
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
                u: settings.u; title: I18n.tr("Updates", store.lang)
                visible: store.upd.canBeta === true || store.back !== null
                SettingRow {                      // Homebrew's own updates: the releases, or a beta branch
                    u: settings.u
                    visible: store.upd.canBeta === true
                    title: I18n.tr("Updates from: ", store.lang) + (store.upd.channel ? store.upd.channel + I18n.tr(" (beta)", store.lang) : I18n.tr("Releases", store.lang))
                    about: store.upd.channel ? I18n.tr("Betas are not tried in a car first, and may not work.", store.lang) : I18n.tr("Change this to try a beta of Homebrew.", store.lang)
                    button: I18n.tr("Change", store.lang); active: store.online && !store.busy
                    onClicked: settings.channelAsked()
                }
                SettingRow {                      // apps and Homebrew, when the car starts (core/store/background.c)
                    u: settings.u
                    visible: store.back !== null
                    title: I18n.tr("Update in the background", store.lang)
                    about: store.backText()
                    on: store.back !== null && store.back.state !== "off"; active: store.online
                    onClicked: { if (on) store.act("/api/background?on=0"); else store.backAsk() }
                }
            }
            SettingGroup {                        // core/store/notify.c
                u: settings.u; title: I18n.tr("Notifications", store.lang)
                visible: store.notify !== null
                SettingRow {
                    u: settings.u
                    title: I18n.tr("Show notifications", store.lang)
                    about: settings.tells.why ? I18n.tr("Switched off to be safe. ", store.lang) + settings.tells.why : I18n.tr("In the car's own notifications.", store.lang)
                    on: settings.tells.all === true; active: store.online
                    onClicked: settings.flip(on, "/api/notify?what=all&")
                }
                SettingRow {
                    u: settings.u; sub: true
                    visible: settings.tells.all === true
                    title: I18n.tr("Installs and updates", store.lang)
                    about: I18n.tr("Each app while it downloads, and when it is ready.", store.lang)
                    on: settings.tells.updating === true; active: store.online
                    onClicked: settings.flip(on, "/api/notify?what=updating&")
                }
                SettingRow {
                    u: settings.u; sub: true
                    visible: settings.tells.all === true
                    title: I18n.tr("Updates ready", store.lang)
                    about: I18n.tr("When there are newer versions of your apps.", store.lang)
                    on: settings.tells.ready === true; active: store.online
                    onClicked: settings.flip(on, "/api/notify?what=ready&")
                }
                SettingRow {
                    u: settings.u; sub: true
                    visible: settings.tells.all === true
                    title: I18n.tr("New apps", store.lang)
                    about: I18n.tr("When one of your repositories has a new app.", store.lang)
                    on: settings.tells.apps === true; active: store.online
                    onClicked: settings.flip(on, "/api/notify?what=apps&")
                }
                SettingRow {
                    u: settings.u; sub: true
                    visible: settings.tells.all === true
                    title: I18n.tr("New repositories", store.lang)
                    about: I18n.tr("Discover looks for them once a day.", store.lang)
                    on: settings.tells.repos === true; active: store.online
                    onClicked: settings.flip(on, "/api/notify?what=repos&")
                }
                SettingSlider {
                    u: settings.u
                    visible: settings.tells.all === true && settings.tells.duration !== undefined
                    title: I18n.tr("Notification duration", store.lang)
                    about: I18n.tr("How long one stays. Let go to see one.", store.lang)
                    value: settings.tells.duration !== undefined ? settings.tells.duration : 2; names: [I18n.tr("Short", store.lang), I18n.tr("Medium", store.lang), I18n.tr("Long", store.lang), I18n.tr("Extra long", store.lang)]; active: store.online
                    onPicked: store.act("/api/notify/duration?step=" + step)
                }
            }
            SettingGroup {
                u: settings.u; title: I18n.tr("Apps", store.lang)
                SettingRow {
                    u: settings.u
                    title: I18n.tr("Ask before installing apps", store.lang)
                    about: I18n.tr("Shows a warning at the first app from each repository, every time Homebrew starts.", store.lang)
                    on: store.installAsk; active: store.online
                    onClicked: { store.trusted = {}; settings.flip(on, "/api/ask?what=install&") }
                }
                SettingRow {
                    u: settings.u
                    visible: settings.s.uninstallAsk !== undefined
                    title: I18n.tr("Ask before uninstalling apps", store.lang)
                    about: I18n.tr("Uninstalling deletes the app and its saved data.", store.lang)
                    on: store.uninstallAsk; active: store.online
                    onClicked: settings.flip(on, "/api/ask?what=uninstall&")
                }
                SettingRow {
                    u: settings.u
                    visible: settings.s.details !== undefined
                    title: I18n.tr("Show app details", store.lang)
                    about: I18n.tr("Tap an app to see its size, IHU versions, ID, package address and more.", store.lang)
                    on: store.details; active: store.online
                    onClicked: settings.flip(on, "/api/details?")
                }
            }
            SettingGroup {
                u: settings.u; title: I18n.tr("Repositories", store.lang)
                visible: store.canAuto || store.discover !== null
                SettingRow {                      // the same switch is on the Repositories tab
                    u: settings.u
                    visible: store.canAuto
                    title: I18n.tr("Add repositories automatically", store.lang)
                    about: I18n.tr("Everything Discover finds is added. One you remove stays away.", store.lang)
                    on: store.autoAdd; active: store.online
                    onClicked: settings.flip(on, "/api/auto-add?")
                }
                SettingRow {
                    u: settings.u
                    visible: store.discover !== null
                    title: I18n.tr("Ask before adding repositories", store.lang)
                    about: I18n.tr("Shows a warning before one from Discover is added.", store.lang)
                    on: store.addAsk; active: store.online
                    onClicked: settings.flip(on, "/api/ask?what=add&")
                }
            }
            SettingGroup {
                u: settings.u; title: I18n.tr("This car", store.lang)
                SettingRow {                      // only where the hardware leaves the version open
                    u: settings.u
                    visible: store.ihuOpen
                    title: I18n.tr("IHU version: ", store.lang) + (settings.s.ihu ? settings.s.ihu.replace(", ", I18n.tr(" or ", store.lang)) : I18n.tr("not known", store.lang))
                    about: I18n.tr("This car's hardware does not say which one it is.", store.lang)
                    button: I18n.tr("Change IHU", store.lang); active: store.online
                    onClicked: { settings.close(); store.ihuAsk = true }      // the question is on the page below
                }
                SettingRow {
                    u: settings.u
                    title: I18n.tr("Override IHU checks", store.lang)
                    about: I18n.tr("Lets you install apps that are not made for this IHU. They may not work.", store.lang)
                    on: settings.s.ihuAny === true; active: store.online
                    onClicked: settings.flip(on, "/api/ihu-any?")
                }
            }
            SettingGroup {                        // core/store/telemetry.c
                u: settings.u; title: I18n.tr("Privacy", store.lang)
                visible: store.telemetry !== null
                SettingRow {
                    u: settings.u
                    title: I18n.tr("Share car metrics", store.lang)
                    about: { var t = store.telemetry, s = t ? t.state : ""
                             return t && t.preview ? I18n.tr("About this IHU and car. This test version sends nothing yet.", store.lang)
                                  : t && t.on && s === "sent" ? I18n.tr("Sent. Not sent again, unless we change what we ask for.", store.lang)
                                  : t && t.on && s === "failed" ? I18n.tr("They could not be sent. The next version of Homebrew tries again.", store.lang)
                                  : t && t.on && s === "waiting" ? I18n.tr("Sent as soon as there is an internet connection.", store.lang)
                                  : I18n.tr("Helps us improve Homebrew. About this IHU and car, never the VIN or your location.", store.lang) }
                    on: store.telemetry !== null && store.telemetry.on; active: store.online
                    onClicked: settings.flip(on, "/api/telemetry?")
                }
                SettingRow {
                    u: settings.u
                    title: I18n.tr("What is shared", store.lang)
                    about: I18n.tr("Shows the whole report, word for word.", store.lang)
                    button: I18n.tr("Show", store.lang); active: store.online
                    onClicked: settings.reportAsked()
                }
            }
            SettingGroup {
                u: settings.u; title: I18n.tr("Storage", store.lang)
                SettingRow {
                    u: settings.u
                    visible: settings.s.logDays !== undefined
                    title: I18n.tr("Delete old logs", store.lang)
                    about: I18n.tr("Logs of homebrew apps on the unit go after this time.", store.lang)
                    button: settings.s.logDays ? store.count(settings.s.logDays, I18n.tr("day", store.lang)) : I18n.tr("Never", store.lang); active: store.online
                    onClicked: settings.logDaysAsked()
                }
                SettingRow {
                    u: settings.u
                    title: I18n.tr("Clear cache and logs", store.lang)
                    about: I18n.tr("Deletes the saved app lists, the pictures and the logs of homebrew apps.", store.lang)
                    button: I18n.tr("Clear", store.lang); active: store.online && !store.busy
                    onClicked: store.ask(I18n.tr("Clear cache and logs?", store.lang), I18n.tr("The saved app lists, the repositories Discover found and the app pictures are deleted, then read again. That needs an internet connection: without one the Apps tab stays empty.\n\n", store.lang)
                                         + I18n.tr("The logs of homebrew apps on the unit are deleted for good, apart from any that are being written right now.\n\n", store.lang)
                                         + I18n.tr("Your repositories, installed apps and settings stay.", store.lang), "/api/cache/clear", "", I18n.tr("Clear", store.lang))
                }
            }
        }
    }
}

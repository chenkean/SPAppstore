// SPAppstore - the apps the repositories offer, each once: Store.qml puts those together that several of them have.
import QtQuick 2.0
import "Material.js" as M
import "i18n.js" as I18n
import "Search.js" as Search

Item {
    id: appsTab
    signal searchAsked()
    signal sourcesAsked(var offer)
    property var store                            // Store.qml: the state, and what can be asked of it
    property real u: store.u
    property alias slip: tabList.slip
    property string query: ""
    property var shown: pick(query, store.offers)

    function pick(text, offers) {
        var out = []
        for (var i = 0; i < offers.length; i++) {
            var o = offers[i], where = ""
            for (var k = 0; k < o.same.length; k++) {           // of every repository that has it; repoText has its owner in it
                var a = o.same[k], r = store.repos[a.repo]
                where += " " + a.name + " " + a.author + " " + a.version + " " + a.summary + " " + store.repoText(r) + (r ? " " + r.name : "")
            }
            if (Search.fits(text.trim(), where, o.app.id)) out.push(o)
        }
        return out
    }
    function search(text) { query = text.trim(); tabList.positionViewAtBeginning() }
    function countText(text) {
        if (text.trim() === "") return I18n.tr("Type part of an app's name, its author, its package ID, or the name or owner of its repository.", store.lang)
        var n = pick(text, store.offers).length
        return n === 0 ? I18n.tr("Nothing matches so far.", store.lang) : n === 1 ? I18n.tr("1 app matches.", store.lang) : n + I18n.tr(" apps match.", store.lang)
    }

    SearchField {
        id: field
        u: store.u
        lang: store.lang
        // in the place on the home screen only where there is more than fits: every line counts there
        visible: appsTab.query !== "" || store.offers.length > (store.widget ? 3 : 0)
        width: parent.width; height: visible ? 72 * u : 0
        text: appsTab.query; hint: I18n.tr("Search for apps", store.lang)
        onAsked: appsTab.searchAsked()
        onCleared: appsTab.search("")
    }
    SwipeList {
        id: tabList; store: appsTab.store
        anchors.top: field.bottom; anchors.topMargin: field.visible ? 12 * u : 0; anchors.bottom: parent.bottom; width: parent.width
        rows: appsTab.shown
        delegate: Rectangle {
            id: appRow
            property var app: modelData.app
            // made for other IHU versions than this one: listed, but greyed out and not installable
            property bool unsupported: app.supported === false && app.state !== "self"
            property bool conflict: app.state === "conflict"         // another app with the same ID is installed
            property var queued: store.queuedAs(app)                 // its place among those being installed one after the other, or null
            property bool several: modelData.same.length > 1 && app.state !== "self" && app.state !== "foreign"
            x: tabList.rowX; width: tabList.width; height: (several ? 206 : 172) * u; radius: 24 * u; color: unsupported ? "#18191a" : M.card
            LetterIcon { u: store.u; x: 20 * u; y: 20 * u; picture: store.pictureOf(app); name: app.name; appId: app.id; dim: appRow.unsupported }
            Text { x: 106 * u; y: 12 * u; width: parent.width - 330 * u; elide: Text.ElideRight
                   textFormat: Text.PlainText; text: app.name; color: appRow.unsupported ? M.text3 : M.text; font.pixelSize: 30 * u }
            Text { x: 106 * u; y: 54 * u; width: parent.width - 330 * u; elide: Text.ElideRight
                   textFormat: Text.PlainText; text: app.version + (app.author !== "" ? "  |  " + app.author : "") + "  |  " + store.sizeText(app.size)
                         + (app.ihu ? "  |  IHU " + app.ihu : "")
                   color: appRow.unsupported ? "#6b6e6d" : M.text2; font.pixelSize: 22 * u }
            Text { x: 106 * u; y: 88 * u; width: parent.width - 330 * u; height: 60 * u; wrapMode: Text.WordWrap
                   maximumLineCount: 2; elide: Text.ElideRight; textFormat: Text.PlainText
                   text: appRow.unsupported ? (store.st && store.st.ihu ? I18n.tr("Your IHU is not supported for this application", store.lang)
                                                                      : I18n.tr("Your IHU's version could not be read, so this cannot be installed", store.lang))
                         : app.state === "foreign" ? I18n.tr("Already on the unit, not installed by the Store. The Store leaves it alone.", store.lang)
                         : app.state === "self" ? I18n.tr("This is the Store itself.", store.lang)
                         : appRow.conflict ? I18n.tr("Conflicts with ", store.lang) + app.conflict + I18n.tr(", which is installed: both have the same ID.", store.lang)
                         : app.summary
                   color: appRow.unsupported ? M.text3 : M.text2; font.pixelSize: 22 * u }
            Chip {                                // where it comes from: only where there is something to choose
                u: store.u
                visible: appRow.several
                x: 106 * u; y: 150 * u; most: appRow.width - 330 * u
                text: modelData.from >= 0 ? I18n.tr("From ", store.lang) + store.repoText(store.repos[modelData.from]) : modelData.same.length + I18n.tr(" repositories", store.lang)
                label: I18n.tr("Repositories of ", store.lang) + app.name
                active: store.free && !appRow.queued
                onClicked: appsTab.sourcesAsked(modelData)
            }
            StoreButton {
                property bool canInstall: !appRow.unsupported && (app.state === "available" || app.state === "update" || appRow.conflict)
                u: store.u
                anchors.right: parent.right; anchors.rightMargin: 18 * u; anchors.verticalCenter: parent.verticalCenter
                width: 190 * u; height: 72 * u; textSize: 24
                kind: app.state === "update" ? "good" : "filled"
                label: appRow.queued ? (appRow.queued.state === "waiting" ? I18n.tr("Waiting", store.lang) : appRow.queued.update ? I18n.tr("Updating", store.lang) : I18n.tr("Installing", store.lang))
                       : app.state === "installed" ? I18n.tr("Installed", store.lang) : appRow.unsupported ? I18n.tr("Not supported", store.lang)
                       : app.state === "available" || appRow.conflict ? I18n.tr("Install", store.lang) : app.state === "update" ? I18n.tr("Update", store.lang) : I18n.tr("Not available", store.lang)
                active: canInstall && !appRow.queued && (appRow.conflict ? !store.busy : store.free)
                onClicked: if (store.hasToChoose(modelData)) appsTab.sourcesAsked(modelData); else store.install(app)
            }
        }
        Text {
            visible: store.online && appsTab.shown.length === 0 && (store.offers.length > 0 || store.jobText() === "")
            x: tabList.rowX + 4 * u; width: tabList.width - 8 * u; wrapMode: Text.WordWrap; color: M.text2; font.pixelSize: 26 * u; textFormat: Text.PlainText
            text: store.offers.length > 0 ? "Nothing matches \"" + appsTab.query + "\". Discover, on the Repositories tab, may have a repository with it."
                  : store.repos.length === 0 ? I18n.tr("No repositories yet. On the Repositories tab, Discover shows public ones, and Add repository takes a GitHub name (user/repo) or a web address.", store.lang)
                  : store.allOff() ? I18n.tr("Every repository is switched off. Switch one on, on the Repositories tab.", store.lang)
                                          : I18n.tr("No apps listed. Refresh on the Repositories tab; the unit needs an internet connection.", store.lang)
        }
    }
}

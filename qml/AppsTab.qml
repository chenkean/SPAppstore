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
    property bool supportedOnly: true             // the filter beside the search: on each time the screen starts
    property var shown: pick(query, store.offers, supportedOnly)
    property int hiddenApps: pick(query, store.offers, false).length - shown.length     // how many the filter leaves out

    // The filter leaves out what cannot be installed on this unit. What is installed already always stays.
    function usable(app) { return app.supported !== false || app.state === "self" || app.state === "installed" || app.state === "update" }
    // Updates come first, then what can be installed, then what this unit cannot use, and what is installed last.
    // In each of these they stay in the order of the repositories.
    function group(app) {
        var kept = store.held["" + parseInt(app.id)]
        if (kept !== undefined && app.state !== "conflict") return kept
        if (app.state === "installed" || app.state === "self" || app.state === "foreign") return 3
        if (app.supported === false) return app.state === "update" ? 3 : 2
        return app.state === "update" ? 0 : 1
    }
    function pick(text, offers, supported) {
        var groups = [[], [], [], []]
        for (var i = 0; i < offers.length; i++) {
            var o = offers[i], where = ""
            if (supported && !usable(o.app)) continue
            for (var k = 0; k < o.same.length; k++) {           // of every repository that has it; repoText has its owner in it
                var a = o.same[k], r = store.repos[a.repo]
                where += " " + a.name + " " + a.author + " " + a.version + " " + a.summary + " " + store.repoText(r) + (r ? " " + r.name : "")
            }
            if (Search.fits(text.trim(), where, o.app.id)) groups[group(o.app)].push(o)
        }
        return groups[0].concat(groups[1], groups[2], groups[3])
    }
    function search(text) { query = text.trim(); tabList.positionViewAtBeginning() }
    function leftText() {
        return store.count(hiddenApps, "app") + (hiddenApps === 1 ? " is" : " are") + " hidden: " + (store.st && store.st.ihu ? "not supported on this IHU." : "your IHU's version could not be read.")
               + " Tap Supported to show " + (hiddenApps === 1 ? "it." : "them.")
    }
    function filter(on) { supportedOnly = on; tabList.positionViewAtBeginning() }
    function countText(text) {
        if (text.trim() === "") return "Type part of an app's name, its author, its package ID, or the name or owner of its repository."
        var n = pick(text, store.offers, supportedOnly).length, more = pick(text, store.offers, false).length - n
        return (n === 0 ? "Nothing matches so far." : n === 1 ? "1 app matches." : n + " apps match.")
               + (more > 0 ? " " + store.count(more, "app") + " not supported on this IHU " + (more === 1 ? "is" : "are") + " hidden." : "")
    }

    SearchField {
        id: field
        u: store.u
        lang: store.lang
        // in the place on the home screen only where there is more than fits: every line counts there
        // or where the filter hides something: it has to be there to be switched off
        visible: appsTab.query !== "" || store.offers.length > (store.widget ? 3 : 0) || appsTab.hiddenApps > 0 || !appsTab.supportedOnly
        width: parent.width - supportedChip.width - 12 * u; height: visible ? 72 * u : 0
        text: appsTab.query; hint: I18n.tr("Search for apps", store.lang)
        onAsked: appsTab.searchAsked()
        onCleared: appsTab.search("")
    }
    FilterChip {
        id: supportedChip
        u: store.u
        visible: field.visible
        anchors.right: parent.right
        text: I18n.tr("Supported", store.lang); label: I18n.tr("Supported apps only", store.lang)
        on: appsTab.supportedOnly
        onClicked: appsTab.filter(!on)
    }
    SwipeList {
        id: tabList; store: appsTab.store
        anchors.top: field.bottom; anchors.topMargin: field.visible ? 12 * u : 0; anchors.bottom: parent.bottom; width: parent.width
        rows: appsTab.shown
        keyOf: function (offer) { return appsTab.group(offer.app) + " " + offer.app.id + " " + offer.app.name.toLowerCase() }
        delegate: Rectangle {
            id: appRow
            property var app: modelData.app
            // made for other IHU versions than this one: listed, but greyed out and not installable
            property bool unsupported: app.supported === false && app.state !== "self"
            property bool conflict: app.state === "conflict"         // another app with the same ID is installed
            property var queued: store.queuedAs(app)                 // its place among those being installed one after the other, or null
            property bool several: modelData.same.length > 1 && app.state !== "self" && app.state !== "foreign"
            property string key: app.id + " " + app.name.toLowerCase()
            property bool open: store.details && tabList.opened === key
            property real low: 2 * Math.round((several ? 109 : 86) * u)          // its height when it is closed
            property real full: low + (open ? more.height + 24 * u : 0)
            property string otherIhu: app.madeFor === false && app.ihu ? "For IHU " + app.ihu : ""      // said only where it is not this car's
            x: tabList.rowX; width: tabList.width; height: full; radius: 24 * u; color: unsupported ? M.cardOff : M.card; clip: true
            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Rectangle { anchors.fill: parent; radius: parent.radius; color: M.primary; opacity: touch.pressed ? 0.08 : 0
                        Behavior on opacity { NumberAnimation { duration: 140 } } }
            MouseArea { id: touch; property string label: I18n.tr("Details of ", store.lang) + app.name; visible: store.details; width: parent.width; height: appRow.low; onClicked: tabList.toggle(appRow.key, appRow) }
            LetterIcon { u: store.u; size: 88; x: 20 * u; y: Math.round((appRow.low - height) / 2)
                         picture: store.pictureOf(app); name: app.name; appId: app.id; dim: appRow.unsupported }
            Column {
                x: 128 * u; y: Math.round((appRow.low - height) / 2); width: parent.width - 244 * u; spacing: 5 * u
                Item {                            // the name, and its version right behind it
                    width: parent.width; height: title.height
                    Text { id: title; width: Math.min(implicitWidth, parent.width - versionChip.width - 12 * u); elide: Text.ElideRight
                           textFormat: Text.PlainText; text: app.name; color: appRow.unsupported ? M.text3 : M.text; font.pixelSize: 29 * u; font.bold: true }
                    VersionChip { id: versionChip; u: store.u; x: title.width + 12 * u; anchors.verticalCenter: title.verticalCenter
                                  version: app.version; newer: app.state === "update" && !appRow.unsupported; dim: appRow.unsupported }
                }
                Item {                            // who made it; and for which IHU, if not for this one
                    visible: app.author !== "" || appRow.otherIhu !== ""
                    width: parent.width; height: facts.height
                    Text { id: author; visible: app.author !== ""; width: app.author !== "" ? Math.min(implicitWidth, parent.width - facts.width - 16 * u) : 0; elide: Text.ElideRight
                           textFormat: Text.PlainText; text: app.author; color: appRow.unsupported ? M.text3 : M.text; font.pixelSize: 22 * u }
                    Text { id: facts; x: app.author !== "" ? author.width + 16 * u : 0
                           text: appRow.otherIhu; color: appRow.unsupported ? M.text3 : M.text2; font.pixelSize: 22 * u }
                }
                Text { id: about; width: parent.width; wrapMode: Text.WordWrap; visible: text !== ""
                       maximumLineCount: 2; elide: Text.ElideRight; textFormat: Text.PlainText
                       text: appRow.unsupported ? (store.st && store.st.ihu ? "Your IHU is not supported for this application"
                                                                          : "Your IHU's version could not be read, so this cannot be installed")
                             : app.state === "foreign" ? "Already on the unit, not installed by the Store. The Store leaves it alone."
                             : app.state === "self" ? "This is the Store itself."
                             : appRow.conflict ? "Conflicts with " + app.conflict + ", which is installed: both have the same ID."
                             : app.summary
                       color: appRow.unsupported ? M.text3 : M.text2; font.pixelSize: 21 * u }
                Item {                            // where it comes from: only where there is something to choose
                    visible: appRow.several
                    width: parent.width; height: from.height + 5 * u
                    Chip {
                        id: from
                        u: store.u
                        anchors.bottom: parent.bottom; most: parent.width
                        text: modelData.from >= 0 ? "From " + store.repoText(store.repos[modelData.from]) : modelData.same.length + " repositories"
                        label: "Repositories of " + app.name
                        active: store.free && !appRow.queued
                        onClicked: appsTab.sourcesAsked(modelData)
                    }
                }
            }
            StoreButton {
                property bool canInstall: !appRow.unsupported && (app.state === "available" || app.state === "update" || appRow.conflict)
                u: store.u
                anchors.right: parent.right; anchors.rightMargin: Math.round(20 * u); y: appRow.signY
                // a sign instead of a word leaves the room to the name; the words are in the question that follows, or in the card
                property string sign: app.state === "installed" || app.state === "self" ? "done" : appRow.unsupported || app.state === "foreign" ? "blocked"
                                      : app.state === "update" ? "update" : "install"
                width: 2 * Math.round(38 * u); height: width
                icon: "icon-" + sign + ".png"; iconOff: "icon-" + sign + (sign === "install" || sign === "update" ? "-off.png" : ".png")
                kind: app.state === "update" ? "good" : "info"
                visible: !appRow.queued
                label: app.state === "installed" ? "Installed" : appRow.unsupported ? "Not supported"
                       : app.state === "available" || appRow.conflict ? "Install" : app.state === "update" ? "Update" : "Not available"
                active: canInstall && (appRow.conflict ? !store.busy : store.free)
                onClicked: if (store.hasToChoose(modelData)) appsTab.sourcesAsked(modelData); else store.install(app)
            }
            ProgressRing {
                u: store.u
                visible: !!appRow.queued
                anchors.right: parent.right; anchors.rightMargin: Math.round(20 * u); y: appRow.signY
                width: 2 * Math.round(38 * u); height: width
                waiting: !!appRow.queued && appRow.queued.state === "waiting"; part: !!appRow.queued && !waiting ? store.loaded : -1
                label: !appRow.queued ? "" : waiting ? "Waiting" : appRow.queued.update ? "Updating" : "Installing"
            }
            property real signY: Math.round(low / 2 - (store.details ? 57 : 38) * u)        // higher where the arrow is below it
            Chevron { u: store.u; visible: store.details; open: appRow.open; anchors.right: parent.right; anchors.rightMargin: Math.round(40 * u); y: Math.round(appRow.low / 2 + 25 * u) }
            AppDetails {
                id: more
                u: store.u
                visible: appRow.open
                x: 24 * u; y: appRow.low; width: parent.width - 48 * u
                facts: appRow.open ? store.factsOf(app, appRow.conflict || app.state === "foreign" ? null : store.installedItem(app.id), about.truncated || about.text !== app.summary) : []
            }
        }
        Text {
            visible: store.online && appsTab.shown.length === 0 && (store.offers.length > 0 || store.jobText() === "")
            x: tabList.rowX + 4 * u; width: tabList.width - 8 * u; wrapMode: Text.WordWrap; color: M.text2; font.pixelSize: 26 * u; textFormat: Text.PlainText
            text: appsTab.hiddenApps > 0 && appsTab.query !== "" ? "No supported app matches \"" + appsTab.query + "\". " + appsTab.leftText()
                  : appsTab.hiddenApps > 0 ? appsTab.leftText()
                  : store.offers.length > 0 ? "Nothing matches \"" + appsTab.query + "\". Discover, on the Repositories tab, may have a repository with it."
                  : store.repos.length === 0 ? "No repositories yet. On the Repositories tab, Discover shows public ones, and Add repository takes a GitHub name (user/repo) or a web address."
                  : store.allOff() ? "Every repository is switched off. Switch one on, on the Repositories tab."
                                          : "No apps listed. Refresh on the Repositories tab; the unit needs an internet connection."
        }
    }
}

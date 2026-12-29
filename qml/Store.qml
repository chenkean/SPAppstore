// SPAppstore - the app itself (main.qml puts it into place). QtQuick 2.0 only, as on the IHU's Qt 5.1.
// All work is done by the Store service. This file holds the state it gives and the requests it takes
// over the loopback API (core/api.c); the parts of the screen are in files of their own.
import QtQuick 2.0
import "Material.js" as M
import "i18n.js" as I18n
import "Phases.js" as Phases

Rectangle {
    property string lang: "zh"
    id: root
    width: 768; height: 1024
    color: M.surface
    clip: true

    property string api: "http://127.0.0.1:47110"
    property bool widget: height < 600            // the place on the home screen, 748 x 397
    property real u: widget ? Math.max(0.66, height / 680) : width / 768   // size unit: smaller there, so that lists and buttons fit
    property bool compact: height < 250           // too small for anything but a summary
    property bool canFullScreen: false
    // Every opening of the app reads the repositories and looks for a newer Store. The unit often only hides
    // the app and shows the same screen again, and the service runs on, so neither one starting is enough.
    property bool onScreen: true
    property bool lookWanted: true                // do it as soon as the service is free
    property double lookedAt: 0
    property int lookTries: 0                     // the phone's connection may come up later than the app
    onOnScreenChanged: if (onScreen && Date.now() - lookedAt > 60000) { lookTries = 0; lookWanted = true }
    Timer { id: lookAgain; interval: 20000; onTriggered: root.lookWanted = true }
    signal fullScreenAsked()
    property var st: null                         // last state from the service
    property bool online: false
    property int misses: 0
    property string tab: "apps"
    property var tabs: ["apps", "installed", "repos"]
    property string notice: ""                    // one-line message under the header
    // A refresh goes on in the background: what was listed the last time is there to be used, and anything the user
    // does takes the place of the refresh. Only the other jobs make the buttons wait.
    property bool looking: !!(st && st.job.running && st.job.kind === "refresh")
    property bool busy: !!(st && st.job.running) && !looking
    property bool canRemove: online && !busy
    // Apps installed one after the other (queue.c). They have no dialog, and more can be added on the way: "free" is what
    // may be tapped then too. An older service has no such list.
    property bool canQueue: !!(st && st.queue)
    property bool updating: !!(st && st.job.running && st.job.kind === "update")
    property bool free: !busy || updating
    // updates without the screen: what the service says of them, or null if it does not know them
    property var back: (st && st.background) ? st.background : null
    property var updates: canQueue ? updatesIn(offers) : []       // what "Update all" does
    property int updatesListed: {
        var n = 0
        for (var i = 0; i < offers.length; i++) if (offers[i].app.state === "update" && !queuedAs(offers[i].app)) n++
        return n
    }
    // Apps that are or were on their way keep their place in the list for a while after the last of them is done: the next
    // tap must not hit another app because one has moved. The group (AppsTab.qml) each is kept in, by its ID
    property var held: ({})
    property string heldKey: "{}"
    function hold() {
        var h = JSON.parse(heldKey)
        for (var i = 0; updating && i < st.queue.length; i++) { var id = "" + parseInt(st.queue[i].id); if (h[id] === undefined) h[id] = st.queue[i].update ? 0 : 1 }
        var k = JSON.stringify(h)
        if (k !== heldKey) { heldKey = k; held = h }
    }
    Timer { interval: 6000; running: !root.updating && root.heldKey !== "{}"; onTriggered: { root.heldKey = "{}"; root.held = {} } }
    // how much of the app is downloaded that is on its way, 0 to 1; -1 before and after that
    property real loaded: updating && st.job.phase === "downloading" && st.job.total > 0 ? Math.min(1, st.job.done / st.job.total) : -1

    // The repositories the user has said yes to since Homebrew started: a tap on an app is enough there
    property var trusted: ({})
    function trust(path) {
        var one = /[?&]repo=(\d+)/.exec(path), list = one ? [one[1]] : path.indexOf("/api/queue?apps=") === 0 ? path.substring(16).split(",") : []
        for (var i = 0; i < list.length; i++) { var r = repos[parseInt(list[i])]; if (r) trusted[r.url] = true }
    }
    property var outcome: null                    // how it went, for the banner, until it is closed or has been there for a while
    Timer { interval: 8000; running: !!root.outcome && !root.outcome.failed; onTriggered: root.outcome = null }
    property bool lookAsked: false                // the user tapped Refresh: show how it goes, whatever comes
    property var apps: []
    property var installed: []
    property var repos: []
    property string appsKey: ""
    property string installedKey: ""
    property string reposKey: ""
    property bool seenJob: false
    // where the hardware leaves two IHU versions open (3.1 and 3.2) the user is asked once, and again from InfoDialog
    property bool ihuOpen: !!(st && st.ihuCan && st.ihuCan.indexOf(",") > 0)
    property bool ihuAsk: false
    property string seenVersion: ""               // the service's version at the last poll
    // what the service says about updates of the Store itself (absent from a service older than this screen)
    property var upd: (st && st.update) ? st.update : ({ "source": false, "available": false, "pending": false, "version": "", "size": 0 })

    // the VBFs on the USB stick, or null with a service that knows nothing of them
    property var usb: (st && st.usb) ? st.usb : null

    // repositories that others have published, or null with a service that does not look for them
    property var discover: (st && st.discover) ? st.discover : null

    property bool canAuto: !!(st && st.autoAdd !== undefined && st.discover)       // an older service does not add any by itself
    property bool autoAdd: canAuto && st.autoAdd === true         // what Discover finds goes into the list by itself
    property bool addAsk: !st || st.addAsk !== false              // Discover asks before it adds one
    property var notify: (st && st.notify) ? st.notify : null      // the unit's notifications: which are on. null: the service is older
    property bool details: !!(st && st.details)                   // a card can be opened, to see all there is to know of the app
    property bool installAsk: !st || st.installAsk !== false      // so does the Apps tab before it installs one
    property bool uninstallAsk: !st || st.uninstallAsk !== false  // and the Installed tab before it removes one
    property string removing: ""                  // the ID of the app that is being removed

    // ---- talking to the service ------------------------------------------------
    function request(method, path, done) {
        var xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== 4) return
            var obj = null
            if (xhr.status === 200 || xhr.status === 404) {
                try { obj = JSON.parse(xhr.responseText) } catch (e) { obj = null }
            }
            done(obj)
        }
        xhr.open(method, root.api + path)
        xhr.send()
    }

    function poll(done) {
        request("GET", "/api/state", function (s) {
            if (!s) { misses++; if (misses > 3) online = false; if (done) done(); return }
            misses = 0
            var first = !online
            if (first) request("POST", "/api/shown", function (r) {})      // this screen works: an update is not on trial any more
            st = s                                // before online: the items on the screen look at both
            online = true
            if (done) done()
            hold()                                // before the lists change
            var k = JSON.stringify(s.apps)
            if (k !== appsKey) { appsKey = k; apps = s.apps }
            k = JSON.stringify(s.installed)
            if (k !== installedKey) { installedKey = k; installed = s.installed }
            k = JSON.stringify(s.repos)
            if (k !== reposKey) { reposKey = k; repos = s.repos }
            k = appsKey + installedKey + reposKey
            if (k !== offersKey) { offersKey = k; offers = together() }
            var shown = s.job.kind !== "refresh" && s.job.kind !== "" && s.job.kind !== "update" && s.job.kind !== "test"      // jobs that get the dialog
                        && (s.job.kind !== "uninstall" || (!s.job.running && s.job.error !== ""))      // a removal only if it went wrong
            if (s.job.running) {
                seenJob = true
                if (s.job.kind === "update" || s.job.kind === "uninstall") outcome = null
                if (shown) {
                    if (!progress.visible || !progress.running) progress.start(jobTitle(s.job))
                    else progress.title = jobTitle(s.job)
                    progress.selfUpdate = s.job.kind === "selfupdate"
                    progress.phase = s.job.phase; progress.done = s.job.done; progress.total = s.job.total
                }
            } else if (seenJob) {
                seenJob = false
                removing = ""
                if (s.job.kind === "refresh") {
                    lookAsked = false
                    if (!lookFailed(s)) lookTries = 0
                    else if (lookTries > 0 && lookTries < 6) lookAgain.restart()
                } else if (lookTries > 0 && lookTries < 6) lookAgain.restart()      // it may have taken the place of a look
                var said = s.job.error !== "" ? s.job.error
                         : s.job.kind === "install" ? s.job.app + (s.job.live ? " is installed and ready. No restart is needed."
                                                                             : " is installed. It appears after the next restart of the unit.") + keptText(s)
                         : s.job.kind === "selfupdate" ? (s.restartNeeded ? "Homebrew is now version " + s.version + ". This screen changes with it after the next restart of the unit."
                                                                            : "The new version is checked and ready. The Store's service starts again to use it.")
                         : ""
                if (shown) {
                    progress.title = jobTitle(s.job, true)
                    progress.finish(said, s.job.error !== "")
                    notice = ""
                } else notice = said
                if (s.job.kind === "update" && s.queue) outcome = outcomeOf(s.queue)
                if (s.job.kind === "uninstall" && !shown) outcome = { "title": jobTitle(s.job, true), "count": "", "part": 1, "failed": false,
                    "detail": s.job.live ? "No restart is needed." : "It disappears after the next restart of the unit." }
            }
            if (channelLook && !s.job.running) { channelLook = false; offerChannel(s) }
            // the service is another version than a moment ago: an update of the Store went in
            if (seenVersion !== "" && s.version !== seenVersion) {
                var now = I18n.tr("Homebrew is now version ", lang) + s.version + I18n.tr(". It closes once more to finish: open it again then.", lang)
                if (progress.visible) { progress.title = I18n.tr("Homebrew is updated", lang); progress.finish(now, false) }
                else notice = now
                lookWanted = true                 // the new service has not read anything yet
            }
            seenVersion = s.version
            if (first && s.apps.length === 0) lookWanted = true
            if (lookWanted && onScreen && !s.job.running) {
                lookWanted = false
                if (s.repos.length > 0 || (s.update && s.update.source)) {
                    lookedAt = Date.now()
                    lookTries++
                    request("POST", "/api/refresh?auto=1&lang=" + lang, function (r) { if (r && r.ok) seenJob = true; poll() })
                }
            }
            offerShare()
            tellShare()
        })
    }

    // The report about the hardware (core/store/telemetry.c): null where this build has none. The question comes once, ever, when
    // the first look at the repositories is over and nothing else is in front.
    property var telemetry: st && st.telemetry ? st.telemetry : null
    property bool shareAsked: false
    property string thanks: "The car metrics were shared. Thank you."      // the one line there that is no trouble
    property int shareTold: -1                    // the user has just pressed Share: 0 and up until it was said what came of it
    function tellShare() {
        if (shareTold < 0 || !telemetry || telemetry.preview) { shareTold = -1; return }
        var s = telemetry.state
        if (looking || busy || s === "sending") { shareTold = 0; return }
        if (s === "waiting" && ++shareTold < 3) return          // between the look at the repositories and the sending
        shareTold = -1
        notice = s === "failed" ? "The car metrics could not be sent. The next version of Homebrew can try again."
               : s === "waiting" ? "There is no internet connection. The car metrics are sent when there is one."
               : s === "sent" ? thanks : notice
    }
    function offerShare() {
        if (shareAsked || !telemetry || telemetry.asked || !online || !onScreen || compact || looking || busy || lookWanted || lookedAt === 0) return
        if (progress.visible || confirm.visible || settings.visible || info.visible || usbList.visible || discoverList.visible || keyboard.visible || searchKeys.visible
            || sourceChoice.visible || branchChoice.visible || versionChoice.visible || logs.visible) return
        shareAsked = true
        share.ask()
    }

    // after an installation from a USB stick: that it can be undone
    function keptText(s) {
        for (var i = 0; i < s.installed.length; i++) {
            var a = s.installed[i]
            if (a.name === s.job.app && a.previous) return "\n\nIf it does not work, Versions on the Installed tab goes back to " + a.previous.version + "."
        }
        return ""
    }

    // did the last look miss a repository or the update source for want of a connection
    function lookFailed(s) {
        if (s.update && s.update.error && s.update.error.indexOf("Cannot reach") === 0) return true
        for (var i = 0; i < s.repos.length; i++) if (!s.repos[i].loaded && s.repos[i].error.indexOf("Cannot reach") === 0) return true
        return false
    }

    function look() {
        lookAsked = true
        if (!looking) act("/api/refresh")
    }

    // "answered", if given, is called when the state after it is there
    function act(path, answered) {
        var add = path.indexOf("/api/repo/add") === 0
        var rp = path === "/api/refresh" ? path + "?lang=" + lang : path   // the service reads user/repo on GitCode first when the screen is Chinese
        notice = ""
        if (looking && !add && path.indexOf("/api/repo/") === 0) lookWanted = true         // it stops the refresh: do that again
        request("POST", rp, function (r) {
            if (!r) notice = I18n.tr("The Store service did not answer.", lang)
            else if (!r.ok) notice = r.error
            else if (add || path === "/api/allow?on=1" || path === "/api/cache/clear") { act("/api/refresh"); return }      // read it, or try again, at once
            if (r && r.ok && path.indexOf("/api/queue?") === 0) { seenJob = true; outcome = null }      // a quick one may be over before the next look
            poll(answered)
        })
    }

    // Removes an app, after the question. The banner and the app itself show how it goes; only a failure gets the dialog.
    function uninstall(item) {
        var path = "/api/uninstall?id=" + item.id
        if (!uninstallAsk) { remove(path); return }
        ask("Uninstall " + item.name + "?", "The app and its saved data are deleted from the unit.", path, "", "",
            st.uninstallAsk !== undefined ? "/api/ask?what=uninstall&on=0" : "")       // an older service cannot keep that choice
    }
    function remove(path) {
        var id = path.substring(path.indexOf("=") + 1), item = installedItem(id), name = item ? item.name : "The app"
        notice = ""; outcome = null; removing = id
        request("POST", path, function (r) {
            if (r && r.ok) seenJob = true         // it may be over before the next look at the service
            else { removing = ""; progress.title = name + " was not removed"; progress.finish(r ? r.error : "The Store service did not answer.", true) }
            poll()
        })
    }

    // Starts a job that is followed in the dialog: installing in another way than one after the other, updating the Store.
    function actShown(path, title) {
        notice = ""
        progress.start(title)
        request("POST", path, function (r) {
            if (!r) progress.finish(I18n.tr("The Store service did not answer.", lang), true)
            else if (!r.ok) progress.finish(r.error, true)
            else seenJob = true                   // a quick job may be over before the next look at the service
            poll()
        })
    }

    // to the tab on the right (1) or on the left (-1), if there is one
    function turn(step) {
        var to = root.tabs.indexOf(tab) + step
        if (to < 0 || to >= root.tabs.length) return
        tab = root.tabs[to]; notice = ""
        entering.stop(); pager.enter = step * 0.4 * width; entering.start()
    }

    // ---- the same app in several repositories
    // What the Apps tab lists, each app once. "same": the entries of all repositories that have it; "all": and those of
    // other apps with its ID; "app": the one that counts; "from": the repository the installed one came from, or -1.
    // An installed app follows the repository it came from: that another one has a higher number is no update.
    property var offers: []
    property string offersKey: ""
    function together() {
        var out = [], done = {}
        for (var i = 0; i < apps.length; i++) {
            var a = apps[i], key = a.id + " " + a.name.toLowerCase(), same = [], all = []
            if (done[key]) continue
            done[key] = true
            for (var k = 0; k < apps.length; k++) if (apps[k].id === a.id) { all.push(apps[k]); if (apps[k].name.toLowerCase() === a.name.toLowerCase()) same.push(apps[k]) }
            var inst = installedItem(a.id), from = inst ? sourceOf(inst) : -1, best = null, own = null
            for (k = 0; k < same.length; k++) {
                if (same[k].repo === from) own = same[k]
                if (!best || (same[k].supported !== false && (best.supported === false || same[k].versionCode > best.versionCode))) best = same[k]
            }
            out.push({ "app": own ? own : best, "same": same, "all": all, "from": own ? from : -1 })
        }
        return out
    }
    function installedItem(id) { for (var i = 0; i < installed.length; i++) if (installed[i].id === id) return installed[i]; return null }
    function sourceOf(item) {                     // another branch of it counts too, where the one it came from is not in the list
        var near = -1, was = item.repoLabel ? item.repoLabel.split("@")[0].toLowerCase() : ""
        for (var i = 0; i < repos.length; i++) {
            if (repos[i].url === item.repo) return i
            if (near < 0 && was !== "" && repoText(repos[i]).split("@")[0].toLowerCase() === was) near = i
        }
        return near
    }
    // several repositories could give it, and none of them is the one it came from
    function hasToChoose(offer) {
        var list = installedItem(offer.app.id) ? offer.same : offer.all, n = 0
        for (var i = 0; i < list.length; i++) if (list[i].supported !== false) n++
        return offer.from < 0 && n > 1
    }
    // ---- several apps one after the other
    function queuedAs(app) {
        if (!updating) return null
        for (var i = 0; i < st.queue.length; i++) {
            var q = st.queue[i]
            if (parseInt(q.id) === parseInt(app.id) && q.repo === app.repo && (q.state === "waiting" || q.state === "running")) return q
        }
        return null
    }
    // those that need no question of their own: from the repository they came from, or the only one, and made for this IHU
    function updatesIn(list) {
        var out = []
        for (var i = 0; i < list.length && out.length < 60; i++) {
            var a = list[i].app, inst = installedItem(a.id)
            if (a.state !== "update" || a.supported === false || a.madeFor === false || !inst || queuedAs(a) || hasToChoose(list[i])) continue
            if (strange(inst, a.repo)) continue
            out.push(a)
        }
        return out
    }
    // is it another repository than the installed app came from. One from a USB stick came from none: any that the user
    // has added will do, but not one that was added by itself
    function strange(inst, repo) { return sourceOf(inst) !== repo && (inst.repo.indexOf("https://") === 0 || (!!repos[repo] && repos[repo].auto === true)) }
    function namesOf(list, most) {
        var names = []
        for (var i = 0; i < list.length && i < most; i++) names.push(list[i].name)
        return names.join(", ") + (list.length > most ? I18n.tr(" and ", lang) + (list.length - most) + I18n.tr(" more", lang) : "")
    }
    function updateAll() {
        var list = []
        for (var i = 0; i < updates.length; i++) list.push(updates[i].repo + ":" + updates[i].id)
        var path = "/api/queue?apps=" + list.join(",")
        if (!installAsk) { act(path); return }
        ask(I18n.tr("Update ", lang) + count(updates.length, "app") + "?", namesOf(updates, 8) + "\n\nThey are updated one after the other, from the repositories they came from. You can go on using Homebrew meanwhile.\n\n"
            + "Apps run with full access to the head unit. Install only from sources you trust.", path, "", "", "/api/ask?what=install&on=0")
    }
    function outcomeOf(queue) {
        var good = 0, news = 0, later = 0, failed = 0, skipped = 0, bad = []
        for (var i = 0; i < queue.length; i++) {
            var q = queue[i]
            if (!q.update) news++
            if (q.state === "done") { good++; if (!q.live) later++ }
            else if (q.state === "failed") { failed++; bad.push(queue.length > 1 ? q.name + ": " + q.error : q.error) }
            else skipped++
        }
        if (queue.length === 0) return null
        var did = news === 0 ? "updated" : "installed", all = good === queue.length
        if (skipped > 0) bad.push(count(skipped, "app") + (skipped === 1 ? " was" : " were") + " not started.")
        return { "title": queue.length === 1 ? queue[0].name + (all ? " is " : " was not ") + did : (all ? "" : good + I18n.tr(" of ", lang)) + count(queue.length, "app") + " " + did,
                 "detail": bad.length > 0 ? bad.join("\n") : later > 0 ? I18n.tr("Finished after the next restart of the unit.", lang) : I18n.tr("Ready to use.", lang),
                 "count": "", "part": 1, "failed": failed > 0 }
    }

    // one entry of the list, after the question that belongs to it
    function install(app) {
        var conflict = app.state === "conflict", foreign = app.madeFor === false, source = repoText(repos[app.repo])
        var inst = conflict ? null : installedItem(app.id)
        var moves = !!inst && strange(inst, app.repo)        // it came from another repository
        var path = "/api/install?repo=" + app.repo + "&id=" + app.id + (conflict ? "&replace=1" : "")
        var working = (app.state === "update" ? "Updating " : "Installing ") + app.name
        if (canQueue && !conflict) { path = "/api/queue?apps=" + app.repo + ":" + app.id; working = "" }      // shown on the app itself, and more can be tapped meanwhile
        if ((!installAsk || (repos[app.repo] && trusted[repos[app.repo].url])) && !conflict && !foreign && !moves) { goingTo = ""; if (working !== "") actShown(path, working); else act(path); return }
        ask(conflict ? "This conflicts with an installed app" : moves ? "Get " + app.name + " from another repository?"
                     : (app.state === "update" ? "Update " : "Install ") + app.name + " " + app.version + "?",
            (conflict ? app.name + " has the same ID as " + app.conflict + ", which is installed. The unit can have only one of them.\n\n"
                        + "If you go on, " + app.conflict + " and its saved data are deleted, and " + app.name + " " + app.version + " takes its place.\n\n" : "")
            + (moves ? "You have version " + inst.version + " from " + repoText({ "label": inst.repoLabel, "url": inst.repo }) + ". Version " + app.version + " from " + source
                       + " takes its place. The saved data stays, and updates come from there after that." : "From: " + source)
            + (foreign ? "\n\nThis app is not made for your IHU" + (st.ihu ? " " + st.ihu.replace(", ", " or ") : "") + ". It may not work, or cause trouble." : "")
            + "\n\nApps run with full access to the head unit. Install only from sources you trust."
            + (conflict || foreign || moves ? "" : "\n\nAfter a yes, a tap is enough for other apps from there, until Homebrew starts again."),
            path, working, conflict ? "Replace" : "", conflict || foreign || moves ? "" : "/api/ask?what=install&on=0")        // these three always ask
    }

    // the versions of an installed app: the one listed now, and the older ones. The repository it came from counts;
    // where that lists it no more, any other that does.
    function versionsOf(item) {
        var from = null
        for (var i = 0; i < apps.length; i++) {
            var a = apps[i], r = repos[a.repo]
            if (a.id === item.id && a.state !== "conflict" && a.versions && a.versions.length > 0 && (!from || (r && r.url === item.repo))) from = a
        }
        var kept = keptOf(item.previous, item.id)
        if (!from) return kept.length === 0 ? null : { "name": item.name, "code": item.versionCode, "self": false, "path": "",
                                                       "list": [{ "version": item.version, "versionCode": item.versionCode, "supported": true }].concat(kept) }
        return { "name": item.name, "code": item.versionCode, "self": false, "path": "/api/install?repo=" + from.repo + "&id=" + from.id + "&version=",
                 "list": [{ "version": from.version, "versionCode": from.versionCode, "supported": from.supported }].concat(from.versions, kept) }
    }
    function keptOf(p, id) { return p ? [{ "version": p.version, "versionCode": p.versionCode, "supported": true, "path": "/api/previous?id=" + id }] : [] }
    function pictureOf(item) { return item.icon ? api + item.icon : "" }
    // and those of Homebrew itself
    property var ownVersions: (st && ((upd.older && upd.older.length > 0) || upd.previous))
        ? { "name": "Homebrew", "code": -1, "self": true, "path": "/api/selfupdate?version=", "list": keptOf(upd.previous, st.storeId).concat(upd.older ? upd.older : []) } : null

    function changeVersion(about, v) {
        var older = about.self || v.path || v.versionCode < about.code
        ask((older ? I18n.tr("Go back to ", lang) : "Install ") + about.name + " " + v.version + "?",
            about.self ? I18n.tr("Homebrew closes on the way: open it again then. Your repositories and apps stay. It will offer you the update to the newest version again.", lang)
                       : I18n.tr("The app's saved data stays.", lang) + (older ? I18n.tr(" It may have been changed by the newer version, so the older one may not understand all of it.", lang) : ""),
            v.path ? v.path : about.path + v.versionCode, (about.self ? I18n.tr("Changing ", lang) : I18n.tr("Installing ", lang)) + about.name + (about.self ? I18n.tr(" to ", lang) + v.version : ""))
        askedFor = v.version
    }
    // a file on the USB stick
    function installUsb(f) {
        var what = (f.name + " " + f.version).trim(), over = f.state === "conflict", path = "/api/usb/install?look=" + usb.look + "&n=" + f.n
        var text = f.file + "\n\n" + (f.self ? "Homebrew closes on the way: open it again then. Your repositories and apps stay. "
                                    : f.state === "available" ? "" : over ? "" : "The app's saved data stays. ")
        askedFor = f.self ? f.version : ""
        if (over) text += f.conflict + I18n.tr(" has the same ID, so only one of the two can be installed. ", lang) + f.conflict + I18n.tr(" and its saved data are deleted.", lang)
        else if (f.state === "available") text += I18n.tr("Only install files from people you trust. Leave the stick in until it is done.", lang)
        else text += I18n.tr("Version ", lang) + f.installedVersion + I18n.tr(" is kept, and can be gone back to. Leave the stick in until it is done.", lang)
        ask(over ? I18n.tr("This conflicts with an installed app", lang) : f.state === "update" ? "Update " + f.name + I18n.tr(" to ", lang) + f.version + "?" : (f.state === "older" ? I18n.tr("Go back to ", lang) : "Install ") + what + "?", text,
            path + (over ? "&replace=1" : ""), f.self ? "Changing Homebrew to " + f.version : I18n.tr("Installing ", lang) + f.name, over ? I18n.tr("Replace", lang) : "")
    }
    property string askedFor: ""
    property string goingTo: ""                   // the older Homebrew that is being put in, after the yes

    function jobTitle(j, over) {
        if (j.kind === "selfupdate" && goingTo !== "") return over ? (j.error !== "" ? "Homebrew was not changed" : "Homebrew " + goingTo + " is ready") : "Changing Homebrew to " + goingTo
        if (j.kind === "selfupdate") return over ? (j.error !== "" ? "Homebrew was not updated" : st.restartNeeded ? I18n.tr("Homebrew is updated", lang) : "Update downloaded") : I18n.tr("Updating Homebrew", lang)
        var name = j.app !== "" ? j.app : "The app"
        if (j.kind === "uninstall") return over ? (j.error !== "" ? name + " was not removed" : name + " removed") : I18n.tr("Uninstalling ", lang) + name
        return over ? (j.error !== "" ? name + " was not installed" : name + " installed") : I18n.tr("Installing ", lang) + name
    }

    // Adds a repository and reads it straight away. "replaces" is the index of the
    // entry this address corrects (-1 for a new one): it goes once the new one is in.
    function addRepo(address, replaces) {
        notice = ""
        if (replaces >= 0 && repos[replaces] && (repos[replaces].url === address || repoText(repos[replaces]) === address)) return
        if (replaces >= 0) request("POST", "/api/repo/remove?index=" + replaces, function (x) {
            request("POST", "/api/repo/add?url=" + encodeURIComponent(address), function (r) {
                if (!r) { notice = I18n.tr("The Store service did not answer.", lang); return }
                if (!r.ok) { keyboard.refuse(r.error); return }
                act("/api/refresh")
            })
        })
        else request("POST", "/api/repo/add?url=" + encodeURIComponent(address), function (r) {
            if (!r) { notice = I18n.tr("The Store service did not answer.", lang); return }
            if (!r.ok) { keyboard.refuse(r.error); return }
            act("/api/refresh")
        })
    }

    // uses a repository and reads it straight away, or keeps it in the list without its apps
    function switchRepo(index, on) {
        notice = ""
        if (looking && !on) lookWanted = true
        request("POST", "/api/repo/switch?index=" + index + "&on=" + (on ? 1 : 0), function (r) {
            if (!r || !r.ok) { notice = r ? r.error : I18n.tr("The Store service did not answer.", lang); return }
            if (on) act("/api/refresh")
            else poll()
        })
    }

    // looks at another branch of a repository, and reads it straight away
    function pickBranch(index, branch) {
        notice = ""
        request("POST", "/api/repo/branch?index=" + index + "&name=" + encodeURIComponent(branch), function (r) {
            if (!r || !r.ok) { notice = r ? r.error : I18n.tr("The Store service did not answer.", lang); return }
            act("/api/refresh")
        })
    }

    // where Homebrew's own updates come from: "" for the releases, or a beta. Reads it, then offers its newest build
    property bool channelLook: false
    function ownBranches() {
        var betas = upd.channels ? upd.channels : [], list = [""].concat(betas)
        if (upd.channel && betas.indexOf(upd.channel) < 0) list.push(upd.channel)
        return { "index": -2, "branches": list, "branch": upd.channel ? upd.channel : "", "defaultBranch": "",
                 "name": betas.length > 0 ? I18n.tr("Releases are tried in a car. Betas are not, and may not work.", lang) : I18n.tr("There are no betas right now.", lang) }
    }
    function pickChannel(name) {
        notice = ""
        request("POST", "/api/channel?name=" + encodeURIComponent(name), function (r) {
            if (!r || !r.ok) { notice = r ? r.error : I18n.tr("The Store service did not answer.", lang); return }
            request("POST", "/api/refresh", function (x) {
                if (!x || !x.ok) { notice = x ? x.error : I18n.tr("The Store service did not answer.", lang); return }
                channelLook = true; seenJob = true; poll()
            })
        })
    }
    function offerChannel(s) {
        var up = s.update, from = up.channel ? I18n.tr("the beta ", lang) + up.channel : I18n.tr("the releases", lang), old = up.older && up.older.length > 0 ? up.older[0] : null
        var text = I18n.tr("This is the newest build from ", lang) + from + ". " + (up.channel ? I18n.tr("It was not tried in a car and may not work. ", lang) : "")
                   + "Homebrew closes on the way: open it again then. Your repositories and apps stay."
        if (up.error !== "") tell(I18n.tr("Updates come from ", lang) + from, "It could not be read: " + up.error)
        else if (up.available) ask(I18n.tr("Install Homebrew ", lang) + up.version + "?", text, "/api/selfupdate", I18n.tr("Updating Homebrew", lang))
        else if (old && old.versionCode === up.newestCode && old.supported) {
            askedFor = old.version
            ask(I18n.tr("Install Homebrew ", lang) + old.version + "?", text + " It has a lower number than the one you have.", "/api/selfupdate?version=" + old.versionCode, "Changing Homebrew to " + old.version)
        } else tell(I18n.tr("Updates come from ", lang) + from, I18n.tr("You have its newest build already, ", lang) + s.version + ".")
    }

    // a repository as a person would type it: aaa/bbb for GitHub, example.org/apps for a web address
    function repoText(r) { return r ? (r.label ? r.label : r.url) : "" }

    function allOff() {
        for (var i = 0; i < repos.length; i++) if (repos[i].on !== false) return false
        return repos.length > 0
    }

    // the message of a repository that could not be reached, "" when all is well
    function netError() {
        for (var i = 0; i < repos.length; i++) if (!repos[i].loaded && repos[i].error.indexOf("Cannot reach") === 0) return repos[i].error
        return ""
    }

    // asks first; "path" is requested on a yes, followed in the dialog when "working" gives it a title
    function ask(title, detail, path, working, word, unasked) { confirm.ask(title, detail, path, working, word, unasked) }
    function tell(title, detail) { confirm.ask(title, detail, "") }

    function count(n, what) { return lang === "zh" ? n + " " + I18n.tr(what, lang) : n + " " + what + (n === 1 ? "" : "s") }
    function sizeText(n) { return Phases.size(n) }
    function versionsText(list) {
        var out = []
        for (var i = 0; list && i < list.length; i++) out.push(list[i].version)
        return out.join(", ")
    }
    // what a card says when it is opened. app: as a repository lists it, or null; item: as it is installed, or null
    function factsOf(app, item, unread) {
        var r = app ? repos[app.repo] : null, out = [], id = (app || item).id
        if (app) out.push([item ? "Newest version" : "Version", app.version + " (number " + app.versionCode + ")"])
        if (item) out.push(["Installed version", item.version + " (number " + item.versionCode + ")"])
        else out.push(["Installed", app.state === "self" ? "Yes, this is the Store" : app.state === "foreign" ? "Yes, but not by the Store" : "No"])
        if (app) out.push(["Download size", sizeText(app.size)], ["Made for", app.ihu ? "IHU " + app.ihu : "Every IHU version"], ["Author", app.author])
        out.push(["App ID", id])
        if (item) out.push(["Starts with the car", st && parseInt(st.autostart) === parseInt(id) ? "Yes" : ""], ["Kept to go back to", item.previous ? item.previous.version : ""])
        if (app) out.push(["Older versions", versionsText(app.versions)], ["Description", unread ? app.summary : "", true])
        out.push(["Repository", r ? (r.name !== "" ? r.name + "  (" + repoText(r) + ")" : repoText(r)) : item ? (item.repoLabel ? item.repoLabel : item.repo) : "", true])
        out.push(["Folder on the unit", item && item.folder ? item.folder : app ? app.folder : "", true])
        if (app) out.push(["Package", app.url, true], ["SHA-256 of the package", app.sha256, true])
        return out
    }
    function listedAs(item) {                     // what the repositories list for one that is installed, or null
        for (var i = 0; i < offers.length; i++) if (parseInt(offers[i].app.id) === parseInt(item.id) && offers[i].app.state !== "conflict") return offers[i].app
        return null
    }

    function jobText() {
        if (!(busy || looking) || (progress.visible && !root.compact)) return ""
        if (st && st.job.kind === "test") return ""       // of updates in the background: only a failure is shown
        // shown when the app is opened, too; only what it tries again without a connection, every 20 seconds, is not
        if (looking && !lookAsked && !channelLook && (root.compact || (lookTries > 1 && apps.length > 0))) return ""
        var s = jobSays()
        return s.title + ": " + s.detail + (s.count !== "" ? "  " + s.count : "")
    }

    // the switch in the settings for updates without the screen
    function backText() {
        var b = back
        if (!b) return ""
        if (b.state === "first" || b.state === "second") return b.note !== "" ? "The test did not get through. " + b.note : "On. Updates begin after the car has been off and starts again."
        if (b.state === "on") return b.step !== "" ? "On. " + b.step + "." : b.note !== "" ? "On. " + b.note : b.last !== "" ? "On. " + b.last + "." : "On. Looks for updates at every start of the car."
        return "Updates apps and Homebrew when the car starts, without opening Homebrew. A test run comes first."
    }
    function backAsk() {
        ask("Update in the background?", "When the car starts and has internet, Homebrew updates your apps and then itself. You do not have to open it. An app that is open is closed while it is updated.\n\n"
            + "First comes a test run that installs nothing. Part 1 runs now, part 2 when the unit has been off and starts again. Updates begin only when both went through.\n\n"
            + "If anything crashes on the way, or the car is switched off in the middle of a step, this is switched off at once. A USB stick with a file named homebrew_recovery on it switches it off too.",
            "/api/background?on=1", "", "Start test")
    }

    // the same in pieces, for JobBanner; part: how much is done, 0 to 1, or -1 if that is not known
    function jobSays() {
        var says = { "title": "", "detail": "", "count": "", "part": -1 }
        if (!st) return says
        var j = st.job
        if (j.kind === "update") {
            var at = 0
            for (var k = 0; k < st.queue.length; k++) if (st.queue[k].state === "running") at = k
            var q = st.queue[at], waiting = 0
            for (k = 0; k < st.queue.length; k++) if (st.queue[k].state === "waiting") waiting++
            says.title = (q && !q.update ? I18n.tr("Installing ", lang) : I18n.tr("Updating ", lang)) + (j.app !== "" ? j.app : q ? q.name : "")
            says.detail = Phases.text(j.phase, j.done, j.total)
            if (j.total > 0) says.part = Math.min(1, j.done / j.total)
            if (st.queue.length > 1) says.count = (at + 1) + I18n.tr(" of ", lang) + st.queue.length
            says.waiting = waiting
            says.line = says.title + "  |  " + says.detail
            return says
        }
        if (j.kind === "uninstall") {
            says.title = says.line = jobTitle(j)
            says.detail = "The app and its saved data are being deleted"
            return says
        }
        if (j.kind !== "refresh") {
            says.title = j.kind === "install" ? "Installing " + j.app : "Updating Homebrew"
            says.detail = j.phase
            if (j.total > 0) { says.part = Math.min(1, j.done / j.total); says.count = Math.floor(says.part * 100) + "%" }
            return says
        }
        says.title = I18n.tr("Refreshing", lang)
        says.detail = j.phase === "checking for updates" ? I18n.tr("Looking for a newer Homebrew", lang) : j.phase === "allowing internet access" ? I18n.tr("Allowing internet access", lang)
                      : j.phase === "looking for branches" ? I18n.tr("Looking for branches", lang) + (j.app !== "" ? I18n.tr(" of ", lang) + j.app : "") : j.phase === "downloading" ? I18n.tr("Reading repositories", lang) : I18n.tr("Starting", lang)
        if (j.phase !== "downloading") return says
        var all = 0, at = 0
        for (var i = 0; i < repos.length; i++) {          // j.app is the address of the one that is read
            if (repos[i].on === false) continue
            all++
            if (repos[i].url === j.app) { at = all; says.detail = I18n.tr("Reading ", lang) + (repos[i].name !== "" ? repos[i].name : repoText(repos[i])) }
        }
        if (at > 0 && all > 1) says.count = at + I18n.tr(" of ", lang) + all
        return says
    }

    Timer { interval: root.busy || root.looking || !root.online || (root.discover && root.discover.looking) ? 500 : 1500; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.poll() }

    // not in the place on the home screen: the unit's own banner has the name there, and every line counts
    StoreHeader { id: header; store: root; visible: !root.widget || root.compact; width: parent.width; onInfoAsked: info.open(); onSettingsAsked: settings.open() }
    BottomBar {
        id: bottomBar
        store: root
        anchors.bottom: parent.bottom; width: parent.width
    }

    // ---- the small tile: a summary only --------------------------------------------
    Text {
        visible: root.compact
        anchors.top: header.bottom; anchors.topMargin: 20 * u; x: 28 * u; width: parent.width - 56 * u
        wrapMode: Text.WordWrap; color: M.text2; font.pixelSize: 26 * u
        text: !root.online ? I18n.tr("Starting the Store service...", lang)
              : root.jobText() !== "" ? root.jobText()
              : root.installed.length + I18n.tr(" app(s) installed, ", lang) + root.offers.length + I18n.tr(" available. Open to manage.", lang)
    }

    Item {
        id: page
        visible: !root.compact
        anchors.top: header.visible ? header.bottom : parent.top; anchors.bottom: bottomBar.top; width: parent.width

        StoreTabs { id: tabs; store: root; width: parent.width - (header.visible ? 0 : 180 * u) }
        SettingsButton {
            u: root.u
            visible: !header.visible
            anchors.right: infoButton.left; anchors.rightMargin: 20 * u; anchors.verticalCenter: tabs.verticalCenter
            onClicked: settings.open()
        }
        InfoButton {
            id: infoButton
            u: root.u
            visible: !header.visible
            anchors.right: parent.right; anchors.rightMargin: 20 * u; anchors.verticalCenter: tabs.verticalCenter
            onClicked: info.open()
        }
        StatusLines { id: status; store: root; anchors.top: tabs.bottom; anchors.topMargin: 14 * u; x: 20 * u; width: parent.width - 40 * u }
        // below the lists: they stay where they are when it comes, so that the next tap hits what was aimed at
        JobBanner { id: jobs; store: root; x: 20 * u; width: parent.width - 40 * u; anchors.bottom: parent.bottom; anchors.bottomMargin: bottomBar.visible ? 0 : Math.min(14 * u, height) }
        Item {
            id: pager                             // the tab shown; SwipeList.qml tells when to turn to another one
            property real enter: 0                // a new page comes in from its side
            property real slip: root.tab === "apps" ? appsTab.slip : root.tab === "installed" ? installedTab.slip : reposTab.slip
            clip: true
            NumberAnimation { id: entering; target: pager; property: "enter"; to: 0; duration: 180; easing.type: Easing.OutCubic }
            anchors.top: status.bottom; anchors.topMargin: 14 * u; anchors.bottom: jobs.top; anchors.bottomMargin: Math.min(12 * u, jobs.height); width: parent.width
          Item {
            x: Math.round(20 * u) + pager.slip + pager.enter; width: parent.width - 2 * Math.round(20 * u); height: parent.height
            AppsTab { id: appsTab; store: root; anchors.fill: parent; visible: root.tab === "apps"; onSearchAsked: searchKeys.ask(appsTab); onSourcesAsked: sourceChoice.open(offer) }
            InstalledTab { id: installedTab; store: root; anchors.fill: parent; visible: root.tab === "installed"; onVersionsAsked: versionChoice.open(root.versionsOf(item)) }
            ReposTab { id: reposTab; store: root; anchors.fill: parent; visible: root.tab === "repos"; onDiscoverAsked: discoverList.open(); onUsbAsked: usbList.open(); onAddAsked: keyboard.open(); onEditAsked: keyboard.edit(index, address); onBranchAsked: branchChoice.open(repo) }
          }
        }
    }

    // ---- over everything else; the settings first: what is asked from there comes over them ----
    SettingsPage { id: settings; anchors.fill: parent; store: root; onChannelAsked: branchChoice.open(root.ownBranches()); onLogDaysAsked: logDays.open(); onReportAsked: share.look() }
    UsbDialog { id: usbList; anchors.fill: parent; store: root }
    DiscoverDialog { id: discoverList; anchors.fill: parent; store: root; onSearchAsked: searchKeys.ask(discoverList) }
    SourceDialog { id: sourceChoice; anchors.fill: parent; store: root }
    ConfirmDialog {
        id: confirm
        anchors.fill: parent
        u: root.u
        lang: root.lang
        onAccepted: {
            root.trust(action)
            if (ticked) request("POST", never, function (r) { if (!r || !r.ok) notice = r ? r.error : "The choice could not be saved." })
            root.goingTo = /^\/api\/(selfupdate\?version=|usb\/|previous\?id=0x000000C1)/.test(action) ? root.askedFor : ""
            if (action.indexOf("/api/uninstall?") === 0) root.remove(action); else if (doing !== "") root.actShown(action, doing); else root.act(action)
        }
    }
    JobDialog { id: progress; anchors.fill: parent; u: root.u; lang: root.lang }
    BranchDialog { id: branchChoice; anchors.fill: parent; store: root }
    VersionDialog { id: versionChoice; anchors.fill: parent; store: root }
    InfoDialog { id: info; anchors.fill: parent; store: root; onLogsAsked: logs.open(); onVersionsAsked: versionChoice.open(root.ownVersions); onShareAsked: share.askAgain() }
    LogDaysDialog { id: logDays; anchors.fill: parent; store: root }
    TelemetryDialog { id: share; anchors.fill: parent; store: root }
    Diagnostics { id: logs; anchors.fill: parent; u: root.u; store: root }
    Keyboard {
        id: keyboard
        anchors.fill: parent
        u: Math.min(root.width / 768, root.height / 830)
        lang: root.lang
        onAccepted: { root.tab = "repos"; root.addRepo(text, editIndex) }
    }
    Keyboard {
        id: searchKeys
        anchors.fill: parent
        u: keyboard.u
        lang: root.lang
        searching: true
        property var where: discoverList          // what is searched
        function ask(what) { where = what; edit(-1, what.query) }
        about: where.countText(text)              // what it would find, while it is typed
        onAccepted: where.search(text)
    }
}

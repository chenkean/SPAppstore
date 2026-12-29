// SPAppstore - the app itself (main.qml puts it into place). QtQuick 2.0 only, as on the IHU's Qt 5.1.
// All work is done by the Store service. This file holds the state it gives and the requests it takes
// over the loopback API (core/api.c); the parts of the screen are in files of their own.
import QtQuick 2.0

Rectangle {
    id: root
    width: 768; height: 1024
    color: plane.storeColors.surface
    clip: true

    property string api: "http://127.0.0.1:47112"
    property bool widget: height < 600            // the place on the home screen, 748 x 397
    property real u: widget ? Math.max(0.70, Math.min(0.86, height / 502)) : width / 768
    property real pageInset: (widget ? 24 : 28) * u
    property bool compact: height < 250           // too small for anything but a summary
    property bool canFullScreen: false
    // Every opening of the app reads the repositories and looks for a newer Store. The unit often only hides
    // the app and shows the same screen again, and the service runs on, so neither one starting is enough.
    property bool onScreen: true
    property bool logSessionPending: true        // reset store.log once for each opening; never keep previous sessions
    property bool lookWanted: true                // do it as soon as the service is free
    property double lookedAt: 0
    property int lookTries: 0                     // the phone's connection may come up later than the app
    onOnScreenChanged: {
        if (!onScreen) cancelPendingRestart()
        else {
            logSessionPending = true
            if (Date.now() - lookedAt > 60000) { lookTries = 0; lookWanted = true }
        }
    }
    Timer { id: lookAgain; interval: 20000; onTriggered: root.lookWanted = true }
    signal fullScreenAsked()
    signal restartRequested()
    property bool bridgeAvailable: false
    property int restartPhase: 0   // idle, checking, requested
    property int restartSerial: 0
    property bool restartReady: online && onScreen && !compact && !busy && restartPhase === 0 && !progress.visible
    function askRestart() {
        if (!restartReady) return
        restartDialog.ask("重启车机？", "请先停车。重启会暂时中断导航、音乐和通话。", "reboot-unit", "")
    }
    function cancelPendingRestart() {
        restartDialog.visible = false
        if (restartPhase === 1) {
            restartSerial++
            restartTimeout.stop()
            restartPhase = 0
        }
    }
    function beginRestart() {
        if (!restartReady) return
        var serial = ++restartSerial
        restartPhase = 1
        restartTimeout.interval = 4000
        restartTimeout.restart()
        /* Same command as upstream GitHub: POST /api/reboot. The service checks for a running job and returns
         * before its worker thread calls KernelIoControl / SetSystemPowerState on the unit. */
        request("POST", "/api/reboot", function(r) {
            if (serial !== restartSerial || restartPhase !== 1) return
            restartTimeout.stop()
            if (!r || !r.ok) {
                restartSerial++
                restartPhase = 0
                if (onScreen && !progress.visible) tell("未能重启车机", r && r.error ? r.error : "商店服务未响应，请稍后重试。")
                return
            }
            restartPhase = 2
            restartTimeout.interval = 15000
            restartTimeout.restart()
        })
    }
    function restartReported(code) {
        if (restartPhase !== 2) return
        if (code === 0) return
        restartTimeout.stop()
        restartSerial++
        restartPhase = 0
        var why = code === -1 ? "系统没有提供重启接口。"
                : code === -2 ? "界面正在切换，请稍后再试。"
                : code === -3 ? "未能启动重启任务。"
                : code === -4 ? "已有重启请求正在处理。"
                : "系统返回错误码 " + code + "。请稍后手动重启车机。"
        tell("未能重启车机", why)
    }
    Timer {
        id: restartTimeout
        repeat: false
        onTriggered: {
            var sent = root.restartPhase === 2
            root.restartSerial++
            root.restartPhase = 0
            root.tell(sent ? "未确认重启" : "本次未重启", sent ? "未检测到车机重启，请稍后手动检查。" : "商店服务未及时响应，请稍后再试。")
        }
    }
    onCompactChanged: if (compact) cancelPendingRestart()
    property var st: null                         // last state from the service
    property bool online: false
    property int misses: 0
    property string tab: "apps"
    property var tabs: ["apps", "installed"]
    property string notice: ""                    // one-line message under the header
    property bool busy: !!(st && st.job.running)
    // a removal needs no network and does not wait for a refresh, which can hang for minutes without a connection
    property bool canRemove: online && (!busy || st.job.kind === "refresh")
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
    property bool forcedUpdating: false           // mandatory update mission is active, including retry wait
    property bool forcedRequestInFlight: false
    property int forcedRetryDelay: 5000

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
        if (method === "POST") xhr.setRequestHeader("X-Sensus-View", "1")
        xhr.send()
    }

    function poll() {
        request("GET", "/api/state", function (s) {
            if (!s) { misses++; if (misses > 3) online = false; return }
            misses = 0
            var first = !online
            st = s                                // before online: the items on the screen look at both
            online = true
            var k = JSON.stringify(s.apps)
            if (k !== appsKey) { appsKey = k; apps = s.apps }
            k = JSON.stringify(s.installed)
            if (k !== installedKey) { installedKey = k; installed = s.installed }
            k = JSON.stringify(s.repos)
            if (k !== reposKey) { reposKey = k; repos = s.repos }
            var shown = s.job.kind !== "refresh" && s.job.kind !== ""      // jobs that get the dialog
            if (s.job.running) {
                cancelPendingRestart()
                seenJob = true
                if (shown) {
                    if (!progress.visible || !progress.running) progress.start(jobTitle(s.job), root.forcedUpdating && s.job.kind === "selfupdate")
                    else progress.title = jobTitle(s.job)
                    progress.selfUpdate = s.job.kind === "selfupdate"
                    progress.phase = s.job.phase; progress.done = s.job.done; progress.total = s.job.total
                }
            } else if (seenJob) {
                seenJob = false
                if (s.job.kind === "refresh") {
                    if (!lookFailed(s)) lookTries = 0
                    else if (lookTries > 0 && lookTries < 6) lookAgain.restart()
                } else if (lookTries > 0 && lookTries < 6) lookAgain.restart()      // it may have taken the place of a look
                var said = s.job.error !== "" ? s.job.error
                         : s.job.kind === "install" ? (s.job.live ? "应用已安装，可直接使用。"
                                                                  : "请点右下角「重启车机」，重启后查看应用图标。")
                         : s.job.kind === "uninstall" ? s.job.app + (s.job.live ? " 已卸载，无需重启。"
                                                                               : " 已卸载，图标将在下次车机重启后消失。")
                         : s.job.kind === "selfupdate" ? (s.restartNeeded ? "商店已更新至 " + s.version + "，界面将在下次车机重启后更新。"
                                                                            : "新版本已下载并通过校验。请稍后重新打开商店。")
                         : ""
                if (shown) {
                    if (root.forcedUpdating && s.job.kind === "selfupdate") {
                        if (s.job.error !== "") root.forcedWaitRetry(said)
                        else {
                            root.forcedUpdating = false
                            root.forcedRequestInFlight = false
                            root.forcedRetryDelay = 5000
                            progress.title = jobTitle(s.job, true)
                            progress.finish(said, false)
                        }
                    } else {
                        progress.title = jobTitle(s.job, true)
                        progress.finish(said, s.job.error !== "")
                    }
                    notice = ""
                } else notice = said
            }
            // the service is another version than a moment ago: an update of the Store went in
            if (seenVersion !== "" && s.version !== seenVersion) {
                var now = "商店已更新至 " + s.version + "。商店将再次关闭，完成后请重新打开。"
            if (progress.visible) { progress.title = "App Store 已更新"; progress.finish(now, false) }
                else notice = now
                lookWanted = true                 // the new service has not read anything yet
            }
            seenVersion = s.version
            if (first && s.apps.length === 0) lookWanted = true
            if (lookWanted && onScreen && !s.job.running && !restartDialog.visible && restartPhase === 0) {
                lookWanted = false
                if (s.repos.length > 0 || (s.update && s.update.source)) {
                    lookedAt = Date.now()
                    lookTries++
                    request("POST", "/api/refresh", function (r) { if (r && r.ok) seenJob = true; poll() })
                }
            }
            root.maybeForceUpdate()
            if (root.logSessionPending && online) {
                root.logSessionPending = false
                request("POST", "/api/logs/session", function (r) {
                    if (!r || !r.ok) root.logSessionPending = true
                })
            }
            if (root.forcedUpdating && !root.forcedRequestInFlight && !s.job.running &&
                s.job.kind !== "selfupdate" && !forcedRetry.running)
                root.forcedWaitRetry("强制更新任务未启动，正在重新尝试。")
        })
    }

    // did the last look miss a repository or the update source for want of a connection
    function lookFailed(s) {
        if (s.update && s.update.error && s.update.error.indexOf("连接失败") === 0) return true
        for (var i = 0; i < s.repos.length; i++) if (!s.repos[i].loaded && s.repos[i].error.indexOf("连接失败") === 0) return true
        return false
    }

    function act(path) {
        notice = ""
        request("POST", path, function (r) {
            if (!r) notice = "商店服务未响应。"
            else if (!r.ok) notice = r.error

            poll()
        })
    }

    // Pull-down on the Apps list, or the normal refresh action: always use the built-in application centre.
    function refreshNow() {
        if (!online || busy || restartPhase !== 0 || progress.visible) return
        notice = ""
        request("POST", "/api/refresh", function (r) {
            if (!r) notice = "商店服务未响应，请稍后重试。"
            else if (!r.ok) notice = r.error
            else { seenJob = true; poll() }
        })
    }

    // Mandatory self-update. No confirmation and no dismiss: a newer same-ID app store is downloaded automatically.
    function maybeForceUpdate() {
        if (!online || forcedUpdating || forcedRequestInFlight || restartPhase !== 0) return
        if (!upd.available || !upd.version || busy) return
        forcedUpdating = true
        forcedRetryDelay = 5000
        sendForcedUpdate()
    }

    function sendForcedUpdate() {
        if (!forcedUpdating || forcedRequestInFlight) return
        if (!upd.available || !upd.version) {
            forcedUpdating = false; progress.forced = false; progress.note = ""
            return
        }
        if (!online || busy || restartPhase !== 0) {
            forcedRetry.interval = 2000
            forcedRetry.restart()
            return
        }
        forcedRequestInFlight = true
        progress.start("正在更新 App Store", true)
        progress.selfUpdate = true
        progress.title = "正在更新 App Store"
        request("POST", "/api/selfupdate", function (r) {
            forcedRequestInFlight = false
            if (!r || !r.ok) {
                forcedWaitRetry(r && r.error ? r.error : "商店服务未响应。")
                return
            }
            seenJob = true
            poll()
        })
    }

    function forcedWaitRetry(why) {
        forcedUpdating = true
        forcedRequestInFlight = false
        progress.title = "App Store 更新未完成"
        progress.finish(why, true, true)
        forcedRetry.interval = forcedRetryDelay
        forcedRetryDelay = Math.min(30000, forcedRetryDelay * 2)
        forcedRetry.restart()
    }

    Timer {
        id: forcedRetry
        repeat: false
        onTriggered: if (root.forcedUpdating) root.sendForcedUpdate()
    }

    // Starts a job that is followed in the dialog: installing, removing, updating the Store.
    function actShown(path, title) {
        notice = ""
        progress.start(title)
        request("POST", path, function (r) {
            if (!r) progress.finish("商店服务未响应。", true)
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

    // the versions of an installed app: the one listed now, and the older ones. The repository it came from counts;
    // where that lists it no more, any other that does.
    function versionsOf(item) {
        var from = null
        for (var i = 0; i < apps.length; i++) {
            var a = apps[i]
            if (a.id === item.id && a.versions && a.versions.length > 0) from = a
        }
        if (!from) return null
        return { "name": item.name, "code": item.versionCode, "self": false, "path": "/api/install?repo=" + from.repo + "&id=" + from.id + "&version=",
                 "list": [{ "version": from.version, "versionCode": from.versionCode, "supported": from.supported }].concat(from.versions) }
    }
    function pictureOf(item) { return item.icon ? api + item.icon : "" }
    // and those of Homebrew itself
    property var ownVersions: (st && upd.older && upd.older.length > 0)
        ? { "name": "App Store", "code": -1, "self": true, "path": "/api/selfupdate?version=", "list": upd.older } : null

    function changeVersion(about, v) {
        var older = about.self || v.versionCode < about.code
        ask((older ? "回退至 " : "安装 ") + about.name + " " + v.version + "?",
            about.self ? "商店将在操作过程中关闭，请重新打开。内置应用中心会保留。"
                       : "已保存的数据将保留。" + (older ? " 新版本可能已修改数据，旧版本可能无法正常读取。" : ""),
            about.path + v.versionCode, (about.self ? "正在将 " : "正在安装 ") + about.name + (about.self ? " 切换至 " + v.version : ""))
        askedFor = v.version
    }
    property string askedFor: ""
    property string goingTo: ""                   // the older Homebrew that is being put in, after the yes

    function jobTitle(j, over) {
        if (j.kind === "selfupdate" && goingTo !== "") return over ? (j.error !== "" ? "商店版本未变更" : "App Store " + goingTo + " 已就绪") : "正在切换商店版本至 " + goingTo
            if (j.kind === "selfupdate") return over ? (j.error !== "" ? "商店更新失败" : st.restartNeeded ? "App Store 已更新" : "更新已下载") : "正在更新 App Store"
        var name = j.app !== "" ? j.app : "应用"
        if (j.kind === "uninstall") return over ? (j.error !== "" ? name + " 卸载失败" : name + " 已卸载") : "正在卸载 " + name
        return over ? (j.error !== "" ? name + " 安装失败" : name + (j.live ? " 已安装" : " 已写入")) : "正在安装 " + name
    }

    // Adds a repository and reads it straight away. "replaces" is the index of the
    // entry this address corrects (-1 for a new one): it goes once the new one is in.
    function addRepo(address, replaces) {
        notice = ""
        if (replaces >= 0 && repos[replaces] && (repos[replaces].url === address || repoText(repos[replaces]) === address)) return
        request("POST", "/api/repo/add?url=" + encodeURIComponent(address), function (r) {
            if (!r) { notice = "商店服务未响应。"; return }
            if (!r.ok) { keyboard.refuse(r.error); return }
            if (replaces >= 0) request("POST", "/api/repo/remove?index=" + replaces, function (x) { act("/api/refresh") })
            else act("/api/refresh")
        })
    }

    // uses a repository and reads it straight away, or keeps it in the list without its apps
    function switchRepo(index, on) {
        notice = ""
        request("POST", "/api/repo/switch?index=" + index + "&on=" + (on ? 1 : 0), function (r) {
            if (!r || !r.ok) { notice = r ? r.error : "商店服务未响应。"; return }
            if (on) act("/api/refresh")
            else poll()
        })
    }

    // looks at another branch of a repository, and reads it straight away
    function pickBranch(index, branch) {
        notice = ""
        request("POST", "/api/repo/branch?index=" + index + "&name=" + encodeURIComponent(branch), function (r) {
            if (!r || !r.ok) { notice = r ? r.error : "商店服务未响应。"; return }
            act("/api/refresh")
        })
    }

    // a repository as a person would type it: aaa/bbb for GitHub, example.org/apps for a web address
    function repoText(r) { return r ? (r.label ? r.label : r.url) : "" }

    function allOff() {
        for (var i = 0; i < repos.length; i++) if (repos[i].on !== false) return false
        return repos.length > 0
    }

    // the message of a repository that could not be reached, "" when all is well
    function netError() {
        for (var i = 0; i < repos.length; i++) if (!repos[i].loaded && repos[i].error.indexOf("连接失败") === 0) return repos[i].error
        return ""
    }

    // asks first; "path" is requested on a yes, followed in the dialog when "working" gives it a title
    function ask(title, detail, path, working) { confirm.ask(title, detail, path, working) }
    function tell(title, detail) { confirm.ask(title, detail, "") }

    function sizeText(n) {
        if (n >= 1048576) return (n / 1048576).toFixed(1) + " MB"
        return Math.max(1, Math.round(n / 1024)) + " KB"
    }

    function jobText() {
        if (!busy || (progress.visible && !root.compact)) return ""
        var j = st.job
        var what = j.kind === "refresh" ? "正在刷新应用中心" : j.kind === "install" ? "正在安装 " + j.app
            : j.kind === "selfupdate" ? "正在更新 App Store" : "正在卸载 " + j.app
        var pct = j.total > 0 ? "  " + Math.floor(j.done * 100 / j.total) + "%" : ""
        return what + ": " + j.phase + pct
    }

    Timer { interval: root.busy ? 300 : 1500; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.poll() }

    // not in the place on the home screen: the unit's own banner has the name there, and every line counts
    StoreHeader { id: header; store: root; visible: !root.widget || root.compact; width: parent.width }
    BottomBar {
        id: bottomBar
        store: root
        anchors.bottom: parent.bottom; width: parent.width
    }

    // ---- the small tile: a summary only --------------------------------------------
    Text { textFormat: Text.PlainText;
        visible: root.compact
        anchors.top: header.bottom; anchors.topMargin: 20 * u; x: 28 * u; width: parent.width - 56 * u
        wrapMode: Text.WordWrap; color: plane.storeColors.text2; font.pixelSize: 26 * u
        text: !root.online ? "正在启动商店服务…"
              : root.jobText() !== "" ? root.jobText()
              : root.installed.length + " 个已安装，" + root.apps.length + " 个可用，点按进入管理。"
    }

    Item {
        id: page
        visible: !root.compact
        anchors.top: header.visible ? header.bottom : parent.top; anchors.bottom: bottomBar.top; width: parent.width

        StoreTabs {
            id: tabs
            store: root; x: root.pageInset; width: parent.width - 2 * x
            onInfoAsked: info.open()
        }
        Flickable {
            id: statusArea
            x: root.pageInset; width: parent.width - 2 * x
            anchors.top: tabs.bottom; anchors.topMargin: status.height ? 10 * root.u : 0
            height: Math.min(status.height, Math.max(0, page.height - tabs.height - 26 * root.u))
            contentWidth: width; contentHeight: status.height; clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            StatusLines { id: status; store: root; width: statusArea.width }
        }
        Item {
            id: pager                             // the tab shown; SwipeList.qml tells when to turn to another one
            property real enter: 0                // a new page comes in from its side
            property real slip: root.tab === "apps" ? appsTab.slip : installedTab.slip
            clip: true
            NumberAnimation { id: entering; target: pager; property: "enter"; to: 0; duration: 180; easing.type: Easing.OutCubic }
            anchors.top: statusArea.bottom; anchors.topMargin: (root.widget ? 9 : 16) * u; anchors.bottom: parent.bottom; width: parent.width
          Item {
            x: root.pageInset + pager.slip + pager.enter; width: parent.width - 2 * root.pageInset; height: parent.height
            EmptyList {
                anchors.fill: parent; u: root.u
                visible: !root.online && !root.apps.length && !root.installed.length && root.misses <= 3
                title: "正在连接商店服务…"; detail: ""
            }
            AppsTab { id: appsTab; store: root; anchors.fill: parent; visible: root.tab === "apps" }
            InstalledTab { id: installedTab; store: root; anchors.fill: parent; visible: root.tab === "installed"; onVersionsAsked: versionChoice.open(root.versionsOf(item)) }
          }
        }
    }

    // ---- over everything else ------------------------------------------------------
    ConfirmDialog {
        id: confirm
        anchors.fill: parent
        u: root.u
        onAccepted: { root.goingTo = action.indexOf("/api/selfupdate?version=") === 0 ? root.askedFor : ""; if (doing !== "") root.actShown(action, doing); else root.act(action) }
    }
    JobDialog { id: progress; anchors.fill: parent; u: root.u }
    VersionDialog { id: versionChoice; anchors.fill: parent; store: root }
    InfoDialog { id: info; anchors.fill: parent; store: root; onLogsAsked: logs.open(); onVersionsAsked: versionChoice.open(root.ownVersions) }
    Diagnostics { id: logs; anchors.fill: parent; u: root.u; store: root }
    ConfirmDialog {
        id: restartDialog
        objectName: "restartDialog"
        anchors.fill: parent
        u: root.u
        acceptText: "确认重启"
        onAccepted: if (action === "reboot-unit") root.beginRestart()
    }
    Rectangle {
        anchors.fill: parent; color: plane.storeColors.scrim; visible: root.restartPhase !== 0
        MouseArea { anchors.fill: parent }
        Rectangle {
            anchors.centerIn: parent; radius: 28 * root.u; color: plane.storeColors.dialog
            width: parent.width - 80 * root.u; height: 136 * root.u; border.width: 1; border.color: plane.storeColors.line
            Text {
                anchors.centerIn: parent; font.pixelSize: 28 * root.u; color: plane.storeColors.text
                text: root.restartPhase === 1 ? "正在检查商店任务…" : "已请求车机重启，请稍候…"
            }
        }
    }
}

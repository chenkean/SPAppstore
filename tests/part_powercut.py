"""The power goes while one of the Store's own files is written (pl_write_all): the old one is deleted, and the new one still has its
name for the time being. It is complete then, so the next start has to use it."""
from harness import *

ID = 0x51


def run(certs):
    repo = os.path.join(WORK, "repo")
    subprocess.check_call(REPO_TOOL + ["init", repo, "--name", "A repo"], **QUIET)
    for n in (1, 2):
        pkg = make_pkg(os.path.join(WORK, "app-%d" % n), ID, "Radio", n)
        subprocess.check_call(REPO_TOOL + ["add", repo, pkg, "--version", "%d.0" % n], **QUIET)
        if n == 1:
            first = open(os.path.join(repo, "spappstore.json"), "rb").read()
        else:
            second = open(os.path.join(repo, "spappstore.json"), "rb").read()
    index = os.path.join(repo, "spappstore.json")
    open(index, "wb").write(first)
    serve_repo(repo, WEB_PORT, certs)
    url = "https://localhost:%d/spappstore.json" % WEB_PORT
    root, app = make_unit("unit", certs)
    data = os.path.normpath(os.path.join(app, "..", "data"))
    f = lambda name: os.path.join(data, name)
    installed = lambda s: [(i["name"], i["versionCode"]) for i in s["installed"]]
    svc = start_service(root)

    def stop():
        svc.terminate()
        svc.wait()
    try:
        state()
        add_repo(url)
        job("/api/refresh")
        s = job("/api/install?repo=0&id=0x%08X" % ID)
        check("powercut: an app is installed", installed(s) == [("Radio", 1)] and [r["url"] for r in s["repos"]] == [url], (s["job"], s["installed"], s["repos"]))
        stop()
        open(f("telemetry"), "w").write("0")
        names = ("installed.json", "repos.txt", "telemetry", "notify-off")
        was = {n: open(f(n), "rb").read() for n in names}
        for n in names:
            os.rename(f(n), f(n) + ".tmp")
        svc = start_service(root)
        s = state()
        check("powercut: it goes before the new files have their names: the list of apps and the repositories are there", installed(s) == [("Radio", 1)] and [r["url"] for r in s["repos"]] == [url], (s["installed"], s["repos"]))
        check("powercut: and so are the user's choices", all(os.path.isfile(f(n)) and open(f(n), "rb").read() == was[n] and not os.path.exists(f(n) + ".tmp") for n in names), sorted(os.listdir(data)))
        open(index, "wb").write(second)
        job("/api/refresh")
        s = job("/api/install?repo=0&id=0x%08X" % ID)
        check("powercut: the app can still be updated", s["job"]["error"] == "" and installed(s) == [("Radio", 2)], (s["job"], s["installed"]))
        s = job("/api/uninstall?id=0x%08X" % ID)
        check("powercut: and removed", s["job"]["error"] == "" and s["installed"] == [], (s["job"], s["installed"]))
        stop()

        now = open(f("repos.txt"), "rb").read()
        open(f("repos.txt.tmp"), "wb").write(b"#list 2\r\n")         # it went before the old one was deleted: that one counts
        svc = start_service(root)
        s = state()
        check("powercut: a file that is there is not replaced by a half one", [r["url"] for r in s["repos"]] == [url] and open(f("repos.txt"), "rb").read() == now, s["repos"])
        stop()
        os.remove(f("repos.txt"))
        for b in (b"", b"\0" * 60):                                  # the very first one, and the power went while it was written
            open(f("repos.txt.tmp"), "wb").write(b)
            svc = start_service(root)
            state()
            check("powercut: an empty one is not used (%d bytes)" % len(b), not os.path.exists(f("repos.txt")) or open(f("repos.txt"), "rb").read().startswith(b"#list 2"), os.listdir(data))
            stop()
            if os.path.exists(f("repos.txt")):
                os.remove(f("repos.txt"))
    finally:
        stop()

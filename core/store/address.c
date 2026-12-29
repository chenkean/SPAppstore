/* address.c - how a repository address is typed, kept and shown. */
#include "util/util.h"
#include "platform/platform.h"
#include "store/store.h"
#include "store/internal.h"

static int safe_word(const char *s, u32 n)
{
  u32 i;
  if (!n) return 0;
  for (i = 0; i < n; i++) {
    char c = s[i];
    if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.')) return 0;
  }
  return 1;
}

int safe_ref(const char *s)                    /* a branch, or a branch and a folder */
{
  u32 i, n = st_len(s);
  if (!n || s[0] == '/') return 0;
  for (i = 0; i < n; i++) if (s[i] != '/' && !safe_word(s + i, 1)) return 0;
  return 1;
}

static int ends_with(const char *s, const char *tail)
{
  u32 a = st_len(s), b = st_len(tail);
  return a >= b && st_ieq(s + a - b, tail);
}

/* g is "user/repo", "user/repo@branch" or "user/repo/tree/branch[/folder]" (changed in place) */
static int github_address(char *g, char *out, u32 cap)
{
  const char *ref = "main";
  char *repo;
  u32 i;
  for (repo = g; *repo && *repo != '/'; repo++) {}
  if (!*repo) return 0;
  *repo++ = 0;
  for (i = 0; repo[i] && repo[i] != '/' && repo[i] != '@'; i++) {}
  if (repo[i] == '@') { repo[i] = 0; ref = repo + i + 1; }
  else if (repo[i] == '/') {
    repo[i] = 0;
    ref = repo + i + 1;
    if (!st_istarts(ref, "tree/") && !st_istarts(ref, "blob/")) return 0;
    ref += 5;
  }
  if (ends_with(repo, ".git")) repo[st_len(repo) - 4] = 0;
  if (!safe_word(g, st_len(g)) || !safe_word(repo, st_len(repo)) || !safe_ref(ref)) return 0;
  st_fmt(out, cap, "https://raw.githubusercontent.com/%s/%s/%s%s", g, repo, ref,
         ends_with(ref, ".json") ? "" : "/spappstore.json");
  return 1;
}

/* The same way a GitHub repository is typed, for a public GitCode repository.
 * Read through the API v5 "raw" endpoint: raw.gitcode.com serves text but refuses packages. */
static int gitcode_address(char *g, char *out, u32 cap)
{
  const char *ref = "main";
  char folder[200] = "";
  char path[200];
  char *repo, *p;
  u32 i;
  for (repo = g; *repo && *repo != '/'; repo++) {}
  if (!*repo) return 0;
  *repo++ = 0;
  for (i = 0; repo[i] && repo[i] != '/' && repo[i] != '@'; i++) {}
  if (repo[i] == '@') { repo[i] = 0; ref = repo + i + 1; }
  else if (repo[i] == '/') {
    repo[i] = 0;
    p = repo + i + 1;
    if (!st_istarts(p, "tree/") && !st_istarts(p, "blob/")) return 0;
    p += 5;
    for (i = 0; p[i] && p[i] != '/'; i++) {}
    if (!i) return 0;
    if (p[i] == '/') {
      p[i] = 0;
      st_copy(folder, sizeof folder, p + i + 1);
    }
    ref = p;
  }
  if (ends_with(repo, ".git")) repo[st_len(repo) - 4] = 0;
  if (folder[0] == 0) st_copy(path, sizeof path, "spappstore.json");
  else if (ends_with(folder, ".json")) st_copy(path, sizeof path, folder);
  else st_fmt(path, sizeof path, "%s/spappstore.json", folder);
  if (!safe_word(g, st_len(g)) || !safe_word(repo, st_len(repo)) || !safe_ref(ref) || !safe_ref(path)) return 0;
  st_fmt(out, cap, "https://gitcode.com/api/v5/repos/%s/%s/raw/%s?ref=%s", g, repo, path, ref);
  return 1;
}

/* What people type, and what it is read as:
 *   user/repo, user/repo@branch                  that GitHub repository's spappstore.json
 *   github.com/user/repo[/tree/branch[/folder]]  the same, as copied from a browser
 *   gitcode.com/user/repo[/@branch|/tree/...]    the same on GitCode
 *   example.org/apps                             a web address typed without https://
 *   https://...                                  used as given
 * An address that names a folder rather than an index is completed when it is
 * first read (see alt_url). */
/* in: what the user typed; out: the address of the index. lang: the screen's language;
 * a repository typed as user/repo is read on GitCode first when it is in Chinese, on GitHub when it is not */
void expand_repo(const char *in, char *out, u32 cap, u32 lang)
{
  char buf[300];
  const char *q;
  u32 n, i;
  int scheme = 0, host = 0;
  st_copy(buf, sizeof buf, in);
  n = st_len(buf);
  while (n && (buf[n - 1] == ' ' || buf[n - 1] == '\t' || buf[n - 1] == '/')) buf[--n] = 0;
  st_copy(out, cap, buf);
  q = buf;
  if (st_istarts(q, "https://")) { q += 8; scheme = 1; }
  else if (st_find(q, "://")) return;                 /* any other scheme: left for the check to refuse */
  if (st_istarts(q, "www.github.com/")) q += 4;
  if (st_istarts(q, "github.com/")) { github_address(buf + (q - buf) + 11, out, cap); return; }
  if (st_istarts(q, "www.gitcode.com/")) q += 4;
  if (st_istarts(q, "gitcode.com/")) { gitcode_address(buf + (q - buf) + 12, out, cap); return; }
  if (scheme) return;
  for (i = 0; q[i] && q[i] != '/'; i++) if (q[i] == '.' || q[i] == ':') host = 1;
  if (host || st_ieq(q, "localhost") || st_istarts(q, "localhost/")) st_fmt(out, cap, "https://%s", q);
  else if (lang) gitcode_address(buf, out, cap);            /* Chinese screen: GitCode first */
  else github_address(buf, out, cap);                 /* GitHub user names have no dots */
}

/* The shortest thing a user could type for this address. It is what the screen
 * shows, and expand_repo turns it back into the address:
 *   https://raw.githubusercontent.com/user/repo/main/spappstore.json -> user/repo
 *   .../user/repo/dev/spappstore.json                                -> user/repo@dev
 *   https://example.org/apps/spappstore.json                         -> example.org/apps */
void repo_label(const char *url, char *out, u32 cap)
{
  static const char RAW[] = "https://raw.githubusercontent.com/", IDX[] = "/spappstore.json";
  static const char GITCODE[] = "https://gitcode.com/api/v5/repos/";
  char buf[300];
  char *user, *repo, *ref, *p;
  u32 n;
  int root = 0;
  st_copy(out, cap, url);
  if (!st_istarts(url, "https://")) return;
  st_copy(buf, sizeof buf, url);
  if (st_istarts(buf, GITCODE)) {
    /* https://gitcode.com/api/v5/repos/user/repo/raw/[folder/]spappstore.json?ref=branch */
    char *q, *tail;
    user = buf + sizeof GITCODE - 1;
    for (repo = user; *repo && *repo != '/'; repo++) {}
    if (*repo) {
      *repo++ = 0;
      for (q = repo; *q && *q != '/'; q++) {}
      if (*q == '/' && st_istarts(q + 1, "raw/")) {
        *q = 0;                                  /* the repository name ends here; tail shares this buffer */
        tail = q + 5;
        ref = (char *)"main";
        { char *r = (char *)st_find(tail, "?ref=");
          if (r) { *r = 0; ref = r + 5; } }
        root = st_eq(tail, "spappstore.json");
        if (root) tail = (char *)"";
        else if (ends_with(tail, IDX)) tail[st_len(tail) - (sizeof IDX - 1)] = 0;
        else tail = 0;
        if (root || tail) {
          if (tail && tail[0]) st_fmt(out, cap, "%s/%s/tree/%s/%s", user, repo, ref, tail);
          else if (st_eq(ref, "main") || st_eq(ref, "master")) st_fmt(out, cap, "%s/%s", user, repo);
          else st_fmt(out, cap, "%s/%s@%s", user, repo, ref);
          return;
        }
      }
    }
  }
  n = st_len(buf);
  if (ends_with(buf, IDX)) buf[n - (sizeof IDX - 1)] = 0;
  else if (st_istarts(buf, RAW)) { st_copy(out, cap, buf + 8); return; }
  if (st_istarts(buf, RAW)) {
    user = buf + sizeof RAW - 1;
    for (repo = user; *repo && *repo != '/'; repo++) {}
    for (ref = *repo ? repo + 1 : repo; *ref && *ref != '/'; ref++) {}
    if (*repo && *ref && ref[1]) {
      *repo++ = 0; *ref++ = 0;
      for (p = ref; *p && *p != '/'; p++) {}
      if (*p) st_fmt(out, cap, "github.com/%s/%s/tree/%s", user, repo, ref);       /* a folder of the repository */
      else if (st_eq(ref, "main") || st_eq(ref, "master")) st_fmt(out, cap, "%s/%s", user, repo);
      else st_fmt(out, cap, "%s/%s@%s", user, repo, ref);
      return;
    }
  }
  st_copy(out, cap, buf + 8);                         /* any other host: without https:// and the file name */
}

u32 github_name(const char *url, char *name, u32 cap)
{
  static const char RAW[] = "https://raw.githubusercontent.com/";
  u32 i = sizeof RAW - 1, slashes = 0;
  if (!st_istarts(url, RAW)) return 0;
  for (; url[i]; i++) {
    if (url[i] != '/' || ++slashes < 2) continue;
    if (name) st_copy(name, i - (sizeof RAW - 1) + 1 < cap ? i - (sizeof RAW - 1) + 1 : cap, url + sizeof RAW - 1);
    return url[i + 1] ? i + 1 : 0;
  }
  return 0;
}

/* "user/repo" of an index on GitCode (API v5 raw), and where the ?ref= begins in url; 0: not on GitCode */
u32 gitcode_name(const char *url, char *name, u32 cap)
{
  static const char API[] = "https://gitcode.com/api/v5/repos/";
  u32 i = sizeof API - 1, slashes = 0;
  if (!st_istarts(url, API)) return 0;
  for (; url[i]; i++) {
    if (url[i] != '/' || ++slashes < 2) continue;
    if (name) st_copy(name, i - (sizeof API - 1) + 1 < cap ? i - (sizeof API - 1) + 1 : cap, url + sizeof API - 1);
    for (; url[i]; i++) if (url[i] == '?') return i;
    return 0;
  }
  return 0;
}

/* Where else to look when "url" holds no index: the same repository on the other
 * host (GitCode <-> GitHub), or the "master" branch where "main" was assumed.
 * 0 when there is nowhere else. */
int alt_url(const char *url, char *out, u32 cap)
{
  static const char API[] = "https://gitcode.com/api/v5/repos/", RAW[] = "https://raw.githubusercontent.com/";
  static const char MAIN[] = "/main/spappstore.json";
  u32 n = st_len(url);
  if (st_istarts(url, API)) {
    /* GitCode -> GitHub: /api/v5/repos/u/r/raw/path?ref=b -> raw.githubusercontent.com/u/r/b/path */
    const char *p = url + sizeof API - 1, *q;
    char user[128], repo[128], path[200], ref[64] = "main";
    u32 i;
    for (i = 0; p[i] && p[i] != '/' && i < sizeof user - 1; i++) user[i] = p[i];
    user[i] = 0;
    if (!safe_word(user, st_len(user)) || p[i] != '/') return 0;
    p += i + 1;
    for (i = 0; p[i] && p[i] != '/' && i < sizeof repo - 1; i++) repo[i] = p[i];
    repo[i] = 0;
    if (!safe_word(repo, st_len(repo)) || p[i] != '/' || !st_istarts(p + i + 1, "raw/")) return 0;
    p += i + 5;
    q = st_find(p, "?ref=");
    if (q) {
      u32 plen = (u32)(q - p);
      if (plen >= sizeof path) return 0;
      st_copy(path, sizeof path, p);
      path[plen] = 0;                                    /* the path stops where the branch begins */
      if (!safe_ref(q + 5)) return 0;
      st_copy(ref, sizeof ref, q + 5);
    } else st_copy(path, sizeof path, p);
    while (st_len(path) > 1 && path[st_len(path) - 1] == '/') path[st_len(path) - 1] = 0;
    if (!safe_ref(path)) return 0;
    st_fmt(out, cap, "%s%s/%s/%s/%s", RAW, user, repo, ref, path);
    return 1;
  }
  if (st_istarts(url, RAW)) {
    /* GitHub -> GitCode: raw.githubusercontent.com/u/r/b/path -> /api/v5/repos/u/r/raw/path?ref=b */
    const char *p = url + sizeof RAW - 1;
    char user[128], repo[128], path[200], ref[64] = "main";
    u32 i;
    for (i = 0; p[i] && p[i] != '/' && i < sizeof user - 1; i++) user[i] = p[i];
    user[i] = 0;
    if (!safe_word(user, st_len(user)) || p[i] != '/') return 0;
    p += i + 1;
    for (i = 0; p[i] && p[i] != '/' && i < sizeof repo - 1; i++) repo[i] = p[i];
    repo[i] = 0;
    if (!safe_word(repo, st_len(repo)) || p[i] != '/') return 0;
    p += i + 1;
    for (i = 0; p[i] && p[i] != '/' && i < sizeof ref - 1; i++) ref[i] = p[i];
    ref[i] = 0;
    if (!safe_ref(ref) || p[i] != '/') return 0;
    st_copy(path, sizeof path, p + i + 1);
    while (st_len(path) > 1 && path[st_len(path) - 1] == '/') path[st_len(path) - 1] = 0;
    if (!safe_ref(path)) return 0;
    st_fmt(out, cap, "%s%s/%s/raw/%s?ref=%s", API, user, repo, path, ref);
    return 1;
  }
  if (st_find(url, "?") || st_find(url, "#")) return 0;
  if (ends_with(url, MAIN)) {
    n -= sizeof MAIN - 1;
    st_copy(out, cap < n + 1 ? cap : n + 1, url);
    st_cat(out, cap, "/master/spappstore.json");
    return 1;
  }
  if (ends_with(url, ".json")) return 0;
  while (n && url[n - 1] == '/') n--;
  st_copy(out, cap < n + 1 ? cap : n + 1, url);
  st_cat(out, cap, "/spappstore.json");
  return 1;
}

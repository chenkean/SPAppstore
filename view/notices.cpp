/* notices.cpp - hands the service's notifications to the unit, which draws them itself (core/net/notice.h).
 *
 * The call and its numbers were tried with the app SensusNotify in a car with an IHU 3.2: method 0 is a banner that also stays in
 * the notification centre, icon 15 the app's own picture (a PNG of 84 x 84). Numbers out of the unit's ranges make it drop
 * the message without a word, so they are fixed here. A banner stays as long as the duration says, whatever hide is; how many
 * seconds that are is in a database of the unit that nobody has read. All of this runs on the thread that made the application
 * object. */
#include "view.h"
#include "../core/net/notice.h"
#include "../core/net/permit.h"

struct NotifyMessage {                                   /* BuiltInSystemUI_MessageParam, 68 bytes */
  unsigned char id, priority;                            /* priority: 1..15 */
  int show, hide, duration, method, presentation;
  void *text[6];                                         /* QStrings: button 1, 2, 3, main, sub, extra */
  unsigned char history;
  int tap, icon;
  unsigned char level;                                   /* 255: none */
  void *picture;                                         /* QString */
};
static_assert(sizeof(NotifyMessage) == 68, "as the unit has it");

static void *g_ui;
static void (*g_request)(const void *ui, const NotifyMessage *m);
static void (*g_discard)(const void *ui, unsigned char id);
static notice_block *g_block;
static unsigned g_seen;
static unsigned char g_last, g_ids[NOTICE_TAGS];         /* the unit's number for each tag; 0: none is there */

void notices_init(QIVIBuiltInSystemUI *ui, HANDLE ivi)
{
  g_ui = ui;
  *(void **)&g_request = GetProcAddressW(ivi, L"?requestNotificationMessage@QIVIBuiltInSystemUI@@QBAXABUBuiltInSystemUI_MessageParam@@@Z");
  *(void **)&g_discard = GetProcAddressW(ivi, L"?requestDiscardNotification@QIVIBuiltInSystemUI@@QBAXE@Z");
  HANDLE h = CreateFileMappingW(INVALID_HANDLE_VALUE, 0, PAGE_READWRITE, 0, sizeof(notice_block), NOTICE_MAP);
  g_block = h ? (notice_block *)MapViewOfFile(h, FILE_MAP_ALL_ACCESS, 0, 0, sizeof(notice_block)) : 0;
  if (g_block) g_seen = PERMIT_LOAD(g_block->done);
  ihu_log(L"[notice] the unit's notifications: %d %d, shared memory: %d", g_request != 0, g_discard != 0, g_block != 0);
}

/* UTF-8 to a QString at "at". What is no UTF-8 becomes a question mark */
static void put(void *at, const char *s, unsigned cap)
{
  wchar_t w[256];
  int n = 0;
  for (unsigned i = 0; i < cap && s[i] && n < 254; ) {
    unsigned char c = (unsigned char)s[i++];
    unsigned v = c < 0x80 ? c : c >= 0xF0 ? c & 7u : c >= 0xE0 ? c & 15u : c >= 0xC0 ? c & 31u : 0xFFFFu;
    for (int more = c >= 0xF0 ? 3 : c >= 0xE0 ? 2 : c >= 0xC0 ? 1 : 0; more; more--) {
      if (i >= cap || (s[i] & 0xC0) != 0x80) { v = L'?'; break; }
      v = v << 6 | (s[i++] & 0x3Fu);
    }
    if (v == 0xFFFFu) v = L'?';
    if (v > 0xFFFFu) { v -= 0x10000u; w[n++] = (wchar_t)(0xD800u + (v >> 10)); v = 0xDC00u + (v & 0x3FFu); }
    w[n++] = (wchar_t)v;
  }
  w[n] = 0;
  new (at) QString(QString::fromWCharArray((const ushort_t *)w, n));
}

static void forget(unsigned tag)
{
  if (!g_ids[tag]) return;
  if (g_discard) g_discard(g_ui, g_ids[tag]);
  g_ids[tag] = 0;
}

static bool show(unsigned tag)
{
  static NotifyMessage m;
  forget(tag);
  if (!g_request) return false;
  if (!++g_last) g_last = 1;                             /* always a new number: how the unit shows one again under its old number is not known */
  for (unsigned i = 0; i < NOTICE_TAGS; i++) if (g_ids[i] == g_last) g_ids[i] = 0;      /* 255 ago: the unit keeps 20 */
  memset(&m, 0, sizeof m);
  m.id = g_last; m.priority = 8; m.duration = g_block->duration <= NOTICE_LONGEST ? (int)g_block->duration : 2; m.tap = 1; m.icon = 15; m.level = 255;
  for (int i = 0; i < 6; i++) {
    if (i == 3) put(&m.text[i], g_block->title, sizeof g_block->title);
    else if (i == 4) put(&m.text[i], g_block->text, sizeof g_block->text);
    else put(&m.text[i], "", 1);
  }
  put(&m.picture, g_block->picture, sizeof g_block->picture);
  g_request(g_ui, &m);                                   /* copies what it needs */
  for (int i = 0; i < 6; i++) reinterpret_cast<QString *>(&m.text[i])->~QString();
  reinterpret_cast<QString *>(&m.picture)->~QString();
  g_ids[tag] = g_last;
  return true;
}

void notices_tick()
{
  if (!g_block || !g_ui) return;
  unsigned now = GetTickCount(), want;
  PERMIT_STORE(g_block->beat, now ? now : 1);
  want = PERMIT_LOAD(g_block->want);
  if (want == g_seen) return;
  g_seen = want;
  unsigned tag = g_block->tag;
  bool ok = tag < NOTICE_TAGS;
  if (ok && g_block->show) ok = show(tag);
  else if (ok) forget(tag);
  ihu_log(L"[notice] %d: tag %d, show %d, number %d, given to the unit: %d", want, tag, g_block->show, tag < NOTICE_TAGS ? g_ids[tag] : 0, ok);
  g_block->taken = ok ? 1u : 0u;
  PERMIT_STORE(g_block->done, want);
}

void notices_stop() { if (g_block) PERMIT_STORE(g_block->beat, 0); }

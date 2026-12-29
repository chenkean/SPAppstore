/* hardware.c - what the unit and the car are, for the report that the user can agree to (store/telemetry.c). Read only.
 *
 * The car's own settings are in memory that Volvo's programs share. AppSettingLib.dll reads it: APS_SystemSetting has one
 * function for each setting, which gives one byte. The addresses behind them are the same in the firmware of an IHU 3.0
 * and a 3.2. The DLL could also write; nothing here does.
 *
 * The model year is one character of the VIN. The DLL gives a copy of the whole VIN, in this program's own memory: that
 * character is taken from it and the copy is wiped at once. It is not logged, kept or handed on, and must never be. */
#include "util/util.h"
#include "platform/platform.h"
#include "platform/win.h"

/* the 10th character says it: A = 2010 ... Y = 2030, without I, O, Q, U and Z. Only the years in which there were such units */
int year_of(char c)
{
  static const char CODES[] = "EFGHJKLMNP";            /* 2014 ... 2023 */
  int i;
  for (i = 0; CODES[i]; i++) if (CODES[i] == c) return 2014 + i;
  return -1;
}

#ifdef ST_IHU
void pl_hardware(pl_hw *h)
{
  typedef void (*fillfn)(void *);
  typedef BOOL (*versionfn)(void *);
  typedef BOOL (*featurefn)(DWORD);
  HANDLE m = LoadLibraryW(L"coredll.dll");
  fillfn info = m ? (fillfn)GetProcAddressW(m, L"GetSystemInfo") : 0;
  fillfn memory = m ? (fillfn)GetProcAddressW(m, L"GlobalMemoryStatus") : 0;
  versionfn version = m ? (versionfn)GetProcAddressW(m, L"GetVersionExW") : 0;
  featurefn feature = m ? (featurefn)GetProcAddressW(m, L"IsProcessorFeaturePresent") : 0;
  static u32 v[80];                                   /* OSVERSIONINFOW: 276 bytes */
  u32 s[16], i;
  memset(h, 0, sizeof *h);
  if (info) {                                         /* SYSTEM_INFO: 36 bytes */
    memset(s, 0, sizeof s);
    info(s);
    h->cores = s[5]; h->cpu_level = s[8] & 0xFFFFu; h->cpu_revision = s[8] >> 16;
  }
  if (memory) {                                       /* MEMORYSTATUS: 32 bytes */
    memset(s, 0, sizeof s);
    s[0] = 32;
    memory(s);
    h->ram_mb = s[2] >> 20; h->ram_free_mb = s[3] >> 20;
  }
  if (version) {
    memset(v, 0, sizeof v);
    v[0] = 276;
    if (version(v)) { h->os[0] = v[1]; h->os[1] = v[2]; h->os[2] = v[3]; }
  }
  /* CE's own features of an ARM processor begin at 0x80000001: bit 0 is that one. They go out as they are, as the
   * numbers of the single ones (NEON among them) could not be looked up for certain */
  for (i = 0; feature && i < 31; i++) if (feature(0x80000001u + i)) h->features |= 1u << i;
}

typedef u32 (*bytefn)(void *self);

void pl_car(int *code, int *year)
{
  static u32 room[256];                               /* the unit's object, about 120 bytes; its own programs keep it on the stack */
  HANDLE m = LoadLibraryW(L"AppSettingLib.dll");
  void *(*make)(void *) = m ? (void *(*)(void *))GetProcAddressW(m, L"??0APS_SystemSetting@@QAA@XZ") : 0;
  void (*drop)(void *) = m ? (void (*)(void *))GetProcAddressW(m, L"??1APS_SystemSetting@@UAA@XZ") : 0;
  void *(*make_user)(void *) = m ? (void *(*)(void *))GetProcAddressW(m, L"??0APS_UserDataSetting@@QAA@XZ") : 0;
  void (*drop_user)(void *) = m ? (void (*)(void *))GetProcAddressW(m, L"??1APS_UserDataSetting@@UAA@XZ") : 0;
  u8 *(*vin)(void *) = m ? (u8 *(*)(void *))GetProcAddressW(m, L"?GetVINCurrent@APS_UserDataSetting@@QAAPAUAPS_VINCURRENT@@XZ") : 0;
  bytefn get[CAR_CODES];
  u32 i;
  for (i = 0; i < CAR_CODES; i++) code[i] = -1;
  *year = -1;
  if (!m) { pl_log("car: AppSettingLib.dll cannot be loaded, error %u", (u32)GetLastError()); return; }
  get[CAR_MODEL] = (bytefn)GetProcAddressW(m, L"?GetVehicleType@APS_SharedMemoryCarConfigGetter@@QAAEXZ");
  get[CAR_ENGINE] = (bytefn)GetProcAddressW(m, L"?GetEngine@APS_SharedMemoryCarConfigGetter@@QAAEXZ");
  get[CAR_PROPULSION] = (bytefn)GetProcAddressW(m, L"?GetPropulsionType@APS_SharedMemoryCarConfigGetter@@QAAEXZ");
  get[CAR_GEARBOX] = (bytefn)GetProcAddressW(m, L"?GetGearbox@APS_SharedMemoryCarConfigGetter@@QAAEXZ");
  get[CAR_LEVEL] = (bytefn)GetProcAddressW(m, L"?GetIHULevel@APS_SharedMemoryCarConfigGetter@@QAAEXZ");
  get[CAR_AMPLIFIER] = (bytefn)GetProcAddressW(m, L"?GetRadioAmpAndSpeakerSystem@APS_SharedMemoryCarConfigGetter@@QAAEXZ");
  get[CAR_STEERING] = (bytefn)GetProcAddressW(m, L"?GetSteeringWheelPosition@APS_SharedMemoryCarConfigGetter@@QAAEXZ");
  get[CAR_DISPLAY] = (bytefn)GetProcAddressW(m, L"?GetCombinedInstrument@APS_SharedMemoryCarConfigGetter@@QAAEXZ");
  get[CAR_HEADUP] = (bytefn)GetProcAddressW(m, L"?GetHeadUpDisplay@APS_SharedMemoryCarConfigGetter@@QAAEXZ");
  get[CAR_CONNECTIVITY] = (bytefn)GetProcAddressW(m, L"?GetTelematicModule@APS_SharedMemoryCarConfigGetter@@QAAEXZ");
  if (make && drop) {
    memset(room, 0, sizeof room);
    make(room);
    for (i = 0; i < CAR_CODES; i++) if (get[i]) code[i] = (int)(get[i](room) & 0xFFu);
    drop(room);
  }
  if (make_user && drop_user && vin) {
    u8 *p;
    memset(room, 0, sizeof room);
    make_user(room);
    p = vin(room);
    if (p) {
      *year = year_of((char)p[9]);
      for (i = 0; i < 17; i++) ((volatile u8 *)p)[i] = 0;       /* the DLL's copy, not the car's */
    }
    drop_user(room);
  }
}

#else

/* a PC stands in for a unit: the same numbers every time */
void pl_hardware(pl_hw *h)
{
  memset(h, 0, sizeof *h);
  h->cores = 4; h->cpu_level = 15; h->cpu_revision = 1; h->features = 0x0C00001Bu;
  h->ram_mb = 2048; h->ram_free_mb = 900; h->os[0] = 7; h->os[2] = 2864;
}

/* a file "car" in the stand-in unit: the codes and the character for the year, or what goes wrong */
void pl_car(int *code, int *year)
{
  u32 n = 0, i, v;
  char *t = pl_read_all("\\car", &n, 200), *p = t, *e;
  for (i = 0; i < CAR_CODES; i++) code[i] = -1;
  *year = -1;
  if (!t) return;
  if (st_starts(t, "hang")) for (;;) pl_sleep(1000);
  if (st_starts(t, "crash")) ExitProcess(3);
  for (i = 0; i < CAR_CODES && *p; i++, p = e) {
    for (e = p; *e && *e != ' '; e++) {}
    if (*e) *e++ = 0;
    if (st_parse_u32(p, &v)) code[i] = (int)v;
  }
  *year = year_of(*p);
  pl_free(t);
}
#endif

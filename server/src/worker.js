// Takes one hardware report from a car and stores it. There is deliberately no way to read, change or delete anything
// from outside: the address is in every copy of the app, so everybody is taken to know it. That address is the one of
// front/_worker.js; this Worker has none and is only reached through it.
const MOST = 4096;

const int = (min, max) => (v) => Number.isInteger(v) && v >= min && v <= max;
const text = (re) => (v) => typeof v === "string" && re.test(v);
const code = int(0, 255);

// Everything that is kept. What is not listed here is dropped, and a value that does not fit becomes "unknown".
export const FIELDS = {
  homebrew: { version: text(/^\d{1,3}(\.\d{1,4}){1,3}$/), channel: text(/^(release|beta)$/) },
  unit: {
    ihu: text(/^3\.[0-2]$/), ihu_from: text(/^(detected|chosen)$/),
    board_revision: int(0, 65535), board_structure: text(/^0x[0-9A-F]{8}$/),
    windows_ce: text(/^\d{1,2}\.\d{1,2}\.\d{1,5}$/),
  },
  hardware: {
    cpu: text(/^[A-Za-z0-9 ._-]{1,32}$/), cores: int(1, 16), cpu_features: text(/^0x[0-9A-F]{8}$/), gpu: text(/^(SGX|RGX)$/),
    ram_mb: int(1, 65536), ram_free_mb: int(0, 65536), storage_gb: int(0, 4096), storage_free_gb: int(0, 4096),
  },
  car: {
    model_code: code, year: int(2014, 2023), engine_code: code, propulsion_code: code, gearbox_code: code,
    ihu_level_code: code, amplifier_code: code, steering_code: code, driver_display_code: code,
    head_up_display_code: code, connectivity_code: code,
  },
};

const isObject = (v) => v !== null && typeof v === "object" && !Array.isArray(v);

export function clean(r) {
  if (!isObject(r) || r.format !== 1 || !isObject(r.homebrew) || !FIELDS.homebrew.version(r.homebrew.version)) return null;
  const out = { format: 1 };
  for (const [group, fields] of Object.entries(FIELDS)) {
    const from = isObject(r[group]) ? r[group] : {};
    out[group] = {};
    for (const [name, fits] of Object.entries(fields)) out[group][name] = Object.hasOwn(from, name) && fits(from[name]) ? from[name] : "unknown";
  }
  return out;
}

// the body as text, or null as soon as it is too long, whatever its headers say
async function readMax(req) {
  if (!req.body) return "";
  const parts = [];
  let n = 0;
  for await (const p of req.body) {
    n += p.length;
    if (n > MOST) return null;
    parts.push(p);
  }
  const all = new Uint8Array(n);
  let at = 0;
  for (const p of parts) { all.set(p, at); at += p.length; }
  return new TextDecoder().decode(all);
}

const answer = (status, body = "") => new Response(body, { status, headers: { "Cache-Control": "no-store" } });

export default {
  async fetch(req, env) {
    if (req.method !== "POST" || new URL(req.url).pathname !== "/v1/report") return answer(404);
    if (env.CLOSED === "1") return answer(410);
    // the address is only the key of the counter, for a minute; it is not stored
    if (!(await env.LIMIT.limit({ key: req.headers.get("X-From") || "none" })).success) return answer(429);
    const body = await readMax(req);
    if (body === null) return answer(413);
    let report = null;
    try { report = clean(JSON.parse(body)); } catch { /* not JSON */ }
    if (!report) return answer(400);
    try {
      const room = await env.DB.prepare("INSERT INTO days (day, n) VALUES (date('now'), 1) ON CONFLICT (day) DO UPDATE SET n = n + 1 WHERE n < ? RETURNING n")
        .bind(Number(env.DAILY_CAP)).first();
      if (!room) return answer(429);
      await env.DB.prepare("INSERT INTO reports (day, body) VALUES (date('now'), ?)").bind(JSON.stringify(report)).run();
    } catch { return answer(503); }               // nothing about the inside goes out
    return answer(200, "ok");
  },

  async scheduled(_event, env) {
    await env.DB.batch([
      env.DB.prepare("DELETE FROM reports WHERE day < date('now', '-12 months')"),
      env.DB.prepare("DELETE FROM days WHERE day < date('now', '-12 months')"),
    ]);
  },
};

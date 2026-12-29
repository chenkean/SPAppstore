// node server/test.mjs - the Worker and a database on this PC; nothing goes to Cloudflare.
import { spawn, execSync } from "node:child_process";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import front from "./front/_worker.js";

const here = dirname(fileURLToPath(import.meta.url)), state = mkdtempSync(join(tmpdir(), "report-test-"));
const W = "npx --yes wrangler@4.80.0", env = { ...process.env, WRANGLER_SEND_METRICS: "false", CI: "1" };
const run = (c) => execSync(`${W} ${c}`, { cwd: here, env, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
const sql = (q) => JSON.parse(run(`d1 execute telemetry --local --persist-to "${state}" --json --command "${q}"`))[0].results;
let bad = 0;
const check = (name, ok, more = "") => { if (!ok) bad++; console.log(`${ok ? "ok  " : "FAIL"} ${name}${ok ? "" : " " + more}`); };

async function serve(port, vars) {
  let said = "";
  const p = spawn(`${W} dev --local --test-scheduled --port ${port} --inspector-port ${port + 100} --persist-to "${state}" ${vars}`, { cwd: here, env, shell: true });
  p.stdout.on("data", (d) => (said += d)); p.stderr.on("data", (d) => (said += d));
  const at = `http://127.0.0.1:${port}`;
  for (let i = 0; ; i++) {
    try { await fetch(at); break; } catch { if (i > 60) throw new Error("did not start:\n" + said); await new Promise((r) => setTimeout(r, 500)); }
  }
  const stop = () => { try { process.platform === "win32" ? execSync(`taskkill /pid ${p.pid} /t /f`, { stdio: "ignore" }) : p.kill(); } catch { /* gone */ } };
  return { at, stop };
}
const post = (at, body, ip = "10.0.0.1", path = "/v1/report") => fetch(at + path, { method: "POST", body: typeof body === "string" ? body : JSON.stringify(body), headers: { "X-From": ip } });
const good = {
  format: 1, homebrew: { version: "1.4.0", channel: "beta" },
  unit: { ihu: "3.2", ihu_from: "detected", board_revision: 5, board_structure: "0x00010000", windows_ce: "7.0.2864" },
  hardware: { cpu: "ARM level 15 revision 1", cores: 4, cpu_features: "0x0C00001B", gpu: "RGX", ram_mb: 2048, ram_free_mb: 900, storage_gb: 8, storage_free_gb: 5 },
  car: { model_code: 4, year: 2019, engine_code: 12, propulsion_code: 1, gearbox_code: 2, ihu_level_code: 3, amplifier_code: 2, steering_code: 1, driver_display_code: 2, head_up_display_code: 1, connectivity_code: 1 },
};
const live = [];
try {
  run(`d1 execute telemetry --local --persist-to "${state}" --file schema.sql`);
  const [a, closed] = await Promise.all([serve(8791, "--var DAILY_CAP:30"), serve(8792, "--var CLOSED:1")].map((p) => p.then((s) => (live.push(s), s))));

  // the public side, with the Worker behind it stood in for
  const passed = [], ask = (method, path, REPORT) => front.fetch(new Request("https://x" + path, { method, body: method === "POST" ? "{}" : undefined, headers: { "CF-Connecting-IP": "1.2.3.4", "X-From": "5.6.7.8", Cookie: "c" }, duplex: "half" }), { REPORT });
  const behind = { fetch: async (url, o) => { passed.push(o); return new Response("ok"); } };
  const statuses = [];
  for (const [m, p] of [["GET", "/v1/report"], ["POST", "/"], ["DELETE", "/v1/report"], ["GET", "/_worker.js"]]) statuses.push((await ask(m, p, behind)).status);
  check("the public side hands on nothing but reports", statuses.every((x) => x === 404) && passed.length === 0, statuses);
  check("and of those only the text and who sent it", (await ask("POST", "/v1/report", behind)).status === 200 && JSON.stringify(passed[0].headers) === '{"X-From":"1.2.3.4"}', JSON.stringify(passed));
  check("what goes wrong behind it is not told", (await ask("POST", "/v1/report", { fetch: () => { throw new Error("inside"); } })).status === 503);

  let r = await post(a.at, good);
  check("a good report is taken", r.status === 200 && (await r.text()) === "ok", r.status);
  for (const [m, p] of [["GET", "/v1/report"], ["DELETE", "/v1/report"], ["PUT", "/v1/report"], ["GET", "/"], ["GET", "/v1/reports"]])
    check(`${m} ${p} gives nothing`, (r = await fetch(a.at + p, { method: m })).status === 404 && (await r.text()) === "", r.status);
  check("not JSON is refused", (r = await post(a.at, "hello")).status === 400, r.status);
  check("another format is refused", (r = await post(a.at, { ...good, format: 2 })).status === 400, r.status);
  check("null is refused", (r = await post(a.at, "null")).status === 400, r.status);
  check("too long is refused", (r = await post(a.at, { ...good, x: "y".repeat(5000) })).status === 413, r.status);
  r = await post(a.at, { ...good, vin: "YV1TESTTESTTEST01", car: { ...good.car, vin: "YV1TESTTESTTEST01", year: 1890, model_code: "'); DROP TABLE reports;--" } }, "10.0.0.2");
  check("a report with odd values is taken", r.status === 200, r.status);
  const quick = await Promise.all(Array.from({ length: 30 }, () => post(a.at, "x", "10.0.0.3")));
  check("one address is slowed down", quick.some((q) => q.status === 429) && quick.some((q) => q.status === 400), quick.map((q) => q.status).join());
  const many = [];
  for (let i = 0; i < 35; i++) many.push((await post(a.at, good, `10.0.1.${i}`)).status);
  check("the day's limit holds", many.filter((s) => s === 200).length === 28 && many.slice(28).every((s) => s === 429), many.join());
  check("the off switch says 410", (r = await post(closed.at, good)).status === 410, r.status);

  let rows = sql("SELECT day, body FROM reports ORDER BY id");
  check("as many are stored as were taken", rows.length === 30, rows.length);
  check("the report is stored as it was sent", rows[0].body === JSON.stringify(good), rows[0].body);
  const odd = JSON.parse(rows[1].body);
  check("no VIN and nothing unlisted is stored", !/vin|YV1|DROP/i.test(rows[1].body), rows[1].body);
  check("odd values become unknown", odd.car.year === "unknown" && odd.car.model_code === "unknown" && odd.car.engine_code === 12, rows[1].body);
  check("only the day is stored", rows.every((x) => /^\d{4}-\d\d-\d\d$/.test(x.day)) && Object.keys(rows[0]).length === 2);
  sql("INSERT INTO reports (day, body) VALUES (date('now', '-13 months'), 'old'), (date('now', '-11 months'), 'newer')");
  // a connection of its own: the kept one went stale while sql() held this program up
  r = await fetch(a.at + "/__scheduled?cron=17+3+*+*+*", { headers: { Connection: "close" }, dispatcher: undefined }).catch((e) => ({ status: String(e.cause) }));
  check("the clean-up ran", r.status === 200, r.status);
  rows = sql("SELECT body FROM reports WHERE body IN ('old', 'newer')");
  check("only what is older than 12 months is deleted", rows.length === 1 && rows[0].body === "newer", JSON.stringify(rows));
} catch (e) { bad++; console.log("FAIL", e.message, e.stderr || ""); }
for (const s of live) s.stop();
try { rmSync(state, { recursive: true, force: true, maxRetries: 5, retryDelay: 300 }); } catch { /* still held: it is in the temp folder */ }
console.log(bad ? `${bad} failed` : "all passed");
process.exit(bad ? 1 : 0);

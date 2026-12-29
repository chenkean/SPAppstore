// The public side of the server, a Cloudflare Pages project. A Worker's own address holds the name of the account's subdomain;
// this one holds nothing but the project's name. It hands a report on to the Worker, which has no address of its own.
const nothing = (status) => new Response("", { status, headers: { "Cache-Control": "no-store" } });

export default {
  async fetch(req, env) {
    if (req.method !== "POST" || new URL(req.url).pathname !== "/v1/report") return nothing(404);
    try {
      // only the body goes on, and who sent it: that is counted for a minute and not stored (src/worker.js)
      return await env.REPORT.fetch("https://report/v1/report", { method: "POST", body: req.body, headers: { "X-From": req.headers.get("CF-Connecting-IP") || "none" } });
    } catch { return nothing(503); }
  },
};

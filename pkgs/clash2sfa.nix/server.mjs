// Zero-framework Clash -> sing-box (1.14+) HTTP converter for Tailscale LAN.
// Privacy: never logs upstream URL path/query, auth_key, or response bodies.

import http from "node:http";
import { convertClashYaml } from "./convert.mjs";

const HOST = process.env.HOST || "127.0.0.1";
const PORT = Number.parseInt(process.env.PORT || "18765", 10);
const CACHE_TTL_MS =
  (Number.parseInt(process.env.CACHE_TTL_SEC || "300", 10) || 300) * 1000;
const FETCH_TIMEOUT_MS =
  Number.parseInt(process.env.FETCH_TIMEOUT_MS || "15000", 10) || 15000;
const MAX_CACHE_ENTRIES = 64;

const RAW_AUTH_KEY = (process.env.TAILSCALE_AUTH_KEY || "").trim();
const TAILSCALE_AUTH_KEY =
  RAW_AUTH_KEY && RAW_AUTH_KEY !== "REPLACE_WITH_YOUR_TAILSCALE_AUTH_KEY"
    ? RAW_AUTH_KEY
    : "";

const PASSTHROUGH_HEADERS = [
  "subscription-userinfo",
  "profile-update-interval",
  "profile-title",
];

// Map<cacheKey, { body: Buffer, headers: Record<string, string>, expiresAt: number }>
const cache = new Map();

function setCache(key, entry) {
  if (cache.has(key)) cache.delete(key);
  cache.set(key, entry);
  while (cache.size > MAX_CACHE_ENTRIES) {
    const oldest = cache.keys().next().value;
    cache.delete(oldest);
  }
}

function sendJson(res, statusCode, body, extraHeaders = {}) {
  const buf = Buffer.isBuffer(body)
    ? body
    : Buffer.from(JSON.stringify(body, null, 2) + "\n", "utf8");
  res.writeHead(statusCode, {
    "content-type": "application/json; charset=utf-8",
    "content-length": String(buf.length),
    ...extraHeaders,
  });
  res.end(buf);
}

function logReq({ pathname, host, tsEnabled, status, cacheState, ms }) {
  const ts = new Date().toISOString();
  console.log(
    `[${ts}] GET ${pathname} host=${host} ts=${tsEnabled ? 1 : 0} status=${status} cache=${cacheState} ${ms}ms`,
  );
}

const server = http.createServer(async (req, res) => {
  const startedAt = Date.now();
  const method = req.method || "GET";
  const reqUrl = new URL(req.url || "/", `http://${HOST}:${PORT}`);
  const { pathname, searchParams } = reqUrl;

  if (pathname === "/healthz") {
    res.writeHead(200, { "content-type": "text/plain; charset=utf-8" });
    res.end("ok\n");
    return;
  }

  if (method !== "GET" || (pathname !== "/tools/clash2sfa" && pathname !== "/")) {
    sendJson(res, 404, { error: "not_found" });
    return;
  }

  const rawUpstream = searchParams.get("url");
  if (!rawUpstream) {
    sendJson(res, 400, { error: "missing required query parameter: url" });
    return;
  }

  let upstreamUrl;
  try {
    upstreamUrl = new URL(rawUpstream);
  } catch {
    sendJson(res, 400, { error: "invalid url" });
    return;
  }

  if (upstreamUrl.protocol !== "http:" && upstreamUrl.protocol !== "https:") {
    sendJson(res, 400, { error: "url must use http or https" });
    return;
  }

  const tsParam = (searchParams.get("ts") || "1").toLowerCase();
  const tsEnabled = tsParam !== "0" && tsParam !== "false";

  const refreshParam = (searchParams.get("refresh") || "0").toLowerCase();
  const forceRefresh = refreshParam === "1" || refreshParam === "true";

  const cacheKey = `${upstreamUrl.toString()}|ts=${tsEnabled ? 1 : 0}`;
  const cached = cache.get(cacheKey);
  const now = Date.now();

  if (!forceRefresh && cached && cached.expiresAt > now) {
    sendJson(res, 200, cached.body, {
      ...cached.headers,
      "x-cache": "HIT",
    });
    logReq({
      pathname,
      host: upstreamUrl.host,
      tsEnabled,
      status: 200,
      cacheState: "HIT",
      ms: Date.now() - startedAt,
    });
    return;
  }

  try {
    const upstreamResp = await fetch(upstreamUrl, {
      headers: { "user-agent": "clash-verge/v2.0" },
      signal: AbortSignal.timeout(FETCH_TIMEOUT_MS),
    });
    if (!upstreamResp.ok) {
      throw new Error(`upstream HTTP ${upstreamResp.status}`);
    }

    const yamlText = await upstreamResp.text();
    const config = convertClashYaml(yamlText, {
      tsEnabled,
      tsAuthKey: tsEnabled ? TAILSCALE_AUTH_KEY : "",
    });

    const headers = {};
    for (const name of PASSTHROUGH_HEADERS) {
      const value = upstreamResp.headers.get(name);
      if (value) headers[name] = value;
    }

    const body = Buffer.from(JSON.stringify(config, null, 2) + "\n", "utf8");
    setCache(cacheKey, {
      body,
      headers,
      expiresAt: Date.now() + CACHE_TTL_MS,
    });

    sendJson(res, 200, body, {
      ...headers,
      "x-cache": "MISS",
    });
    logReq({
      pathname,
      host: upstreamUrl.host,
      tsEnabled,
      status: 200,
      cacheState: "MISS",
      ms: Date.now() - startedAt,
    });
  } catch (err) {
    if (cached) {
      sendJson(res, 200, cached.body, {
        ...cached.headers,
        "x-cache": "STALE",
      });
      logReq({
        pathname,
        host: upstreamUrl.host,
        tsEnabled,
        status: 200,
        cacheState: "STALE",
        ms: Date.now() - startedAt,
      });
      return;
    }

    const msg = err instanceof Error ? err.message : "upstream_error";
    console.error(`[${new Date().toISOString()}] ERROR host=${upstreamUrl.host} ${msg}`);
    sendJson(res, 502, { error: "upstream_failed", detail: msg });
    logReq({
      pathname,
      host: upstreamUrl.host,
      tsEnabled,
      status: 502,
      cacheState: "MISS",
      ms: Date.now() - startedAt,
    });
  }
});

server.listen(PORT, HOST, () => {
  console.log(
    `clash2sfa listening on http://${HOST}:${PORT} (auth_key=${TAILSCALE_AUTH_KEY ? "configured" : "none"}, cache_ttl=${CACHE_TTL_MS / 1000}s)`,
  );
});

for (const sig of ["SIGINT", "SIGTERM"]) {
  process.on(sig, () => {
    server.close(() => process.exit(0));
    setTimeout(() => process.exit(0), 3000).unref();
  });
}

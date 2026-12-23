// Pure ESM converter: Clash/Mihomo YAML -> sing-box 1.14+ JSON (KISS).
// Never logs URLs, proxy credentials, or Tailscale auth keys.

import { parse as parseYaml } from "yaml";

const DEFAULT_TS_DOMAIN = "ts.net";
const GEOSITE_SRS_BASE =
  "https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/sing/geo/geosite";
const GEOIP_SRS_BASE =
  "https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/sing/geo/geoip";
const DEFAULT_URLTEST_URL = "https://www.gstatic.com/generate_204";
const DEFAULT_URLTEST_INTERVAL_SEC = 180;
const DEFAULT_URLTEST_TOLERANCE = 50;

const BATCHABLE_KEYS = {
  DOMAIN: "domain",
  "DOMAIN-SUFFIX": "domain_suffix",
  "DOMAIN-KEYWORD": "domain_keyword",
  "IP-CIDR": "ip_cidr",
  "IP-CIDR6": "ip_cidr",
};

function buildTls({
  enabled = true,
  serverName = null,
  insecure = false,
  alpn = null,
  fingerprint = null,
  realityOpts = null,
} = {}) {
  const tls = { enabled };
  if (serverName) tls.server_name = String(serverName);
  if (insecure) tls.insecure = true;
  if (Array.isArray(alpn) && alpn.length > 0) {
    tls.alpn = alpn.map(String);
  }
  if (fingerprint) {
    tls.utls = { enabled: true, fingerprint: String(fingerprint) };
  }
  if (realityOpts && typeof realityOpts === "object") {
    const reality = { enabled: true };
    if (realityOpts["public-key"]) {
      reality.public_key = String(realityOpts["public-key"]);
    }
    if (realityOpts["short-id"] !== undefined && realityOpts["short-id"] !== null) {
      reality.short_id = String(realityOpts["short-id"]);
    }
    tls.reality = reality;
  }
  return tls;
}

function buildTransport(proxy) {
  const network = String(proxy.network || "").toLowerCase();
  if (!network || network === "tcp") return null;

  if (network === "ws") {
    const opts = proxy["ws-opts"] || {};
    const transport = { type: "ws" };
    if (opts.path) transport.path = String(opts.path);
    if (opts.headers && typeof opts.headers === "object") {
      const entries = Object.entries(opts.headers);
      if (entries.length > 0) {
        transport.headers = Object.fromEntries(
          entries.map(([k, v]) => [String(k), String(v)]),
        );
      }
    }
    return transport;
  }

  if (network === "grpc") {
    const opts = proxy["grpc-opts"] || {};
    const transport = { type: "grpc" };
    if (opts["grpc-service-name"]) {
      transport.service_name = String(opts["grpc-service-name"]);
    }
    return transport;
  }

  if (network === "http") {
    const opts = proxy["h2-opts"] || proxy["http-opts"] || {};
    const transport = { type: "http" };
    if (opts.path) {
      transport.path = String(Array.isArray(opts.path) ? opts.path[0] : opts.path);
    }
    if (opts.host) {
      transport.host = Array.isArray(opts.host)
        ? opts.host.map(String)
        : [String(opts.host)];
    }
    return transport;
  }

  return null;
}

export function convertProxy(proxy) {
  if (!proxy || typeof proxy !== "object") return null;
  const ptype = String(proxy.type || "").toLowerCase();
  const tag = String(proxy.name || "").trim();
  const server = proxy.server;
  const port = proxy.port;
  if (!tag || !server || port === undefined || port === null) return null;

  const serverPort = Number.parseInt(String(port), 10);
  if (!Number.isFinite(serverPort)) return null;

  const sni = proxy.servername || proxy.sni || null;
  const insecure = Boolean(proxy["skip-cert-verify"]);
  const alpn = Array.isArray(proxy.alpn) ? proxy.alpn : null;
  const fingerprint = proxy["client-fingerprint"]
    ? String(proxy["client-fingerprint"])
    : null;

  if (ptype === "hysteria2") {
    const out = {
      type: "hysteria2",
      tag,
      server: String(server),
      server_port: serverPort,
      password: String(proxy.password ?? ""),
      tls: buildTls({
        enabled: true,
        serverName: sni,
        insecure,
        alpn,
      }),
    };
    if (proxy.obfs) {
      const obfs = { type: String(proxy.obfs) };
      if (proxy["obfs-password"] !== undefined && proxy["obfs-password"] !== null) {
        obfs.password = String(proxy["obfs-password"]);
      }
      out.obfs = obfs;
    }
    return out;
  }

  if (ptype === "vless") {
    const out = {
      type: "vless",
      tag,
      server: String(server),
      server_port: serverPort,
      uuid: String(proxy.uuid ?? ""),
    };
    if (proxy.flow) out.flow = String(proxy.flow);
    if (proxy["packet-encoding"]) {
      out.packet_encoding = String(proxy["packet-encoding"]);
    }
    if (proxy.tls || sni || proxy["reality-opts"]) {
      out.tls = buildTls({
        enabled: true,
        serverName: sni,
        insecure,
        alpn,
        fingerprint,
        realityOpts: proxy["reality-opts"] || null,
      });
    }
    const transport = buildTransport(proxy);
    if (transport) out.transport = transport;
    return out;
  }

  if (ptype === "anytls") {
    return {
      type: "anytls",
      tag,
      server: String(server),
      server_port: serverPort,
      password: String(proxy.password ?? ""),
      tls: buildTls({
        enabled: true,
        serverName: sni,
        insecure,
        alpn,
        fingerprint,
      }),
    };
  }

  if (ptype === "trojan") {
    const out = {
      type: "trojan",
      tag,
      server: String(server),
      server_port: serverPort,
      password: String(proxy.password ?? ""),
      tls: buildTls({
        enabled: true,
        serverName: sni,
        insecure,
        alpn,
        fingerprint,
      }),
    };
    const transport = buildTransport(proxy);
    if (transport) out.transport = transport;
    return out;
  }

  if (ptype === "ss") {
    return {
      type: "shadowsocks",
      tag,
      server: String(server),
      server_port: serverPort,
      method: String(proxy.cipher ?? ""),
      password: String(proxy.password ?? ""),
    };
  }

  if (ptype === "vmess") {
    const out = {
      type: "vmess",
      tag,
      server: String(server),
      server_port: serverPort,
      uuid: String(proxy.uuid ?? ""),
      alter_id: Number.parseInt(String(proxy.alterId ?? 0), 10) || 0,
      security: String(proxy.cipher ?? "auto"),
    };
    if (proxy.tls) {
      out.tls = buildTls({
        enabled: true,
        serverName: sni,
        insecure,
        alpn,
        fingerprint,
      });
    }
    const transport = buildTransport(proxy);
    if (transport) out.transport = transport;
    return out;
  }

  return null;
}

function splitTopLevelCommas(text) {
  const parts = [];
  let depth = 0;
  let start = 0;
  for (let i = 0; i < text.length; i += 1) {
    const ch = text[i];
    if (ch === "(") depth += 1;
    else if (ch === ")") depth = Math.max(0, depth - 1);
    else if (ch === "," && depth === 0) {
      parts.push(text.slice(start, i).trim());
      start = i + 1;
    }
  }
  parts.push(text.slice(start).trim());
  return parts;
}

function stripOuterParens(text) {
  let s = text.trim();
  while (s.startsWith("(") && s.endsWith(")")) {
    let depth = 0;
    let wrapsAll = true;
    for (let i = 0; i < s.length; i += 1) {
      if (s[i] === "(") depth += 1;
      else if (s[i] === ")") {
        depth -= 1;
        if (depth === 0 && i < s.length - 1) {
          wrapsAll = false;
          break;
        }
      }
    }
    if (wrapsAll) s = s.slice(1, -1).trim();
    else break;
  }
  return s;
}

function registerRuleSet(registry, kind, name) {
  const key = name.toLowerCase();
  const tag = `${kind}-${key}`;
  if (!registry.has(tag)) {
    const base = kind === "geosite" ? GEOSITE_SRS_BASE : GEOIP_SRS_BASE;
    registry.set(tag, {
      tag,
      type: "remote",
      format: "binary",
      url: `${base}/${key}.srs`,
    });
  }
  return tag;
}

export function parseRuleCondition(expr, ruleSets) {
  const s = stripOuterParens(expr);
  const parts = splitTopLevelCommas(s);
  if (parts.length === 0) return null;

  const rtype = parts[0].toUpperCase();

  if (rtype === "AND" || rtype === "OR") {
    if (parts.length < 2) return null;
    const inner = stripOuterParens(parts[1]);
    const subExprs = splitTopLevelCommas(inner);
    const subRules = [];
    for (const sub of subExprs) {
      const parsed = parseRuleCondition(sub, ruleSets);
      if (!parsed) return null;
      subRules.push(parsed);
    }
    return {
      type: "logical",
      mode: rtype.toLowerCase(),
      rules: subRules,
    };
  }

  if (rtype === "NOT") {
    if (parts.length < 2) return null;
    const inner = parseRuleCondition(parts[1], ruleSets);
    if (!inner) return null;
    inner.invert = !inner.invert;
    return inner;
  }

  if (parts.length < 2) return null;
  const val = parts[1].trim();

  if (rtype === "DOMAIN") return { domain: [val] };
  if (rtype === "DOMAIN-SUFFIX") return { domain_suffix: [val] };
  if (rtype === "DOMAIN-KEYWORD") return { domain_keyword: [val] };
  if (rtype === "IP-CIDR" || rtype === "IP-CIDR6") return { ip_cidr: [val] };
  if (rtype === "GEOIP") {
    if (val.toLowerCase() === "private") return { ip_is_private: true };
    return { rule_set: [registerRuleSet(ruleSets, "geoip", val)] };
  }
  if (rtype === "GEOSITE") {
    return { rule_set: [registerRuleSet(ruleSets, "geosite", val)] };
  }
  return null;
}

function targetAction(target, validOutbounds) {
  const t = String(target || "").trim();
  if (t.toUpperCase() === "REJECT") return { action: "reject" };
  if (t.toUpperCase() === "DIRECT") return { outbound: "DIRECT" };
  if (validOutbounds.has(t)) return { outbound: t };
  return null;
}

function filterNodes(nodeTags, includeFilter, excludeFilter) {
  let result = nodeTags;
  if (includeFilter) {
    const pat = new RegExp(includeFilter);
    result = result.filter((t) => pat.test(t));
  }
  if (excludeFilter) {
    const pat = new RegExp(excludeFilter);
    result = result.filter((t) => !pat.test(t));
  }
  return result;
}

export function convertConfig(clash, options = {}) {
  const tsEnabled = options.tsEnabled !== false;
  const tsDomain = options.tsDomain || DEFAULT_TS_DOMAIN;
  const tsAuthKey =
    typeof options.tsAuthKey === "string" ? options.tsAuthKey.trim() : "";
  const includeAllNodesInMain = options.includeAllNodesInMain !== false;

  const rawProxies = Array.isArray(clash?.proxies) ? clash.proxies : [];
  const convertedProxies = [];
  for (const p of rawProxies) {
    const out = convertProxy(p);
    if (out) convertedProxies.push(out);
  }
  const nodeTags = convertedProxies.map((p) => p.tag);

  const rawGroups = Array.isArray(clash?.["proxy-groups"])
    ? clash["proxy-groups"]
    : [];
  const groupNames = rawGroups
    .filter((g) => g && typeof g === "object" && g.name)
    .map((g) => String(g.name));

  // REJECT maps to { action: "reject" } in rules instead of a deprecated block outbound.
  const validGroupRefs = new Set([...nodeTags, ...groupNames, "DIRECT"]);

  const groupOutbounds = [];
  for (const g of rawGroups) {
    if (!g || typeof g !== "object" || !g.name) continue;
    const gname = String(g.name);
    const gtype = String(g.type || "select").toLowerCase();
    const members = [];
    const seen = new Set();

    const addMember = (tag) => {
      if (tag === gname || seen.has(tag) || !validGroupRefs.has(tag)) return;
      seen.add(tag);
      members.push(tag);
    };

    for (const ref of Array.isArray(g.proxies) ? g.proxies : []) {
      addMember(String(ref));
    }

    if (g["include-all"] || g["include-all-proxies"]) {
      for (const tag of filterNodes(nodeTags, g.filter, g["exclude-filter"])) {
        addMember(tag);
      }
    }

    if (includeAllNodesInMain && gname === "main" && gtype === "select") {
      for (const tag of nodeTags) addMember(tag);
      addMember("DIRECT");
    }

    if (members.length === 0) continue;

    if (gtype === "url-test" || gtype === "fallback") {
      const item = {
        type: "urltest",
        tag: gname,
        outbounds: members,
      };
      if (g.url && String(g.url) !== DEFAULT_URLTEST_URL) {
        item.url = String(g.url);
      }
      if (
        typeof g.interval === "number" &&
        g.interval > 0 &&
        Math.trunc(g.interval) !== DEFAULT_URLTEST_INTERVAL_SEC
      ) {
        item.interval = `${Math.trunc(g.interval)}s`;
      }
      if (
        typeof g.tolerance === "number" &&
        g.tolerance >= 0 &&
        Math.trunc(g.tolerance) !== DEFAULT_URLTEST_TOLERANCE
      ) {
        item.tolerance = Math.trunc(g.tolerance);
      }
      groupOutbounds.push(item);
    } else {
      groupOutbounds.push({
        type: "selector",
        tag: gname,
        outbounds: members,
      });
    }
  }

  const outbounds = [
    ...groupOutbounds,
    ...convertedProxies,
    { type: "direct", tag: "DIRECT" },
  ];
  const validOutbounds = new Set(outbounds.map((o) => o.tag));

  let defaultProxyGroup = "DIRECT";
  if (validOutbounds.has("main")) defaultProxyGroup = "main";
  else if (groupOutbounds.length > 0) defaultProxyGroup = groupOutbounds[0].tag;
  else if (nodeTags.length > 0) defaultProxyGroup = nodeTags[0];

  const ruleSets = new Map();
  const routeRules = [
    { action: "sniff" },
    { protocol: "dns", action: "hijack-dns" },
  ];
  if (tsEnabled) {
    routeRules.push(
      {
        ip_cidr: ["100.64.0.0/10", "fd7a:115c:a1e0::/48"],
        outbound: "ts-ep",
      },
      {
        domain_suffix: [tsDomain],
        outbound: "ts-ep",
      },
    );
  }

  const directDomains = new Set();
  const directDomainSuffixes = new Set();
  let routeFinal = defaultProxyGroup;
  let lastBatchKey = null;

  for (const rawRule of Array.isArray(clash?.rules) ? clash.rules : []) {
    if (typeof rawRule !== "string") continue;
    const ruleStr = rawRule.trim();
    if (!ruleStr || ruleStr.startsWith("#")) continue;

    const parts = splitTopLevelCommas(ruleStr);
    if (parts.length === 0) continue;
    const rtype = parts[0].toUpperCase();

    if (rtype === "MATCH") {
      if (parts.length >= 2 && validOutbounds.has(parts[1])) {
        routeFinal = parts[1];
      }
      continue;
    }

    if (rtype === "AND" || rtype === "OR" || rtype === "NOT") {
      if (parts.length < 3) continue;
      const action = targetAction(parts[2], validOutbounds);
      const cond = parseRuleCondition(`${rtype},${parts[1]}`, ruleSets);
      if (!action || !cond) continue;
      Object.assign(cond, action);
      routeRules.push(cond);
      lastBatchKey = null;
      continue;
    }

    if (parts.length < 3) continue;
    const value = parts[1].trim();
    const target = parts[2].trim();
    const action = targetAction(target, validOutbounds);
    if (!action) continue;

    if (target.toUpperCase() === "DIRECT") {
      if (rtype === "DOMAIN-SUFFIX") directDomainSuffixes.add(value);
      else if (rtype === "DOMAIN") directDomains.add(value);
    }

    if (Object.hasOwn(BATCHABLE_KEYS, rtype)) {
      const sbKey = BATCHABLE_KEYS[rtype];
      const batchKey = `${sbKey}\0${target}`;
      if (lastBatchKey === batchKey && routeRules.length > 0) {
        routeRules[routeRules.length - 1][sbKey].push(value);
      } else {
        routeRules.push({ [sbKey]: [value], ...action });
        lastBatchKey = batchKey;
      }
      continue;
    }

    if (rtype === "GEOIP") {
      const entry =
        value.toLowerCase() === "private"
          ? { ip_is_private: true, ...action }
          : { rule_set: [registerRuleSet(ruleSets, "geoip", value)], ...action };
      routeRules.push(entry);
      lastBatchKey = null;
      continue;
    }

    if (rtype === "GEOSITE") {
      routeRules.push({
        rule_set: [registerRuleSet(ruleSets, "geosite", value)],
        ...action,
      });
      lastBatchKey = null;
    }
  }

  const ruleSetEntries = Array.from(ruleSets.values());

  const dnsServers = [];
  if (tsEnabled) {
    dnsServers.push({
      type: "tailscale",
      tag: "ts-dns",
      endpoint: "ts-ep",
      accept_search_domain: true,
    });
  }
  dnsServers.push(
    {
      type: "udp",
      tag: "direct-dns",
      server: "223.5.5.5",
    },
    {
      type: "https",
      tag: "proxy-dns",
      server: "1.1.1.1",
      detour: defaultProxyGroup,
    },
  );

  const dnsRules = [];
  if (tsEnabled) {
    dnsRules.push({
      domain_suffix: [tsDomain],
      server: "ts-dns",
    });
  }

  let dnsFinal;
  if (ruleSets.has("geosite-gfw")) {
    dnsRules.push({
      rule_set: ["geosite-gfw"],
      server: "proxy-dns",
    });
    dnsFinal = "direct-dns";
  } else {
    if (directDomains.size > 0) {
      dnsRules.push({
        domain: Array.from(directDomains).sort(),
        server: "direct-dns",
      });
    }
    if (directDomainSuffixes.size > 0) {
      dnsRules.push({
        domain_suffix: Array.from(directDomainSuffixes).sort(),
        server: "direct-dns",
      });
    }
    if (ruleSets.has("geosite-cn")) {
      dnsRules.push({
        rule_set: ["geosite-cn"],
        server: "direct-dns",
      });
    }
    dnsFinal = "proxy-dns";
  }

  const config = {
    dns: {
      servers: dnsServers,
      rules: dnsRules,
      final: dnsFinal,
    },
  };

  if (ruleSetEntries.length > 0) {
    config.http_clients = [
      {
        tag: "proxy-http",
        detour: defaultProxyGroup,
      },
    ];
  }

  if (tsEnabled) {
    const endpoint = {
      type: "tailscale",
      tag: "ts-ep",
    };
    if (tsAuthKey) endpoint.auth_key = tsAuthKey;
    config.endpoints = [endpoint];
  }

  config.inbounds = [
    {
      type: "tun",
      tag: "tun-in",
      address: ["172.19.0.1/30", "fdfe:dcba:9876::1/126"],
      auto_route: true,
    },
  ];

  config.outbounds = outbounds;

  config.route = {
    ...(ruleSetEntries.length > 0 ? { rule_set: ruleSetEntries } : {}),
    rules: routeRules,
    final: routeFinal,
    auto_detect_interface: true,
    default_domain_resolver: "direct-dns",
  };

  config.experimental = {
    cache_file: {
      enabled: true,
    },
  };

  return config;
}

export function convertClashYaml(yamlText, options = {}) {
  const parsed = parseYaml(yamlText);
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
    throw new Error("Input YAML did not parse to a mapping object.");
  }
  return convertConfig(parsed, options);
}

"use strict";

/**
 * The caller's address for rate limiting (review 2026-12-09).
 *
 * `X-Forwarded-For` is "what the caller sent, then what Google's front end
 * appended". The first entry is whatever the caller typed, so keying a limit
 * on it lets anyone dodge the limit with a new fake address per call. Read
 * from the right instead: skip Google's own load-balancer addresses and
 * private ones, and take the first address left of them, which Google wrote.
 */

function ipv4ToInt(ip) {
  const m = /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/.exec(ip);
  if (!m) return null;
  const parts = m.slice(1).map(Number);
  if (parts.some((p) => p > 255)) return null;
  return ((parts[0] << 24) >>> 0) + (parts[1] << 16) + (parts[2] << 8) + parts[3];
}

function inCidr(ip, base, bits) {
  const a = ipv4ToInt(ip);
  const b = ipv4ToInt(base);
  if (a === null || b === null) return false;
  const mask = bits === 0 ? 0 : (~0 << (32 - bits)) >>> 0;
  return ((a & mask) >>> 0) === ((b & mask) >>> 0);
}

/** Google front-end / load-balancer ranges and private or local addresses. */
function isInfrastructure(ip) {
  const v = ip.toLowerCase();
  if (v === "" || v === "unknown") return true;
  if (v.includes(":")) {
    return v === "::1" || v.startsWith("fe80:") || v.startsWith("fc") ||
      v.startsWith("fd") || v.startsWith("::ffff:127.");
  }
  return [
    ["10.0.0.0", 8], ["172.16.0.0", 12], ["192.168.0.0", 16],
    ["127.0.0.0", 8], ["169.254.0.0", 16], ["100.64.0.0", 10],
    ["35.191.0.0", 16], ["130.211.0.0", 22],
  ].some(([base, bits]) => inCidr(v, base, bits));
}

/**
 * [forwardedFor] is the raw header (or undefined); [remote] the socket
 * address. Returns the rightmost address that is not infrastructure.
 */
function clientAddress(forwardedFor, remote) {
  const list = typeof forwardedFor === "string" ?
    forwardedFor.split(",").map((s) => s.trim()).filter(Boolean) : [];
  for (let i = list.length - 1; i >= 0; i--) {
    if (!isInfrastructure(list[i])) return list[i];
  }
  if (remote && !isInfrastructure(String(remote))) return String(remote);
  return list[0] || (remote ? String(remote) : "unknown");
}

module.exports = {clientAddress, isInfrastructure};

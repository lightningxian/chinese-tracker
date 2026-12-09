"use strict";
const assert = require("assert");
const {clientAddress} = require("./client_ip");

// Plain call: one address appended by Google.
assert.strictEqual(clientAddress("203.0.113.7", "169.254.1.1"), "203.0.113.7");
// A caller typing a fake first entry cannot change the key.
assert.strictEqual(clientAddress("1.2.3.4, 203.0.113.7", "169.254.1.1"), "203.0.113.7");
assert.strictEqual(clientAddress("9.9.9.9, 8.8.8.8, 203.0.113.7", undefined), "203.0.113.7");
// Google's load balancer appended after the client is skipped.
assert.strictEqual(clientAddress("1.2.3.4, 203.0.113.7, 35.191.10.2", undefined), "203.0.113.7");
assert.strictEqual(clientAddress("203.0.113.7, 130.211.0.5", undefined), "203.0.113.7");
// Private addresses are skipped too.
assert.strictEqual(clientAddress("203.0.113.7, 10.1.2.3", undefined), "203.0.113.7");
// IPv6 clients.
assert.strictEqual(clientAddress("2001:db8::1", undefined), "2001:db8::1");
// Nothing usable: falls back without throwing.
assert.strictEqual(clientAddress(undefined, "198.51.100.2"), "198.51.100.2");
assert.strictEqual(clientAddress(undefined, undefined), "unknown");
assert.strictEqual(clientAddress("10.0.0.1", undefined), "10.0.0.1");
console.log("client_ip: 10 of 10 pass");

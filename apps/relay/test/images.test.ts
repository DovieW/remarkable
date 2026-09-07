import assert from "node:assert/strict";
import test from "node:test";
import { isPrivateAddress, validateUpstreamUrl, pinnedFetch } from "../src/images.js";
import { createServer } from "node:http";

test("classifies private and special network destinations", () => {
  for (const address of ["127.0.0.1", "10.1.2.3", "172.20.1.1", "192.168.1.1", "169.254.1.2", "198.18.0.1", "203.0.113.5", "224.0.0.1", "::", "::1", "::ffff:127.0.0.1", "fd00::1", "fe80::1", "fe90::1", "ff02::1"]) assert.equal(isPrivateAddress(address), true, address);
  assert.equal(isPrivateAddress("1.1.1.1"), false);
  assert.equal(isPrivateAddress("2606:4700:4700::1111"), false);
  for (const value of ["::ffff:7f00:1", "0:0:0:0:0:ffff:a00:1", "::ffff:c0a8:101", "2001:db8::1", "2002:7f00:1::"]) assert.equal(isPrivateAddress(value), true, value);
  assert.equal(isPrivateAddress("::ffff:101:101"), false);
});

test("pinned connection never resolves a hostname a second time", async (t) => {
  const server = createServer((req, res) => { assert.match(req.headers.host ?? "", /^pin\.example:/); res.end("pinned"); });
  await new Promise<void>((resolve) => server.listen(0, "127.0.0.1", resolve));
  t.after(() => server.close()); const address = server.address(); assert.ok(address && typeof address !== "string");
  let lookups = 0;
  const resolver = (async () => { lookups++; return [{ address: "127.0.0.1", family: 4 }]; }) as typeof import("node:dns/promises").lookup;
  const result = await pinnedFetch(`http://pin.example:${address.port}/`, {}, true, resolver);
  assert.equal(await result.text(), "pinned"); assert.equal(lookups, 1);
  await assert.rejects(pinnedFetch("https://pin.example/", {}, false, resolver), /private/);
});

test("pinned fetch rejects redirects without visiting the target", async (t) => {
  const server = createServer((_req, res) => { res.writeHead(302, { location: "http://127.0.0.1:1/private" }); res.end(); });
  await new Promise<void>((resolve) => server.listen(0, "127.0.0.1", resolve)); t.after(() => server.close());
  const address = server.address(); assert.ok(address && typeof address !== "string");
  await assert.rejects(pinnedFetch(`http://127.0.0.1:${address.port}/`, {}, true), /302/);
});

test("requires HTTPS and rejects URL credentials", async () => {
  await assert.rejects(validateUpstreamUrl("http://example.com/image.png"), /HTTPS/);
  await assert.rejects(validateUpstreamUrl("https://user:pass@example.com/image.png"), /user info/);
  const internal = await validateUpstreamUrl("http://terminus:3000/image.png", true);
  assert.equal(internal.hostname, "terminus");
});

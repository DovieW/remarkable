import assert from "node:assert/strict";
import test from "node:test";
import { mkdtemp, rm } from "node:fs/promises";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { EventLedger } from "../src/ledger.js";

test("fresh startup skips history and acknowledged events never dispatch", async (t) => {
  const dir = await mkdtemp(join(tmpdir(), "ha-ledger-")); t.after(() => rm(dir, { recursive: true, force: true }));
  const ledger = await EventLedger.load(join(dir, "state.json"), "test");
  await ledger.initialize([{ id: "old", cursor: 3, action_id: "light", value: null }]);
  let sends = 0; const send = async () => { sends++; };
  await ledger.process({ id: "old", cursor: 3, action_id: "light", value: null }, true, send, async () => {});
  await ledger.process({ id: "acked", cursor: 4, action_id: "light", value: null, acknowledged: true }, true, send, async () => {});
  assert.equal(sends, 0); assert.equal(ledger.cursor, 4);
});
test("crash uncertainty is never replayed, and ack failure retries only ack", async (t) => {
  const dir = await mkdtemp(join(tmpdir(), "ha-ledger-")); t.after(() => rm(dir, { recursive: true, force: true }));
  const path = join(dir, "state.json"); let ledger = await EventLedger.load(path, "test"); await ledger.initialize([]);
  let sends = 0; const event = { id: "one", cursor: 1, action_id: "light", value: null };
  await assert.rejects(ledger.process(event, true, async () => { sends++; throw new Error("timeout after possible execution"); }, async () => {}));
  ledger = await EventLedger.load(path, "test");
  assert.equal(await ledger.process(event, true, async () => { sends++; }, async () => {}), "uncertain"); assert.equal(sends, 1);
  const next = { ...event, id: "two", cursor: 2 };
  await assert.rejects(ledger.process(next, true, async () => { sends++; }, async () => { throw new Error("ack offline"); }));
  ledger = await EventLedger.load(path, "test");
  let acks = 0; await ledger.process(next, true, async () => { sends++; }, async () => { acks++; });
  assert.equal(sends, 2); assert.equal(acks, 1);
  await assert.rejects(EventLedger.load(path, "different scope"), /scope/);
});

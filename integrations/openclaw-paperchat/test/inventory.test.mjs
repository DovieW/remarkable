import assert from "node:assert/strict";
import { mkdtemp, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

import { __testing } from "../dist/index.js";

test("inventory bounds visible sessions and imports only user-facing history", async () => {
  const root = await mkdtemp(join(tmpdir(), "paperchat-inventory-"));
  try {
    const transcript = join(root, "session.jsonl");
    await writeFile(transcript, [
      { id: "one", timestamp: "2026-07-21T20:00:00.000Z", message: { role: "user", content: [{ type: "text", text: "Hello" }] } },
      { id: "two", timestamp: "2026-07-21T20:00:01.000Z", message: { role: "system", content: "private runtime prompt" } },
      { id: "three", timestamp: "2026-07-21T20:00:02.000Z", message: { role: "assistant", content: [{ type: "text", text: "Hi there" }] } },
    ].map((row) => JSON.stringify(row)).join("\n"), { mode: 0o600 });
    const rows = [
      { sessionKey: "agent:main:paperchat:test", entry: { sessionFile: transcript, label: "Tablet chat", updatedAt: 30 } },
      { sessionKey: "agent:main:global:main", entry: { sessionFile: transcript, updatedAt: 20 } },
      { sessionKey: "agent:main:system:jobs", entry: { sessionFile: transcript, updatedAt: 10 } },
    ];
    const api = {
      config: { agents: { list: [{ id: "main" }] } },
      runtime: { agent: { session: { listSessionEntries: () => rows } } },
    };
    const result = await __testing.inventory(api, new Map(), "all");
    assert.deepEqual(result.agents, [{ id: "main", name: "main" }]);
    assert.equal(result.sessions.length, 1);
    assert.equal(result.sessions[0].title, "Tablet chat");
    assert.deepEqual(result.messages.map((message) => [message.role, message.body]), [
      ["user", "Hello"],
      ["assistant", "Hi there"],
    ]);
  } finally {
    await rm(root, { recursive: true, force: true });
  }
});

test("managed inventory exposes only Chat-owned or explicitly labeled sessions", async () => {
  const rows = [
    { sessionKey: "agent:main:web:internal-test", entry: { label: "Reply with only OK", updatedAt: 50 } },
    { sessionKey: "agent:main:explicit:helper", entry: { label: "[paperchat] Should still be excluded", updatedAt: 45 } },
    { sessionKey: "agent:main:sms:adopt-me", entry: { label: "PaperChat: Dovie", updatedAt: 40 } },
    { sessionKey: "paperchat:local-session", entry: { label: "Tablet chat", updatedAt: 30 } },
    { sessionKey: "agent:main:sms:owned-session", entry: { label: "Conversation", updatedAt: 20 } },
  ];
  const api = {
    config: { agents: { list: [{ id: "main", name: "Atlas" }] } },
    runtime: { agent: { session: { listSessionEntries: () => rows } } },
  };
  const owned = new Map([["agent:main:sms:owned-session", "2026-07-21T19:00:00.000Z"]]);
  const result = await __testing.inventory(api, owned, "managed");
  assert.deepEqual(result.sessions.map((session) => session.session_key), [
    "agent:main:sms:adopt-me",
    "paperchat:local-session",
    "agent:main:sms:owned-session",
  ]);
  assert.equal(result.sessions[0].title, "Dovie");
  assert.equal(result.sessions[0].source, "openclaw");
  assert.equal(result.sessions[1].source, "paperchat");
  assert.equal(result.sessions[2].preserve_title, true);
  assert.deepEqual(result.agents, [{ id: "main", name: "Atlas" }]);
  assert.equal(result.inventory_complete, true);
  assert.ok(result.inventory_generation);
});

test("owned PaperChat sessions are not re-imported and action message ids are stable", async () => {
  const root = await mkdtemp(join(tmpdir(), "paperchat-owned-"));
  try {
    const transcript = join(root, "session.jsonl");
    await writeFile(transcript, JSON.stringify({ id: "duplicate", timestamp: "2026-07-21T20:00:00.000Z", message: { role: "user", content: "Do not import me again" } }), { mode: 0o600 });
    const sessionKey = "paperchat:owned-session";
    const api = {
      config: { agents: { list: [] } },
      runtime: { agent: { session: { listSessionEntries: () => [{ sessionKey, entry: { sessionFile: transcript, updatedAt: 40 } }] } } },
    };
    const result = await __testing.inventory(api, new Map([[sessionKey, "2026-07-21T19:00:00.000Z"]]));
    assert.equal(result.sessions.length, 1);
    assert.deepEqual(result.messages, []);
    assert.equal(__testing.stableId(sessionKey, "assistant", "same-action"), __testing.stableId(sessionKey, "assistant", "same-action"));
    assert.notEqual(__testing.stableId(sessionKey, "assistant", "same-action"), __testing.stableId(sessionKey, "assistant", "other-action"));
  } finally {
    await rm(root, { recursive: true, force: true });
  }
});

test("inventory derives a useful title and collapses adjacent duplicate assistant records", async () => {
  const root = await mkdtemp(join(tmpdir(), "paperchat-derived-"));
  try {
    const transcript = join(root, "session.jsonl");
    await writeFile(transcript, [
      { id: "user-one", timestamp: "2026-07-21T20:00:00.000Z", message: { role: "user", content: "Plan the migration safely" } },
      { id: "assistant-one", timestamp: "2026-07-21T20:00:01.000Z", message: { role: "assistant", content: "Here is the plan" } },
      { id: "assistant-duplicate", timestamp: "2026-07-21T20:00:02.000Z", message: { role: "assistant", content: "Here is the plan" } },
    ].map((row) => JSON.stringify(row)).join("\n"), { mode: 0o600 });
    const sessionKey = "agent:main:web:derived-title";
    const api = {
      config: { agents: { list: [] } },
      runtime: { agent: { session: { listSessionEntries: () => [{ sessionKey, entry: { sessionFile: transcript, lastChannel: "web", updatedAt: Date.parse("2026-07-21T20:00:02.000Z") } }] } } },
    };
    const result = await __testing.inventory(api, new Map(), "all");
    assert.equal(result.sessions[0].title, "Plan the migration safely");
    assert.deepEqual(result.messages.map((message) => [message.role, message.body]), [["user", "Plan the migration safely"], ["assistant", "Here is the plan"]]);
    assert.deepEqual(result.replace_session_messages, [sessionKey]);
  } finally {
    await rm(root, { recursive: true, force: true });
  }
});

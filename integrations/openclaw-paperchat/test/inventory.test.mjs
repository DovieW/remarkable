import assert from "node:assert/strict";
import { mkdtemp, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

import { __testing } from "../dist/index.js";

test("current agent map and identity-based SQLite history preserve ownership and delivery",async()=>{
  const seen=[];const identityReads=[];
  const key="agent:phone:sms:direct:+15550001111";
  const entry={sessionId:"sqlite-session",updatedAt:1234,delivery:{kind:"external",context:{channel:"sms"},origin:{provider:"sms"}}};
  const api={config:{agents:{entries:{main:{name:"Main"},phone:{name:"Phone"}}}},runtime:{agent:{session:{listSessionEntries:({agentId,readOnly})=>{
    assert.equal(readOnly,true);seen.push(agentId);return agentId==="phone"?[{sessionKey:key,entry}]:[];
  }}}}};
  const reader=async(identity)=>{identityReads.push(identity);return [
    {entryId:"sqlite-user",createdAt:"2026-09-06T00:00:00.000Z",message:{role:"user",content:"Hello"}},
    {entryId:"sqlite-tool",message:{role:"toolResult",content:"Internal tool output"}},
    {entryId:"sqlite-assistant",createdAt:"2026-09-06T00:00:01.000Z",message:{role:"assistant",content:[{type:"text",text:"Hi"}]}}
  ];};
  const first=await __testing.inventory(api,new Map(),"managed",reader);
  assert.deepEqual(seen,["main","phone"]);assert.equal(identityReads[0].agentId,"phone");
  assert.equal(identityReads[0].sessionKey,key);assert.equal(identityReads[0].sessionId,"sqlite-session");
  assert.equal(first.sessions[0].channel,"sms");assert.equal(first.sessions[0].agent_id,"phone");
  assert.deepEqual(first.messages.map(m=>[m.id,m.body]),[["sqlite-user","Hello"],["sqlite-assistant","Hi"]]);
  const retry=await __testing.inventory(api,new Map(),"managed",reader);
  assert.equal(retry.messages.length,2,"unacknowledged imports must be retried");
  __testing.commitInventory(retry);
  assert.equal((await __testing.inventory(api,new Map(),"managed",reader)).messages.length,0);
  entry.sessionId="replacement-session";
  await assert.rejects(__testing.inventory(api,new Map(),"managed",async()=>{throw new Error("unavailable");}),/unavailable/);
  assert.equal((await __testing.inventory(api,new Map(),"managed",reader)).messages.length,2);
});

test("large inventories publish atomic per-session replacements before reconciliation",async()=>{
  const sessions=[{session_key:"session-a"},{session_key:"session-b"},{session_key:"session-c"}];
  const base={inventory_complete:true,agents:[],sessions,replace_session_messages:sessions.map(s=>s.session_key),
    messages:sessions.flatMap(s=>Array.from({length:500},(_,i)=>({session_key:s.session_key,id:String(i)})))};
  const calls=[];await __testing.publishInventory(base,[],async p=>calls.push(p));
  assert.equal(calls.length,4);assert.ok(calls.slice(0,3).every(p=>!p.inventory_complete&&p.messages.length===500));
  assert.equal(calls[3].inventory_complete,true);assert.equal(calls[3].sessions.length,3);assert.equal(calls[3].messages.length,0);
  const failed=[];await assert.rejects(__testing.publishInventory(base,[],async p=>{failed.push(p);throw new Error("offline");}));
  assert.equal(failed.length,1);assert.equal(failed[0].inventory_complete,false);
});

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

test("managed inventory exposes direct user chats, Chat-owned sessions, and explicit adoptions", async () => {
  const rows = [
    { sessionKey: "agent:main:web:internal-test", entry: { label: "Reply with only OK", updatedAt: 50 } },
    { sessionKey: "agent:main:explicit:helper", entry: { label: "[paperchat] Should still be excluded", updatedAt: 45 } },
    { sessionKey: "agent:hennie-phone:sms:direct:+18450000000", entry: { lastChannel: "sms", updatedAt: 42 } },
    { sessionKey: "agent:main:sms:adopt-me", entry: { label: "PaperChat: Dovie", updatedAt: 40 } },
    { sessionKey: "paperchat:local-session", entry: { label: "Tablet chat", updatedAt: 30 } },
    { sessionKey: "agent:main:sms:owned-session", entry: { label: "Conversation", updatedAt: 20 } },
  ];
  const api = {
    config: { agents: { list: [{ id: "main", name: "Atlas" }, { id: "hennie-phone", name: "Hennie Phone" }] } },
    runtime: { agent: { session: { listSessionEntries: () => rows } } },
  };
  const owned = new Map([["agent:main:sms:owned-session", "2026-07-21T19:00:00.000Z"]]);
  const result = await __testing.inventory(api, owned, "managed");
  assert.deepEqual(result.sessions.map((session) => session.session_key), [
    "agent:hennie-phone:sms:direct:+18450000000",
    "agent:main:sms:adopt-me",
    "paperchat:local-session",
    "agent:main:sms:owned-session",
  ]);
  assert.equal(result.sessions[0].title, "SMS - +18450000000");
  assert.equal(result.sessions[0].source, "openclaw");
  assert.equal(result.sessions[1].title, "Dovie");
  assert.equal(result.sessions[2].source, "paperchat");
  assert.equal(result.sessions[2].preserve_title, false);
  assert.equal(result.sessions[3].source, "openclaw");
  assert.equal(result.sessions[3].preserve_title, false);
  assert.deepEqual(result.agents, [{ id: "main", name: "Atlas" }, { id: "hennie-phone", name: "Hennie Phone" }]);
  assert.equal(result.inventory_complete, true);
  assert.ok(result.inventory_generation);
});

test("continued direct sessions remain OpenClaw-owned and refresh their history", async () => {
  const root = await mkdtemp(join(tmpdir(), "paperchat-direct-"));
  try {
    const transcript = join(root, "session.jsonl");
    await writeFile(transcript, JSON.stringify({
      id: "sms-user",
      timestamp: "2026-07-21T20:00:00.000Z",
      message: { role: "user", content: "Refresh this imported chat" },
    }), { mode: 0o600 });
    const sessionKey = "agent:dovie-phone:sms:direct:+18450000000";
    const api = {
      config: { agents: { list: [{ id: "dovie-phone", name: "Dovie Phone" }] } },
      runtime: { agent: { session: { listSessionEntries: () => [{
        sessionKey,
        entry: { sessionFile: transcript, lastChannel: "sms", updatedAt: 40 },
      }] } } },
    };
    const result = await __testing.inventory(api, new Map([[sessionKey, "2026-07-21T19:00:00.000Z"]]), "managed");
    assert.equal(result.sessions[0].source, "openclaw");
    assert.equal(result.sessions[0].preserve_title, false);
    assert.equal(result.sessions[0].title, "SMS - +18450000000");
    assert.deepEqual(result.messages.map((message) => message.body), ["Refresh this imported chat"]);
    assert.deepEqual(result.replace_session_messages, [sessionKey]);
  } finally {
    await rm(root, { recursive: true, force: true });
  }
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

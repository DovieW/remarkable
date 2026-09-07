import { readFile, mkdir, rmdir, open } from "node:fs/promises";
import { dirname } from "node:path";
import { createHash } from "node:crypto";
import { EventLedger, type ScreenEvent } from "./ledger.js";
import { PaperboardClient } from "@paperboard/client";
import { classify } from "./policy.js";

const required = (value: string | undefined, name: string): string => { if (!value) throw new Error(`${name} is required`); return value; };
const relay = new PaperboardClient({ baseUrl: process.env.PAPERBOARD_URL ?? "http://127.0.0.1:8787", token: required(process.env.PAPERBOARD_TOKEN, "PAPERBOARD_TOKEN") });
const device = required(process.env.PAPERBOARD_DEVICE, "PAPERBOARD_DEVICE");
const session = required(process.env.PAPERBOARD_SCREEN_SESSION, "PAPERBOARD_SCREEN_SESSION");
const haUrl = required(process.env.HA_URL, "HA_URL").replace(/\/$/, "");
const haToken = (await readFile(required(process.env.HA_TOKEN_FILE, "HA_TOKEN_FILE"), "utf8")).trim();
type AllowedAction = { domain: string; service: string; entity_id: string };
const allowlist = JSON.parse(await readFile(required(process.env.HA_ALLOWLIST_FILE, "HA_ALLOWLIST_FILE"), "utf8")) as Record<string, AllowedAction>;
const statePath = required(process.env.HA_STATE_FILE, "HA_STATE_FILE");
await mkdir(dirname(statePath), { recursive: true, mode: 0o700 });
const lockPath = statePath + ".lock";
await mkdir(lockPath, { mode: 0o700 }); // A second instance must fail closed.
const pidFile = await open(lockPath + "/pid", "wx", 0o600);
await pidFile.writeFile(String(process.pid)); await pidFile.close();
const scope = createHash("sha256").update(JSON.stringify([process.env.PAPERBOARD_URL, device, session])).digest("hex");
const ledger = await EventLedger.load(statePath, scope);
let stopping = false;
process.on("SIGTERM", () => { stopping = true; });
process.on("SIGINT", () => { stopping = true; });

try {
  while (!stopping) {
    try {
      const response = await relay.screenEvents(device, session, ledger.cursor) as { events?: ScreenEvent[] };
      const events = (response.events ?? []).sort((a, b) => a.cursor - b.cursor);
      if (!ledger.initialized) {
        await ledger.initialize(events);
        console.info("Home Assistant adapter ready. Existing event backlog was skipped.");
      } else for (const event of events) {
        const action = allowlist[event.action_id];
        const risk = action ? classify(action.domain, action.service) : "denied";
        const allowed = !!action && risk !== "denied" && (risk !== "confirm" || event.value === "confirmed");
        const outcome = await ledger.process(event, allowed, async () => {
          const result = await fetch(haUrl + "/api/services/" + action!.domain + "/" + action!.service, {
            method: "POST", signal: AbortSignal.timeout(10_000),
            headers: { Authorization: "Bearer " + haToken, "Content-Type": "application/json" },
            body: JSON.stringify({ entity_id: action!.entity_id }),
          });
          if (!result.ok) throw new Error("Home Assistant call did not confirm success");
        }, async () => { await relay.acknowledgeScreenEvent(device, session, event.id); });
        if (outcome === "uncertain") console.warn("A previous HA call has an uncertain outcome and was NOT replayed. Check the service before issuing a new action.");
      }
    } catch { console.warn("HA adapter poll/action failed; retaining durable state and retrying safely."); }
    await new Promise((resolve) => setTimeout(resolve, 1000));
  }
} finally {
  const { unlink } = await import("node:fs/promises");
  await unlink(lockPath + "/pid"); await rmdir(lockPath);
}

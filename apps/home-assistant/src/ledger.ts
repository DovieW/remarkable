import { lstat, mkdir, open, readFile, rename } from "node:fs/promises";
import { dirname } from "node:path";

export type ScreenEvent = { id: string; cursor: number; action_id: string; value: unknown; acknowledged?: boolean };
type Record = { cursor: number; status: "uncertain" | "delivered" };
type State = { version: 1; scope: string; initialized: boolean; cursor: number; records: { [id: string]: Record } };

/** Durable at-most-once dispatch. "uncertain" is written BEFORE a service call.
 * A crash or timeout can lose a call, but must never repeat a physical action.
 * A delivered record may retry only its relay acknowledgement.
 */
export class EventLedger {
  private constructor(private readonly path: string, private state: State) {}
  static async load(path: string, scope: string): Promise<EventLedger> {
    let state: State = { version: 1, scope, initialized: false, cursor: 0, records: {} };
    try {
      const info = await lstat(path);
      if (!info.isFile() || (info.mode & 0o077) !== 0 || info.uid !== process.getuid?.()) throw new Error("unsafe HA state file permissions or owner");
      const raw = JSON.parse(await readFile(path, "utf8")) as State;
      if (raw.version !== 1 || raw.scope !== scope || typeof raw.initialized !== "boolean" ||
          !Number.isSafeInteger(raw.cursor) || raw.cursor < 0 || !raw.records || typeof raw.records !== "object" || Array.isArray(raw.records)) throw new Error("invalid HA event ledger or scope");
      for (const [id, record] of Object.entries(raw.records)) {
        if (!/^[A-Za-z0-9_-]{1,128}$/.test(id) || !Number.isSafeInteger(record.cursor) || record.cursor < 0 ||
            !["uncertain", "delivered"].includes(record.status)) throw new Error("invalid HA event record");
      }
      state = raw;
    } catch (error) { if ((error as NodeJS.ErrnoException).code !== "ENOENT") throw error; }
    return new EventLedger(path, state);
  }
  get cursor(): number { return this.state.cursor; }
  get initialized(): boolean { return this.state.initialized; }
  private async save(): Promise<void> {
    await mkdir(dirname(this.path), { recursive: true, mode: 0o700 });
    const temporary = this.path + ".tmp";
    const file = await open(temporary, "wx", 0o600);
    try { await file.writeFile(JSON.stringify(this.state)); await file.sync(); } finally { await file.close(); }
    await rename(temporary, this.path);
    const directory = await open(dirname(this.path), "r");
    try { await directory.sync(); } finally { await directory.close(); }
  }
  async initialize(events: ScreenEvent[]): Promise<void> {
    if (this.state.initialized) return;
    // Never execute a pre-existing backlog when installing a new adapter.
    this.state.cursor = Math.max(0, ...events.map((event) => event.cursor));
    this.state.initialized = true; await this.save();
  }
  async process(event: ScreenEvent, allowed: boolean, dispatch: () => Promise<void>, acknowledge: () => Promise<void>): Promise<"skipped" | "sent" | "uncertain"> {
    if (!/^[A-Za-z0-9_-]{1,128}$/.test(event.id) || !Number.isSafeInteger(event.cursor) || event.cursor < 1) throw new Error("invalid screen event");
    if (!this.state.initialized) throw new Error("initialize event ledger first");
    if (event.cursor <= this.state.cursor) return "skipped";
    const record = this.state.records[event.id];
    if (record?.status === "uncertain") {
      this.state.cursor = event.cursor; await this.save(); return "uncertain";
    }
    if (event.acknowledged || !allowed) {
      this.state.cursor = event.cursor; await this.save(); return "skipped";
    }
    if (!record) {
      this.state.records[event.id] = { cursor: event.cursor, status: "uncertain" };
      await this.save(); // If this fails, dispatch is never reached.
      await dispatch(); // A rejection deliberately leaves the durable uncertain record.
      this.state.records[event.id]!.status = "delivered";
      await this.save();
    }
    await acknowledge();
    delete this.state.records[event.id];
    this.state.cursor = event.cursor;
    await this.save(); return "sent";
  }
}

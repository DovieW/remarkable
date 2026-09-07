# Experience app lifecycle

Use scripts/manage-tablet-app.sh with install, rollback, disable, enable, or
uninstall and --app chat, paperterm, inkling, paper-arcade, or chat-diagnostic.
Install accepts --bundle DIR; --dry-run performs non-mutating preflight checks.
Existing deploy/rollback/remove wrappers delegate to this implementation.

All mutations require pinned key-only remarkable-usb access, a verified Paper
Pure running OS 3.27.3.0, a healthy Xovi/AppLoad runtime, and a closed target app.
Each operation verifies a backup including app state, stages runtime files,
checks hashes, preserves prior binaries, restarts over USB, verifies the core
runtime and other applications, and restores prior binaries on activation
failure. Do not use --no-restart-xovi or --purge-data: neither is supported.

Examples:

    scripts/manage-tablet-app.sh install --app paper-arcade --dry-run
    scripts/manage-tablet-app.sh install --app paper-arcade
    scripts/manage-tablet-app.sh rollback --app paper-arcade
    scripts/manage-tablet-app.sh disable --app paper-arcade
    scripts/manage-tablet-app.sh enable --app paper-arcade
    scripts/manage-tablet-app.sh uninstall --app paper-arcade

Saved games, drafts, Inkling pages, and credentials are preserved on uninstall.
Previous, disabled, removed, and failed binaries are retained beneath
/home/root/.local/share/tablet-app-deploy/APP. Reinstall restores an uninstalled
app; rollback selects the previous bundle. Backups stay outside the repository.
App-state backup intentionally excludes .config and shared API credentials.

Runtime verification defaults to local core/app checks. Add --network explicitly
for network-service checks; a relay outage is not a broken local launcher.
On failed activation, inspect the reported rollback outcome, verify over USB,
and follow recovery.md if core runtime repair is needed. Never run recovery as
a test or mutate boot/protected OS files as an app repair shortcut.

Chat diagnostic is isolated: it does not read production config, conversations,
draft files, or the outbox, and cannot send network requests. Use it for input
tests while production Chat has pending messages. PaperTerm still requires
physical launch/input; remote injection remains disabled while it is open.

Inkling keeps its default five-second auto-send. Use AUTO OFF before private
drawing tests; SEND NOW is an explicit submission. The rendering cache reduces
CPU work, not a proven end-to-end latency guarantee.

## Home Assistant migration

The adapter now requires HA_STATE_FILE pointing to a durable private local file.
It skips the initial backlog and records an uncertain delivery before dispatch.
A crash/timeout never automatically repeats a possibly executed service call;
acknowledgement retries do not repeat the service. Inspect HA before manually
reissuing an uncertain action. This is at-most-once dispatch, not exactly-once
execution. Keep the state file across deployments.

A sibling .lock directory prevents duplicate adapters. Clean SIGINT/SIGTERM
waits for the in-flight operation and releases the lock. After a crash, confirm
the recorded PID is no longer this adapter before removing that exact stale
lock directory. Do not delete the ledger to bypass an uncertain result.
These server changes require a separate service rollout with the new variable.

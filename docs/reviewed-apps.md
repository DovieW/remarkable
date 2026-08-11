# Install the reviewed application set

This is the fast, agent-ready path for installing **Puzzles**, **NetSurf**, and
**reMarkdown** on the exact Paper Pure baseline recorded in
[`config/vellum-apps.json`](../config/vellum-apps.json).

## Owner handoff

Clone the repository in WSL or Linux, connect the unlocked tablet by USB, and
tell the agent:

> Read `AGENTS.md` and `docs/reviewed-apps.md` completely. Install the reviewed
> Puzzles, NetSurf, and reMarkdown set. Use the physical `remarkable-usb`
> connection, run the dry run first, and stop if the device or base stack does
> not match the pinned manifest.

The owner handles Developer Mode, the first password entry during SSH
bootstrap, unlocking, cable changes, and recovery-button sequences. Never give
the tablet password or passcode to the agent.

## Prerequisite boundary

The fast path requires:

- pinned key-only SSH through `remarkable-usb`;
- a Paper Pure matching the exact platform, architecture, and OS in the
  manifest;
- a current recovery plan and room for a local backup; and
- an already installed, healthy Vellum/Xovi/AppLoad foundation.

This command deliberately does not bootstrap Vellum or inject Xovi on an
unknown firmware. If the foundation check fails, the agent must revalidate the
current upstream installation and compatibility guidance in the repository's
trust order before continuing. It must not use an unreviewed root shell
pipeline or force these pinned packages onto another OS.

## Agent procedure

From the repository root:

```bash
scripts/remarkable apps list
scripts/remarkable apps install --dry-run
scripts/remarkable apps install
```

The real command:

1. matches the tablet against the pinned manifest;
2. requires a healthy core Xovi/AppLoad runtime;
3. simulates every exact Vellum transaction;
4. downloads the exact packages on the host and checks their pinned SHA-256
   hashes;
5. creates and independently verifies a fresh user-data backup;
6. transfers the packages over physical USB and verifies their Vellum
   signatures on the tablet;
7. upgrades AppLoad only from its explicitly allowed predecessor and preserves
   the recognized repository control adapter when present;
8. installs one application at a time; and
9. restarts and verifies the core runtime and installed manifest after each
   package.

It never uses Vellum's `--allow-untrusted` option. A failure on an unknown
device, OS, AppLoad build, package version, artifact hash, signature, or runtime
state is terminal rather than an invitation to bypass the check.

## After installation

Open AppLoad physically and select each application. Puzzles and NetSurf are
external framebuffer applications; reMarkdown is an AppLoad-native editor.
The automated command verifies installation and runtime integrity but does not
take over the foreground or claim that touch/display behavior was observed.

Use and limitations are recorded in
[`custom-software.md`](custom-software.md#puzzles-netsurf-and-remarkdown).

## Removal, update, and recovery

Before removal, create another backup. Remove one package at a time, check the
proposed Vellum dependency transaction, restart through USB, and verify the
core runtime:

```bash
scripts/remarkable backup --host remarkable-usb
ssh remarkable-usb '/home/root/.vellum/bin/vellum del --simulate puzzles'
ssh remarkable-usb '/home/root/.vellum/bin/vellum del puzzles'
scripts/remarkable runtime verify --host remarkable-usb --core-only --wait 0
scripts/remarkable runtime restart --host remarkable-usb --core-only
```

Substitute `netsurf` or `remarkdown` as needed. Do not use `purge` for
reMarkdown unless the owner also intends to remove package-managed data; back
up `/home/root/reMarkdown` separately before treating Markdown files as
disposable.

Do not run an unpinned blanket upgrade. Revalidate new versions and update
`config/vellum-apps.json` only after Paper Pure testing. If the runtime becomes
unhealthy, keep USB attached and run:

```bash
scripts/recover-appload-runtime.sh --core-only
```

The detailed rollback discussion remains in
[`custom-software.md`](custom-software.md#removal-and-rollback).

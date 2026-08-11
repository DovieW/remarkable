# Custom software stack

This document records the Paper Pure application stack first installed on
July 14, 2026 and expanded on August 11, 2026. It was verified against
reMarkable OS image `3.27.3.0` on the `aarch64`/`rmppure` platform.

## Installed stack

| Component | Installed version | Purpose |
| --- | --- | --- |
| Vellum | `0.3.1-r0` | Signed package management |
| Xovi | `0.3.3-r2` | Extension framework loaded into the stock UI |
| Xovi extensions | `19.0.0-r1` | Shared extension support |
| Qt resource rebuilder | `19.0.0-r1` | OS-specific stock-UI resource mapping |
| AppLoad | `0.5.3-r3` | Application launcher inside the stock UI |
| KOReader | `2026.03-r4` | E-book and document reader |
| Puzzles | `0.2.4-r4` | Simon Tatham's portable puzzle collection |
| NetSurf | `0.5.0-r1` | Lightweight browser for simple and mostly static sites |
| reMarkdown | `0.1.0-r0` | Plain-text Markdown editor with an on-screen keyboard |
| PaperTerm | repository build | Native PTY terminal for reviewed SSH profiles |
| Inkling | `0.4.3` repository build | Handwritten OpenAI conversation with status and compaction controls |
| Stock UI profile | 11 pinned Vellum packages | Small stock-interface fixes and controls |
| Guarded Xovi startup | repository build | Verified Xovi/AppLoad activation after reboot |

Inkling `0.5.1`, with an optional native scene-graph ink surface in the
repository's reviewed AppLoad adapter, is built and ready on the host but is
not in the installed-stack table because it has not yet been deployed or
physically accepted.

Vellum recognizes the virtual device packages `rmppure`, `aarch64`, and
`remarkable-os=3.27.3.0`. AppLoad's package constraint allows reMarkable OS
`>=3.26` and `<3.28`; it should not be carried onto another OS release without
running Vellum's compatibility check.

## Installation record

Vellum was installed from locally downloaded release artifacts rather than an
unreviewed remote shell pipeline. The following artifacts were verified before
being transferred over pinned USB SSH:

| Artifact | SHA-256 |
| --- | --- |
| Vellum `v0.3.1` bootstrap | `18a4b0123160a1b547fa9f396005ce8c9caf2330bf3ff6fa39bb2eb27891cca8` |
| Vellum aarch64 binary | `bf0e603d7c70a93e32b454fbe0c089851200702bc8cb4ec43559f27909d302fd` |
| Vellum apk-tools `v3.0.3` aarch64 | `dab5b2b615cae41fd90a99fc6bdca87d26d04c0755440bded6b4832547c09cf7` |
| Vellum package signing key | `2cf3d32486a5b231170586475221fc222887ccb8a3b9345b577a88d2908bc847` |

The bootstrap created `/home/root/.vellum`, generated a local package-signing
key, and configured the signed `https://packages.vellum.delivery` repository.
The temporary bootstrap directory was removed after installation.

The August 11 application follow-up used the signed Vellum registry at commit
`ad442c963c918a0e14e384963a52b62aa5e76495`. A fresh user-data backup was
created and checksum-verified first. Tablet DNS was temporarily unavailable,
so the exact `aarch64` packages were downloaded on the host from the official
Vellum repository, checked against the signed index sizes, hashed, transferred
over physical USB, and verified with Vellum's installed package-signing key.
No `--allow-untrusted` override was used. Exact versions and artifact hashes
are pinned in [`config/vellum-apps.json`](../config/vellum-apps.json).

Puzzles and NetSurf depend on the generic `launcher` capability introduced by
AppLoad package revision `0.5.3-r3`. That revision retains the same upstream
AppLoad `0.5.3` executable artifacts as `0.5.3-r1`; its relevant change is
package metadata. Installing it replaced the repository's reviewed launch
adapter with upstream AppLoad, so the pinned, checksum-matching adapter was
immediately restored before application testing. Reapply that adapter after
any future Vellum operation that replaces `appload.so`.

Before activation, Xovi's resource builder generated a 646,221-byte hashtable
for OS `3.27.3.0` containing 19,609 cached entries. AppLoad then loaded inside
the stock `xochitl` process through `LD_PRELOAD=/home/root/xovi/xovi.so`.

## Using AppLoad and KOReader

Open AppLoad from its entry in the stock interface, then select KOReader.

AppLoad supports one fullscreen foreground application at a time. To close a
fullscreen application, swipe from the center-top of the display toward the
center. Long-pressing an application icon requests windowed mode, but use
KOReader fullscreen unless its current Paper Pure behavior has been verified
in a window.

KOReader is stored under:

```text
/home/root/xovi/exthome/appload/koreader
```

Its AppLoad manifest uses the aarch64 QTFB shim with native input and an RGB565
framebuffer. KOReader's own OTA updater is disabled by the Vellum package;
update it through Vellum so package state remains coherent.

Two interactive launches were verified on the Paper Pure. Display updates,
touch input, application startup, and return to the stock interface worked.
Both runs ended with exit code `0` and `QProcess::NormalExit`, and no KOReader
process remained afterward.

## Puzzles, NetSurf, and reMarkdown

For a new owner or agent, the concise guarded installation path is
[`reviewed-apps.md`](reviewed-apps.md). It consumes the exact versions and
hashes in `config/vellum-apps.json`, runs a dry-run-compatible transaction,
backs up first, and verifies the core runtime after each change.

Open AppLoad and select the desired application. Puzzles and NetSurf are
external framebuffer applications; reMarkdown is an AppLoad-native QML
application.

- **Puzzles** rendered its game-selection grid correctly on Paper Pure. Game
  configuration and save data live under its AppLoad application directory.
- **NetSurf** rendered its bundled welcome page and browser controls. Treat it
  as a lightweight browser for documentation and simple sites; modern
  JavaScript-heavy applications are outside its intended capability. A live
  site was not tested during installation because the tablet reported no
  Wi-Fi/DNS connectivity.
- **reMarkdown** rendered its file selector and virtual keyboard. It stores
  ordinary Markdown files under `/home/root/reMarkdown`. The controlled close
  test ended with exit code `0`, `QProcess::NormalExit`, and no `xochitl`
  restart. Upstream still documents a rare close-time tablet crash, so retain
  a current backup and report any recurrence rather than assuming this single
  successful test disproves the warning.

None of these applications installs a background service. Leaving the app
returns the tablet to AppLoad or the stock UI.

## PaperTerm

PaperTerm is installed as a separate AppLoad application. It uses the tablet's
existing Dropbear client and prefers the installed Tailscale SSH wrapper for
tailnet targets. It is not remotely launchable and remote input is blocked
while it is foregrounded. Explicit authenticated screenshots are supported
for diagnostics and should be treated as sensitive terminal output.
Configuration and lifecycle instructions live in [paperterm.md](paperterm.md).

## Inkling

Inkling is installed on the tested tablet. It sends a changed page after five
seconds of writing inactivity and shows only the newest text response. Its
OpenAI conversation, 128,000-token app context budget, compaction/status
controls, credential boundary, prompt, accepted deployment,
rollback, and purge behavior are documented in [inkling.md](inkling.md).

## Health check

From WSL, run:

```bash
scripts/status.sh
```

The expected `xochitl-mode` is `xovi-appload`. The root filesystem should be
mounted read-only, and `xochitl` should be active.

The reviewed stock-interface package profile and its `fzf` manager are
documented in [stock-ui.md](stock-ui.md). Optional owner-approved startup of
Xovi after reboot is documented separately in
[xovi-autostart.md](xovi-autostart.md); all other restart and recovery work
remains restricted to physical USB.

## Temporarily return to the stock UI

Disable Xovi/AppLoad without uninstalling packages:

```bash
ssh remarkable-usb /home/root/xovi/stock
```

Wait at least 15 seconds and confirm the stock UI is responsive before another
mode change.

Re-enable it:

```bash
scripts/restart-appload-runtime.sh --host remarkable-usb
```

These scripts restart `xochitl`. Save or close active documents first. Do not
run `stock` and `start` back-to-back: rapid restarts can trip systemd's
`start-limit-hit` protection and cause the tablet to reboot into safe stock
mode. If that happens, let the reboot finish, connect physical USB, then run:

```bash
scripts/recover-appload-runtime.sh
```

The helpers schedule the restart outside the SSH session and do not report
success until a new Xovi-injected `xochitl` process, AppLoad broker, installed
applications, and read-only root filesystem are verified. Never invoke
`/home/root/xovi/start` directly from an SSH deployment or maintenance script.

## Updates

Before a reMarkable OS update:

```bash
ssh remarkable '/home/root/.vellum/bin/vellum check-os <new-version>'
```

If any package is incompatible, remain on the current OS or return to stock
mode and wait for compatible packages. After an OS update, follow current
Vellum guidance; package re-enablement and a new Qt resource hashtable may be
required.

Update the package index and installed packages with:

```bash
ssh remarkable '/home/root/.vellum/bin/vellum update && /home/root/.vellum/bin/vellum upgrade'
```

Do not update KOReader through its internal updater.

Before accepting an application or AppLoad update, compare it with the pinned
versions in `config/vellum-apps.json`, take a fresh backup, and recheck Paper
Pure and OS compatibility. If AppLoad changes, rebuild and reinstall the
reviewed launch adapter before relying on remote launch verification.

## Removal and rollback

Remove KOReader while keeping AppLoad:

```bash
ssh remarkable '/home/root/.vellum/bin/vellum del koreader'
```

Refresh AppLoad afterward by restarting Xovi:

```bash
scripts/restart-appload-runtime.sh --host remarkable-usb
```

Remove one of the additional applications while retaining its ordinary
runtime data where the package supports that distinction:

```bash
ssh remarkable-usb '/home/root/.vellum/bin/vellum del puzzles'
ssh remarkable-usb '/home/root/.vellum/bin/vellum del netsurf'
ssh remarkable-usb '/home/root/.vellum/bin/vellum del remarkdown'
scripts/restart-appload-runtime.sh --host remarkable-usb
```

Review Vellum's proposed dependency changes before confirming removal. Use
`purge` only when the owner also wants package-managed runtime data removed.
The Markdown documents under `/home/root/reMarkdown` are user data and should
be backed up and handled explicitly rather than assumed to be disposable.

If an application prevents a normal return to AppLoad, connect through
physical USB, terminate only that verified application process, and run:

```bash
scripts/verify-appload-runtime.sh --host remarkable-usb
```

If the invariant fails, use `scripts/recover-appload-runtime.sh` before making
another package change.

Before removing AppLoad or Vellum, return to the stock UI:

```bash
ssh remarkable /home/root/xovi/stock
```

Then use Vellum's package removal or complete self-uninstall command. Review
the proposed dependency removals before confirming them. A complete Vellum
uninstall, including managed packages, is:

```bash
ssh remarkable '/home/root/.vellum/bin/vellum self uninstall --all'
```

Do not use the tablet's built-in factory reset as an application uninstaller.
Use the prepared [recovery procedure](recovery.md) only if normal rollback is
not possible.

## Upstream references

- [Vellum CLI](https://github.com/vellum-dev/vellum-cli)
- [Vellum package registry](https://github.com/vellum-dev/vellum)
- [Xovi](https://github.com/asivery/xovi)
- [AppLoad](https://github.com/asivery/rm-appload)
- [KOReader](https://github.com/koreader/koreader)
- [Puzzles](https://github.com/rmkit-dev/remarkable_puzzles)
- [NetSurf for reMarkable](https://github.com/MaicroNotHard/netsurf-reMarkable)
- [reMarkdown](https://github.com/esclee/reMarkdown)

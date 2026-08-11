# Guarded Xovi startup

Paper Pure normally returns to stock `xochitl` after a reboot because Xovi's
service drop-ins are tmpfs mounts. This repository can deliberately install one
persistent systemd entry that recreates and verifies Xovi/AppLoad after boot.

This is an explicit exception to the usual USB-only Xovi restart boundary. It
is appropriate only after the owner requests persistence, a current backup is
verified, and the official recovery route is ready.

## Safety design

The reviewed activation source lives under encrypted `/home`:

```text
/home/root/.local/share/remarkable-xovi-autostart/
```

The small persistent unit is:

```text
/etc/systemd/system/remarkable-xovi-autostart.service
```

At boot it:

1. requires the exact approved Paper Pure OS;
2. leaves an already-healthy Xovi runtime alone;
3. refuses to act unless stock `xochitl` is active;
4. starts Xovi once;
5. waits for Xovi injection, the message broker, AppLoad, the three repository
   applications, and a read-only root filesystem; and
6. returns to stock `xochitl` if that invariant does not become healthy.

The unit is `oneshot`, has a bounded timeout, and is not configured to restart
on failure. It therefore cannot create an automatic Xovi restart loop. It does
not open a port, weaken authentication, or interact with the tablet passcode.

The complete path was verified on August 11, 2026: a Paper Pure rebooted,
mounted encrypted `/home`, started the unit, activated Xovi/AppLoad, passed the
local guard, and then passed the independent USB runtime and application smoke
tests. The explicit `home.mount` dependency is required; without it systemd can
evaluate the source-file condition before encrypted home storage is available.

## Install and verify

Installation requires physical USB and a fresh checksum-verified backup:

```bash
scripts/remarkable autostart install --dry-run
scripts/remarkable autostart install
scripts/remarkable autostart status
```

The installer keeps the reviewed source in `/home`, deliberately unmounts the
volatile `/etc` overlay through Vellum's `mount-utils`, installs and enables the
unit in persistent `/etc`, restores `/` read-only, and verifies the running
Xovi/AppLoad invariant.

The conclusive test is a supervised reboot followed by:

```bash
scripts/verify-appload-runtime.sh --host remarkable-usb
scripts/device-smoke-test.sh --host remarkable-usb
```

## Disable, re-enable, and uninstall

Disabling affects future boots and leaves the current UI running:

```bash
scripts/remarkable autostart disable
scripts/remarkable autostart enable
```

Complete removal also leaves the current UI running:

```bash
scripts/remarkable autostart uninstall
```

Both paths restore the root filesystem to read-only before reporting success.

## OS updates and recovery

An unapproved OS version is a stock-mode fail-closed condition. The source in
`/home` remains inert, and a replacement root image may remove the persistent
unit entirely. Re-review Xovi, AppLoad, QMD packages, and the new OS before
reinstalling or updating the approved version record.

If boot completes but the UI is stock, connect physical USB and inspect:

```bash
scripts/remarkable autostart status
journalctl -u remarkable-xovi-autostart.service --no-pager
```

Do not paste unfiltered `xochitl` journal output into chat because it may
contain cloud credentials. If stock `xochitl` is not usable, follow
[`recovery.md`](recovery.md); the persistent unit never modifies the boot
partitions, partition table, kernel, or recovery components.

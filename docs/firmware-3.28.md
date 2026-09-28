# Paper Pure 3.28 migration

Owner-requested migration on September 28, 2026, from the retained custom
3.27 stack to the already-installed OS **3.28.0.172**. No firmware was flashed
and no boot slot was switched. Documents and custom application state were
checksum-verified outside this repository before changing the stack.

## Reviewed components

- AppLoad `0.6.0-r0`, upstream commit
  `7ec0830c97570bf5c607f3f458ea78edfa03e5a3`.
- Xovi remains `0.3.3-r2`; extensions, Qt resource rebuilder, message broker,
  and framebuffer spy updated to `19.0.0-r4`.
- Stock patches: dock-buttons `1.1.0-r0`, fix-battery-indicator `1.0.2-r0`,
  ghostbuster `1.0.0-r4`, nav-history `1.2.0-r0`,
  quicksettings-screenshot `2.0.0-r6`, sort-templates-recent `1.0.0-r1`,
  touch-lock `1.0.3-r0`.
- All downloaded APKs and the index passed verification against the installed
  Vellum signing key. Packages were inspected on the host before transfer.
- KOReader, Puzzles, NetSurf, reMarkdown and all repository app bundles were
  retained, not upgraded or replaced.

Battery percentage, Quick Settings timer, and force-KOReader-landscape had no
compatible package and were removed without purging user data. Their QMD files
were preserved. `fix-appload-rotation` was also removed: its 3.28 package targets
an older AppLoad window structure and produced a `Cannot LOCATE states` error
with 0.6.0, which has its own rotation handling.

## Custom adapter

Build explicitly for the new launcher:

```bash
scripts/build-appload-control.sh --appload-version 0.6.0
scripts/install-appload-control.sh --dry-run
```

The existing SDK `tatsu-3.27.0.97` builds a working adapter for the tablet's
Qt 6.10.3. Patch `0008-v060-custom-integration.patch` preserves the SSH launch
inbox, stable application snapshots (including new width/rotation fields),
Inkling and text-navigation native types, custom-app swipe-hint suppression,
return to AppLoad, and Inkling's Arcade-only shelf entry. The default build
remains 0.5.3 for the older baseline; installation checks the recorded adapter
version against the exact device OS.

A fresh resource map contained 20,132 entries (664,689 bytes). Generation ran
with only qt-resource-rebuilder loaded, under a bounded independent service;
the stock UI was the failure fallback. Never reuse the 3.27 resource map.

## Maintenance and recovery

Vellum's old checksum pin on AppLoad prevented its broad upgrade command.
Installing the exact locally downloaded, signature-verified APKs together with
the locally signed OS virtual package resolved that without upgrading unrelated
apps. Vellum's OS state was then synchronized to the observed OS.

The active root slot is allowed to be either `mmcblk0p2` or `mmcblk0p3`; health
checks still require an ext4 **read-only** root. Guarded autostart was reinstalled
and enabled with an exact 3.28.0.172 approval, using the existing reviewed
persistent-unit procedure. A reboot acceptance test remains separate.

The 3.27-only manifests in `config/stock-ui.json` and `config/vellum-apps.json`
remain intentionally blocked on 3.28. Do not weaken their guards or restore
their old adapter automatically. A future Vellum AppLoad update overwrites the
custom adapter, so reapply the matching reviewed build before acceptance.

To disable the custom UI, schedule `/home/root/xovi/stock` through physical USB
and verify stock xochitl is active and `/` is read-only. Do not put the old
3.27 AppLoad binary or QMD set onto 3.28 as a software rollback. Retain the
pre-migration archive; firmware rollback is a separate explicit owner decision.

## Verification boundaries

The Xovi/AppLoad runtime invariant passed after the final restart. Arcade was
launched and visually checked; tapping Exit returned to the AppLoad menu,
with Inkling correctly absent from that shelf. PaperTerm's offline backend
self-test passed. The older aggregate
device smoke test reported release-marker mismatches for Chat and PaperTerm;
their bundles were not touched by this migration and the markers were not
rewritten to silence that check. Full Chat, terminal, external-app rotation,
and reboot acceptance testing is still needed.

Upstream: [AppLoad 0.6.0](https://github.com/asivery/rm-appload/releases/tag/v0.6.0),
[Vellum package constraints](https://github.com/vellum-dev/vellum/blob/main/packages/appload/VELBUILD).

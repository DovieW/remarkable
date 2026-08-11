# Reviewed stock-UI improvements

The repository curates a small set of Vellum-packaged QMD extensions that
improve the stock Paper Pure interface without replacing `xochitl`. The exact
package names and versions are pinned in
[`config/stock-ui.json`](../config/stock-ui.json) for Paper Pure OS `3.27.3.0`.

## Included set

The default profile enables:

- battery percentage and the sleeping-charge battery refresh fix;
- five-finger full-screen refresh and a Quick Settings screenshot button;
- AppLoad rotation and KOReader landscape fixes;
- home-dock shortcuts and visited-page Back/Forward navigation;
- recently used template sorting;
- a Quick Settings countdown timer and stopwatch; and
- a document toolbar control that locks touch while preserving pen input.

On August 11, 2026, all eleven exact package versions were installed together
on the repository's Paper Pure `3.27.3.0` baseline. The Xovi/AppLoad invariant
passed before and after activation, and the battery percentage and expanded
home dock were visually confirmed on the running stock interface.

These are firmware-sensitive stock-QML patches. Their presence in Vellum is
not permission to carry them to another OS release. Update the manifest only
after reviewing the new pinned package sources and testing the complete runtime
invariant on that release.

## Manage the profile

The interactive host menu uses `fzf` and shows only the reviewed allowlist:

```bash
scripts/remarkable ui menu
```

Non-interactive commands are available for agents and recovery:

```bash
scripts/remarkable ui list
scripts/remarkable ui apply-defaults --dry-run
scripts/remarkable ui apply-defaults
scripts/remarkable ui disable touch-lock
scripts/remarkable ui enable touch-lock
```

Vellum remains the package source of truth. The manager does not rename QMD
files behind Vellum's back. It requires physical USB, the exact device and OS,
a recent checksum-verified backup, exact package versions in the signed Vellum
index, and a healthy Xovi/AppLoad runtime before changing anything.

An enable or disable selection is one transaction. After Vellum commits the
package set, the manager checks the still-running invariant, restarts Xovi via
the reviewed USB helper, and verifies the newly loaded UI. A failed activation
triggers the inverse Vellum transaction and one recovery restart.

## Updates

Do not run an unbounded Vellum upgrade merely to update these patches. Review
the current Vellum `VELBUILD` files, compatibility constraints, pinned sources,
checksums, and upstream changes first. Then update `config/stock-ui.json`, test
one profile transaction over USB, and run the repository release checks.

The Vellum `xovi-settings-main` package is not used: its current dependency
constraint is `remarkable-os>=3.24 remarkable-os<3.25`, which excludes the
tested `3.27.3.0` device.

## Removal and recovery

Disable one package through the same manager so Vellum retains coherent
ownership. To return the whole profile to the prior state, disable the enabled
packages shown by `scripts/remarkable ui list`. If the modified UI fails to
load, connect physical USB and run:

```bash
scripts/recover-appload-runtime.sh
```

The recovery helper takes another backup, restores Xovi/AppLoad, and verifies
the installed application set. Use `/home/root/xovi/stock` only as the explicit
last fallback while connected over physical USB.

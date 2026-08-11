# Awesome reMarkable investigation and adoption record

This document records the August 11, 2026 review of the
[Awesome reMarkable catalog](https://github.com/reHackable/awesome-reMarkable),
the projects that were individually investigated, the decisions made with the
owner, and the changes subsequently implemented in this repository and on the
tested Paper Pure.

It is a point-in-time decision record, not a standing compatibility promise.
Recheck every upstream project and package before carrying a conclusion to a
new reMarkable OS release.

## Executive conclusion

Awesome reMarkable is useful as a discovery index, but it is not a curated
Paper Pure compatibility list. Most entries did not justify adoption because
they targeted earlier devices or firmware, duplicated capabilities already in
this repository, introduced a cloud or network surface without a requested
workflow, replaced a working part of the stack, or had insufficient current
maintenance and compatibility evidence.

The useful seam was smaller and more practical:

1. Vellum contained a set of narrowly scoped stock-UI patches with explicit
   support for the installed `3.27.3.0` image.
2. `xovi-tripletap` highlighted a real problem: Xovi and AppLoad were installed
   but did not return automatically after a reboot.
3. The owner preferred improving the stock notebook experience over replacing
   it, wanted all of the small UI improvements tried, and wanted Xovi/AppLoad
   to persist across reboots.

The result was eleven pinned Vellum packages, a guarded host-side package
selector, and an OS-pinned persistent Xovi startup service. The complete path
was verified on a real Paper Pure reboot. No authentication setting, user
document, boot partition, partition table, kernel, or recovery component was
changed.

## Sources and scope

The catalog was reviewed at this immutable snapshot:

- [Awesome reMarkable README at `79651b28b4240fb4a62d3542688d7ec0f7d94006`](https://github.com/reHackable/awesome-reMarkable/blob/79651b28b4240fb4a62d3542688d7ec0f7d94006/README.md)
- [Current Awesome reMarkable repository](https://github.com/reHackable/awesome-reMarkable)

Package decisions used the Vellum source tree at:

- [Vellum at `ad442c963c918a0e14e384963a52b62aa5e76495`](https://github.com/vellum-dev/vellum/tree/ad442c963c918a0e14e384963a52b62aa5e76495)
- [Current Vellum repository](https://github.com/vellum-dev/vellum)
- [Vellum package index](https://vellum.delivery)

Safety and recovery conclusions were checked against higher-trust sources:

- [official Paper Pure recovery mode](https://developer.remarkable.com/documentation/recovery-mode)
- [official Linux-host recovery tool](https://developer.remarkable.com/documentation/recovery-for-linux-host)
- [official software recovery support](https://support.remarkable.com/s/article/Software-recovery)
- [community backup procedure](https://remarkable.guide/guide/access/backup.html)

The Awesome snapshot contained approximately 196 project entries across 217
unique URLs, including 180 GitHub repository destinations. The point-in-time
GitHub metadata pass found 14 archived or disabled repositories and 85 with no
push in the preceding two years. Those counts describe the audit snapshot;
they will drift and should not be used as current project-health claims.

Vellum contained 160 package recipes. The device-aware registry query returned
84 packages whose metadata admitted the tested `3.27.3.0` baseline. That was a
much better starting point than assuming that inclusion in the awesome list
meant compatibility.

The full catalog link inventory remains in the pinned README above. Every link
that was individually evaluated or affected the decision is included in this
document; duplicating all 217 catalog URLs here would make this record harder
to audit and would create a stale second awesome list.

## Evaluation method

The review followed the repository trust order:

1. identify the live device, architecture, OS, and current runtime;
2. use Awesome reMarkable only to discover candidates;
3. inspect each candidate's own source, documentation, releases, installer,
   dependencies, compatibility ranges, and maintenance state;
4. compare it with the capabilities already owned by this repository;
5. reject any tablet write until a checksum-verified backup and recovery path
   were available; and
6. prefer additions that were reversible, OS-pinned, and testable through the
   complete Xovi/AppLoad runtime invariant.

The tested baseline was a Paper Pure identified as `imx93-tatsu`, architecture
`aarch64`, running reMarkable OS `3.27.3.0`. Vellum, Xovi, AppLoad, KOReader,
Paperboard, PaperTerm, and Chat were already installed. The root filesystem was
read-only, but the tablet was running stock `xochitl` rather than an injected
Xovi/AppLoad runtime after its previous boot.

A fresh file-level backup was copied to the standard private host backup area
and its SHA-256 manifest was verified before any package was installed.
Sensitive `xochitl.conf` was deliberately excluded.

## Why most catalog entries were not adopted

The breadth of the catalog is its strength for discovery and its weakness for
adoption. It spans multiple reMarkable generations and many different owner
goals.

| Catalog area | Finding | Decision |
| --- | --- | --- |
| Older launchers and UI stacks | [Oxide](https://oxide.eeems.codes), [Remux](https://rmkit.dev/apps/remux), and similar launchers solve a launcher problem already covered by AppLoad. They would replace a working layer and enlarge the recovery surface. | Keep AppLoad. |
| Cloud, RSS, calendar, and publishing tools | Projects such as [AgentNews](https://github.com/eksubin/AgentNews-RemarkableRSSReader), [reMarkable Morning News](https://github.com/ktibr0/Remarkable_morning_news_2), [reMarkable RSS](https://github.com/eksubin/Remarkable-RSS-Feed), and [Todoist and Calendar Sync](https://github.com/usuallycwdillon/remarkable-calendar) may be useful for a specific workflow, but none addressed a current request. They also introduce accounts, cloud APIs, scheduled jobs, or new document flows. | Do not install speculatively. Revisit when there is a concrete workflow. |
| Screen streaming | [AppLoad-RMStream](https://github.com/asivery/appload-rmstream) exposes an HTTP streaming surface. [goMarkableStream](https://github.com/owulveryck/goMarkableStream) describes an older reMarkable 2/firmware baseline. Both overlap this repository's narrower SSH/Tailscale remote tooling. | Do not integrate. |
| OS and partition management | [rm-version-switcher](https://github.com/rmitchellscott/rm-version-switcher) may be useful for firmware testing, but switching installed OS images expands boot and partition risk without a present need. | Defer until there is an explicit version-testing goal and recovery plan. |
| Sync daemons | [Syncthing for AppLoad](https://github.com/paviro/Syncthing-for-reMarkable) was listed for Paper Pro and Paper Pro Move, not Paper Pure, and its installation path did not meet this repository's reviewed-artifact policy. | Reject for this baseline. |
| Cosmetic security changes | [`hide-dev-mode-icon`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/hide-dev-mode-icon/VELBUILD) only hides an important state indicator. [`unlock-methods-content`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/unlock-methods-content/VELBUILD) bypasses a subscription check. | Explicitly reject both. |

This explains the apparently surprising result that few of nearly two hundred
entries were compelling. The repository was already beyond the usual
bootstrap stage: it had a launcher, reader, private remote path, programmable
display, terminal, chat application, backup/recovery tooling, and agent-facing
CLI/MCP surfaces. The remaining useful opportunities were incremental stock-UI
quality and lifecycle reliability, not another platform replacement.

### Interface-extension collections screened

The Awesome interface-customization section linked several broad collections:

- [FouzR/xovi-extensions](https://github.com/FouzR/xovi-extensions)
- [ingatellent/xovi-qmd-extensions](https://github.com/ingatellent/xovi-qmd-extensions)
- [NohamR/xovi-qmd-extensions](https://github.com/NohamR/xovi-qmd-extensions)
- [rmitchellscott/xovi-qmd-extensions](https://github.com/rmitchellscott/xovi-qmd-extensions)
- [StarNumber12046/xovi-qmd-extensions](https://github.com/StarNumber12046/xovi-qmd-extensions)

The investigation did not treat every loose QML file in those repositories as
installable merely because it existed. Vellum's reviewed recipe and firmware
metadata was the compatibility boundary. The selected packages ultimately
came from the ingatellent, NohamR, rmitchellscott, and
[alefaraci/xovi-qmd-extensions](https://github.com/alefaraci/xovi-qmd-extensions)
collections through Vellum. No package from the FouzR or StarNumber12046
collections was needed for the agreed profile.

## Candidates that were worth deeper consideration

### Vellum and reManager

[Vellum](https://github.com/vellum-dev/vellum) was the most useful discovery.
Its recipes provide exact package versions, dependencies, checksums, and
firmware bounds. It was already installed on the tablet, so retaining it as the
package source of truth avoided inventing another package state model.

[reManager](https://github.com/rmitchellscott/reManager) is a polished desktop
front end for Vellum with package management, backup, document, template, and
maintenance features. It was considered a reasonable optional companion, but
not a replacement for this repository's audited scripts. Its broader
maintenance and OS controls exceed the scope needed for a small UI selector,
while the repository must continue to enforce its own USB, backup, identity,
OS, and runtime checks.

Decision: use Vellum directly and build a narrow allowlisted wrapper. Do not
adopt reManager as the deployment authority.

### Xovi triple-press startup

[xovi-tripletap](https://github.com/rmitchellscott/xovi-tripletap) was the most
important conceptual lead. It monitors the power button and can start or toggle
Xovi after a triple press. It demonstrated that there was a community need for
recovering Xovi after stock startup and included Paper Pro filesystem handling.

It was not installed unchanged because its default action directly runs
`/home/root/xovi/start`, it can restart an already-running Xovi instance, and
its documented installer creates and starts a persistent service without this
repository's complete post-start invariant or automatic stock rollback. Its
remote shell-pipeline installation example was also incompatible with the
repository's artifact-review policy.

Decision: solve the underlying persistence problem, but implement a separate
guarded service rather than adopting the power-button watcher.

### Document tree and AI access

[rmtree](https://github.com/rmitchellscott/rmtree) provides a useful Unix-style
view of the reMarkable document hierarchy. It could make host tooling easier,
but document titles are private and must not enter logs or Git history. The
repository did not yet have a concrete operation that required it.

[remarkable-mcp](https://github.com/SamMorrowDrums/remarkable-mcp) is genuinely
complementary: this repository's MCP surface can send cards to Paperboard,
whereas remarkable-mcp can read and render the notebook library over cloud,
USB web, or SSH. Its upstream documentation also exposes write tools by
default in several modes and offers OCR through client sampling, Google Vision,
or Tesseract. The related
[project write-up](https://sam-morrow.com/blog/building-an-mcp-server-for-remarkable)
provides architectural context.

[rm-brain](https://github.com/gabrielanhaia/remarkable-brain) is an opt-in
searchable notebook index. It reads a selected cloud folder, renders pages
locally, sends individual page images to the Anthropic API for extraction, and
stores the resulting index locally for MCP search.

Decision: these remain potentially valuable, but neither was installed.
Reading or indexing personal notebooks requires a separate privacy decision,
an explicit document scope, and read-only defaults. They are workflow choices,
not generic tablet enhancements.

### More powerful document patches

Five Vellum packages offered substantial stock-document functionality:

| Package | Capability | Why deferred |
| --- | --- | --- |
| [`bettertoc`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/bettertoc/VELBUILD) | Add, edit, and remove table-of-contents entries. | Alters document behavior and conflicts with other patch families; deserves a focused document trial. |
| [`link-from-selection`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/link-from-selection/VELBUILD) | Create page or cross-document links from a lasso selection. | Valuable, but more invasive than a passive UI convenience. |
| [`create-document-from-pages`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/create-document-from-pages/VELBUILD) | Create a document from selected pages. | Pulls in Librarian, `qt-command-executor`, and `rm-pdfium`. |
| [`filter-annotated-pages`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/filter-annotated-pages/VELBUILD) | Show only annotated pages in Page Overview. | Adds Librarian and command-executor dependencies. |
| [`duplicate-annotated-pages`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/duplicate-annotated-pages/VELBUILD) | Duplicate only annotated pages. | Adds Librarian, command-executor, and PDFium dependencies. |

Decision: defer these until the owner wants one of the workflows enough to
justify a focused backup, test document, and rollback exercise.

## Stock-UI set selected for trial

The owner chose to try all of the small stock-UI improvements. The reviewed
profile pinned eleven exact Vellum packages, all constrained by their recipes
to a firmware range admitting `3.27.3.0`.

| Package and pinned recipe | Version | Result on the tested Paper Pure |
| --- | --- | --- |
| [`battery-percentage`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/battery-percentage/VELBUILD) ([upstream](https://github.com/NohamR/xovi-qmd-extensions)) | `1.0.0-r0` | Percentage rendered beside the battery icon. |
| [`fix-battery-indicator`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/fix-battery-indicator/VELBUILD) ([upstream](https://github.com/rmitchellscott/xovi-qmd-extensions)) | `1.0.1-r2` | Installed to refresh the battery state after sleeping/charging. |
| [`ghostbuster`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/ghostbuster/VELBUILD) ([upstream](https://github.com/rmitchellscott/xovi-qmd-extensions)) | `1.0.0-r3` | Added five-finger full-screen refresh. |
| [`quicksettings-screenshot`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/quicksettings-screenshot/VELBUILD) ([upstream](https://github.com/rmitchellscott/xovi-qmd-extensions)) | `2.0.0-r5` | Added the Quick Settings screenshot action. |
| [`fix-appload-rotation`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/fix-appload-rotation/VELBUILD) ([upstream](https://github.com/ingatellent/xovi-qmd-extensions)) | `1.0.1-r1` | Installed for the OS 3.27 AppLoad rotation issue. |
| [`force-koreader-landscape`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/force-koreader-landscape/VELBUILD) ([upstream](https://github.com/ingatellent/xovi-qmd-extensions)) | `1.0.2-r0` | Keeps KOReader aligned with the current aspect ratio. |
| [`dock-buttons`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/dock-buttons/VELBUILD) ([upstream](https://github.com/alefaraci/xovi-qmd-extensions)) | `1.0.0-r0` | My Files, Favorites, Tags, and Trash shortcuts rendered in the home dock. |
| [`nav-history`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/nav-history/VELBUILD) ([upstream](https://github.com/alefaraci/xovi-qmd-extensions)) | `1.1.0-r0` | Added Back/Forward navigation through visited pages. |
| [`sort-templates-recent`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/sort-templates-recent/VELBUILD) ([upstream](https://github.com/rmitchellscott/xovi-qmd-extensions)) | `1.0.0-r0` | Sorts the template selector by recent use. |
| [`quicksettings-timer`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/quicksettings-timer/VELBUILD) ([upstream](https://github.com/NohamR/xovi-qmd-extensions)) | `1.0.0-r0` | Added a countdown timer and stopwatch. |
| [`touch-lock`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/touch-lock/VELBUILD) ([upstream](https://github.com/rmitchellscott/xovi-qmd-extensions)) | `1.0.2-r3` | Added a document-toolbar touch lock while retaining pen input. |

The first six were initially considered the conservative core and the final
five the convenience tier. The owner elected to install both tiers together.

## On-tablet control versus a host menu

An on-tablet enable/disable surface was considered first. Vellum's
[`xovi-settings-main`](https://github.com/vellum-dev/vellum/blob/ad442c963c918a0e14e384963a52b62aa5e76495/packages/xovi-settings-main/VELBUILD)
recipe required `remarkable-os>=3.24` and `<3.25`, so it was incompatible with
the tested `3.27.3.0` image. It was not forced onto the tablet, and a new
settings application was not justified merely to toggle package files.

The implemented compromise is a small `fzf` menu on the trusted host:

```bash
scripts/remarkable ui menu
```

Non-interactive equivalents support automation and recovery:

```bash
scripts/remarkable ui list
scripts/remarkable ui apply-defaults --dry-run
scripts/remarkable ui disable touch-lock
scripts/remarkable ui enable touch-lock
```

The manager is implemented in [`scripts/manage-stock-ui.sh`](../scripts/manage-stock-ui.sh)
and the exact allowlist is [`config/stock-ui.json`](../config/stock-ui.json).
It does not rename or move QMD files behind Vellum's back. Every change
requires physical USB, the exact device and OS, a recent verified backup,
signed registry metadata containing the exact requested versions, a healthy
pre-change runtime, and a healthy post-restart invariant. A failed activation
triggers the inverse Vellum transaction.

See [stock UI management](stock-ui.md) for daily use and recovery.

## Persistent Xovi/AppLoad decision and implementation

The desired outcome from `xovi-tripletap` was persistence, not a new power
button gesture. The repository therefore added a separate guarded one-shot
service:

- reviewed activation source under encrypted `/home`;
- a small persistent systemd unit;
- an exact Paper Pure/OS `3.27.3.0` gate;
- no action when Xovi/AppLoad is already healthy;
- one bounded Xovi start only when stock `xochitl` is active;
- verification that `xochitl` is active and Xovi-injected, the message broker
  exists, AppLoad and the repository applications remain present, and `/` is
  read-only; and
- immediate return to stock `xochitl` if the invariant does not become healthy.

The first install attempt stopped safely because the tablet image did not
provide the host-assumed `install` utility. No service was installed; the
staging directory was removed, the script was changed to portable
`mkdir`/`cp`/`chmod` operations, and the runtime was rechecked.

The first reboot test also failed safely to stock mode. Systemd evaluated the
service's source-file condition before encrypted `/home` was mounted and
skipped the unit. Adding explicit `After=home.mount xochitl.service` and
`Requires=home.mount` ordering fixed that lifecycle error.

The second supervised reboot was conclusive: USB returned, `/home` mounted,
the unit started Xovi automatically, the local guard passed, and the host
independently confirmed Xovi/AppLoad, the three repository applications, and a
read-only root filesystem.

The source is in
[`deploy/tablet/xovi-autostart-activate.sh`](../deploy/tablet/xovi-autostart-activate.sh)
and
[`deploy/tablet/remarkable-xovi-autostart.service`](../deploy/tablet/remarkable-xovi-autostart.service).
Lifecycle commands are exposed through
[`scripts/manage-xovi-autostart.sh`](../scripts/manage-xovi-autostart.sh):

```bash
scripts/remarkable autostart status
scripts/remarkable autostart disable
scripts/remarkable autostart enable
scripts/remarkable autostart uninstall
```

See [guarded Xovi startup](xovi-autostart.md) for installation, OS-update, and
recovery details.

## Application follow-up

The owner subsequently clarified that the goal also included genuinely new
tablet applications, not only stock-interface improvements. The current
Vellum registry was screened again for packages that explicitly offered an
`aarch64` build and AppLoad integration. Three applications were selected:

| Application | Selected version | Decision and observed result |
| --- | --- | --- |
| [Puzzles](https://github.com/rmkit-dev/remarkable_puzzles) | `0.2.4-r4` | Installed from Vellum. Its Simon Tatham puzzle-selection grid rendered correctly on Paper Pure. |
| [NetSurf](https://github.com/MaicroNotHard/netsurf-reMarkable) | `0.5.0-r1` | Installed from Vellum. The local welcome page and browser controls rendered correctly. It is intended for simple or mostly static sites rather than modern JavaScript-heavy web applications. Live browsing was not tested because the tablet had no Wi-Fi/DNS connectivity during installation. |
| [reMarkdown](https://github.com/esclee/reMarkdown) | `0.1.0-r0` | Installed from Vellum. Its selector and virtual keyboard rendered, and a controlled close ended normally without restarting `xochitl`. Upstream's rare close-crash warning still applies. |

The packages were installed only after another checksum-verified backup. The
exact official Vellum artifacts were downloaded on the host because tablet
DNS was temporarily unavailable, matched against the signed registry sizes,
hashed, transferred over physical USB, and signature-verified by Vellum before
installation. [`config/vellum-apps.json`](../config/vellum-apps.json) pins the
registry commit, package versions, AppLoad identifiers, and artifact hashes.
No untrusted-package override was used.

Puzzles and NetSurf use Vellum's generic `launcher` dependency. Satisfying it
required AppLoad packaging revision `0.5.3-r3`; the upstream AppLoad `0.5.3`
binary artifacts themselves were unchanged. The package transaction did,
however, restore upstream `appload.so` over the repository's reviewed
root-only launch adapter. The launch test caught that regression, and the
checksum-matching adapter was restored before application verification.

Three older discoveries were considered but not installed:

- [Harmony](https://rmkit.dev/apps/harmony) remains an appealing procedural
  drawing and layered sketching application, but its documented build and
  installation route targets the older 32-bit rmkit/Toltec stack. It needs an
  `aarch64` AppLoad port and Paper Pure input/display testing.
- [ReBook](https://github.com/fsniper/ReBook) remains a useful potential
  Standard Ebooks storefront for KOReader. Its released frontend and backend
  are 32-bit ARM, it has no Vellum package, and it needs an AppLoad port. Its
  current Standard Ebooks search and download selectors still matched the live
  site during the investigation.
- [Keywriter](https://github.com/dps/remarkable-keywriter) was rejected because
  it requires the legacy stop-`xochitl` workflow and is functionally
  superseded by the AppLoad-native reMarkdown implementation.

Application use, update, removal, and recovery notes are recorded in
[custom software](custom-software.md).

## Other repository changes that followed from the audit

The investigation also exposed two local safety gaps:

- The effective `remarkable-usb` SSH configuration allowed `accept-new` host
  keys and interactive authentication. Critical repository USB callers now
  force strict known-host verification and key-only authentication. The
  owner's authentication settings on the tablet were not modified.
- A broad service-status excerpt can include credential-shaped data from the
  stock UI journal. Later checks were narrowed, no credential was stored or
  reused, and the recovery documentation explicitly warns against sharing
  unfiltered `xochitl` journal output.

The repository also gained [`scripts/verify-latest-backup.sh`](../scripts/verify-latest-backup.sh)
so package and lifecycle operations can enforce backup recency and checksum
verification consistently.

## Verification and final state

The UI packages and persistence work were implemented in
[`1a0fed4`](https://github.com/DovieW/remarkable-paper-impure/commit/1a0fed41b268be9d1cdef8f7ef1e13471c418796).

Evidence gathered before completion included:

- all eleven installed packages reported their exact reviewed versions;
- the Xovi/AppLoad invariant passed before and after the Vellum transaction;
- a temporary authenticated screenshot visually confirmed the battery
  percentage and expanded home dock, then was immediately deleted because it
  contained private notebook thumbnails;
- a real reboot proved persistent startup rather than merely proving that the
  unit file existed;
- the post-reboot application smoke test passed;
- the root filesystem was read-only at the final check;
- `scripts/host-check.sh`, TypeScript checks, tests, repository secret scan,
  shell validation, dry-run package operations, and dry-run autostart disable
  all passed; and
- the narrow commit was pushed to `main` with a clean synchronized worktree.

The application follow-up separately verified exact installed versions,
AppLoad manifests and executables, an application launch and authenticated
visual capture for each of the three additions, a normal reMarkdown close,
and the complete Xovi/AppLoad invariant after every tablet-changing step.

The supported outcome is deliberately narrow: stock `xochitl` remains the UI,
Vellum remains the package authority, AppLoad remains the launcher, and the
new service only restores the reviewed Xovi/AppLoad layer after boot. Puzzles,
NetSurf, and reMarkdown are installed AppLoad applications. Harmony and ReBook
remain porting ideas, not partially installed experiments.

## Reassessment triggers

Repeat this investigation before any of the following:

- a reMarkable OS update;
- a change to Xovi, AppLoad, Vellum, or the QMD patch framework;
- adoption of a document-reading MCP or AI indexing workflow;
- installation of one of the dependency-heavy document patches;
- replacement of AppLoad or the existing remote stack; or
- any boot, partition, or recovery-related experiment.

At that point, begin again with current official documentation and upstream
source. The awesome list should remain the discovery layer, never the
compatibility authority.

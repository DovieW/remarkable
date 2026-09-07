# Experience implementation

Accepted scope: keyboard and Chat polish, PaperTerm input/refresh, one bounded
Inkling optimization, then Paper Arcade with space conquest, Alchemy, and Outwit.
No new Reader, drawing, voice, multiplayer, or remote-input-hardening project.

## Release checklist

- [x] Verified current backup and recovery-tool readiness
- [x] Shared semantic keyboard and behavioral tests
- [x] Chat editor, per-session drafts, independent Stop, asynchronous transport
- [x] PaperTerm navigation, reconnect, and change-aware refresh
- [x] Bounded Inkling optimization, Undo, pause, and explicit submission
- [x] Konquest-derived offline game with native tests
- [x] Alchemy recipes, discovery, and independent AI requests
- [x] Outwit scenarios, validated actions, and save/resume
- [x] Dependency, image-fetch, event-replay, and lifecycle fixes
- [x] Physical USB deployment verification
- [ ] Owner acceptance of typing, pen feel, and game enjoyment

Automated, host-rendered, physical, and owner acceptance evidence are distinct.
Never infer that an application is enjoyable or physically responsive merely
because its build and tests pass. Existing personal Chat outbox entries must
not be replayed as a side effect of diagnostic UI tests.

## Engineering evidence (2026-09-06)

TypeScript checks/tests and host-only repository checks pass. Shared input,
Chat behavior, native draft/FIFO handling, PaperTerm, Inkling controls, and
Arcade native/UI tests pass. Native grapheme tests cover combining accents,
flags, and joined emoji. API parser tests cover malformed/incomplete/refused
responses without credentials or network. Arcade tests check deterministic
play, save round trips, recipe reachability/cache, scenario validators, and
turn bounds. Portrait and landscape render checks pass.

An independent clean rebuild produced byte-identical runtime and corresponding
source archives under build/releases/experience-acceptance. GPL notices and
source accompany Arcade. Shell syntax, ShellCheck error checks, repository
secret scanning, bootstrap dry run, and git diff whitespace checks pass.

The native InkSurface cache matches reference pixels with eraser, Undo, and
Clear. Its host dirty-paint CPU time dropped from about 46 ms to below 0.01 ms
on a 38,400-point synthetic page; this is NOT end-to-end pen latency evidence.
The shared native adapter and isolated Chat diagnostic were verified on USB.
Physical testing caught and fixed the stock keyboard overlaying our keyboard.

Relay/HA changes are implemented and tested locally, not yet rolled out to
server services. The HA rollout must configure durable HA_STATE_FILE first.
Live AI access, physical typing/repeat behavior, actual pen latency, game
balance, full gameplay, and owner enjoyment remain acceptance work.

During wrap-up, editing the installer while its old process was executing
caused an Inkling installation error. The error handler restored the prior
0.5.3 bundle and runtime health was verified before retry. Do not edit a script
while a deployment is executing it.

Installed app receipt: Chat 0.2.0, PaperTerm 0.2.0, Inkling 0.6.0, and newly
installed Paper Arcade 0.1.0. Each install passed checksum and USB runtime
verification with prior binaries retained. PaperTerm and Inkling installed
backend self-tests pass; Arcade's native fixture and actual home-screen launch
pass. The temporary Chat diagnostic was uninstalled with binaries recoverable.
Production Chat was never launched during this rollout.
The final native adapter suppresses AppLoad's overlapping Swipe hint for apps
with their own Exit controls; Arcade's unobstructed Exit was checked on tablet.

## Acceptance order

Acceptance fixes: AppLoad now reveals its launcher when an app closes; Arcade's
ARCADE button still returns to its own game menu. Alchemy favorites use drawn
stars rather than unsupported font glyphs. A requested desktop SSH profile was
added to the private owner configuration, preserving all existing profiles;
tablet-to-destination strict-key authentication passed.

Read-only OpenClaw diagnosis found a migration mismatch on 2026.9.2: current
configuration uses agents.entries, while the deployed PaperChat bridge reads
agents.list. Transcript data now lives in per-agent SQLite databases, while
the bridge imports entry.sessionFile JSONL. Database counts confirmed existing
conversations/transcript events are present. No gateway changes, transcript
migration, message replay, or bridge deployment was performed during diagnosis.

After owner approval, the PaperChat bridge migration was implemented, tested,
backed up, and deployed to OpenClaw 2026.9.2. Identity-based visible transcript
reads and current agent/delivery configuration restored five managed
conversations and 785 cached messages. Relay heartbeat and tablet screenshots
confirmed successful synchronization. No queued Chat actions were present at
deployment or replayed during verification. Seven bridge regression tests and
the workspace TypeScript checks/tests pass. Sending new messages remains a
separate acceptance test; no model request was used as a diagnostic.

1. Keyboard/editor: typing, held Backspace, punctuation, Shift/Ctrl/Alt, cursor,
   Unicode, selection, clipboard, draft retention, and conversation switching.
2. Chat with an explicitly chosen test conversation: Send, Stop, late replies,
   reconnect, and scrolled-up reading. Review the existing personal outbox
   before opening production Chat because launch may deliver queued messages.
3. Physically launch PaperTerm: session resize, navigation with keyboard hidden,
   physical input, reconnect, and refresh behavior during real output.
4. Inkling with AUTO OFF: pen feel, eraser, Undo, and explicit Send when intended.
5. Arcade: a conquest game, offline recipes, save/resume, then explicit paid
   AI discovery and Outwit turns. Tune balance and fun based on owner feedback.
# Chat scroll acceptance follow-up

Chat now keeps explicit follow-latest intent across keyboard/viewport changes
and message updates. Deliberate scrolling pauses following, model replacement
preserves a visible message anchor, and sending or LATEST resumes following.
The LATEST control is confined to the conversation viewport above the composer.
Twelve QML Chat checks, shared input/native tests, workspace check/test, and the
USB deployment invariant passed. On-device swipe with the keyboard open showed
LATEST in the correct location; tapping it returned to the final message and
hid the control. Send/reply-update regressions used isolated host fixtures, not
messages to live conversations. Diagnostic captures were moved to host Trash.

## Space Conquest clarity and variety follow-up

Paper Arcade 0.2.0 adds a quiet, responsive star map with textured planets,
drawn ownership badges, conditional fleet controls, route previews, exact ship
adjustments, and optional fleet/report panels. HOW TO PLAY holds the rules;
NEW GAME explicitly opens a cancellable setup screen. Frontier, Three Empires,
and Last Outpost can each use Relaxed/Standard/Hard rival production.

Engine tests exercise all nine combinations and deterministic save/resume;
legacy saves retain every pre-existing field. Nine QML checks pass, including
full-size portrait screenshots (the previous fixture clipped portrait images).
The native build, workspace check/test, verified USB backup/update, and tablet
runtime checks pass. The existing live save passed a read-only round trip and
remained byte-identical after deployment. Map/help were inspected on the tablet
in both orientations; scenario/difficulty selection and KEEP PLAYING were
checked without starting a new game. Full-game balance remains owner acceptance.

## Alchemy and Outwit polish follow-up

Paper Arcade 0.3.0 gives Alchemy editable ingredient slots, original drawn
element icons, a reusable discovery card, collection search/favorites/recents,
scroll retention, interactive discovered recipes, and optional goals/help.
Offline MIX and explicit paid AI discovery are separate actions.

Outwit has original scene vignettes, a short objective/resource header, optional
briefing and inspected-clue panels, editable action starters, scene status and
separate resume/restart controls. Dialogue and engine outcomes are separate.
Per-scene drafts survive exit and pending replies; only the exact accepted
revision clears. The non-virtualized conversation preserves reading position
and has a LATEST control above the keyboard. Draft acknowledgements do not
schedule full-screen e-ink refreshes.

Twenty QML checks pass in total, including both orientations, long lists and
conversation histories, keyboard resize, explicit AI opt-in, double sends, and
draft races. Native engine, response-parser, and isolated IPC tests pass; the
IPC suite verifies actual disk save/reopen, cancellation/failure, and corrupt-save
protection using a fake worker with no network or credential access. Workspace
check/test, shell syntax, diff checks, native build, and release packaging pass.

Verified USB backups and deployment completed on OS 3.27.3.0. On-device portrait
checks covered icons, individual ingredient replacement, recipe reuse, search
typing and clearing, action starters, scene status, the custom keyboard, and a
full close/reopen draft recovery. The unsent test draft was then cleared. No
live AI call, game move, or restart was made. Before/after component hashes match
for Conquest, Alchemy, all Outwit scenarios, AI settings, and current scene;
only the new empty draft metadata was added. The final save round-trips and
the installed runtime hashes and Xovi/AppLoad invariant pass. Physical landscape
and live AI conversation feel remain owner acceptance checks; landscape layout
and response handling were verified with host fixtures.

## Three character-driven Outwit scenes

Paper Arcade 0.4.0 adds The Other Voice (sci-fi), The Briar Oath (fantasy),
and The Last Broadcast (mystery). They are original, free-form conversations
with authored personalities and motives, optional briefings/openers, multiple
plausible solutions, and up to 24 exchanges. Their quiet UI omits puzzle clues
and resource counters. The six-scene picker adapts to portrait and landscape;
the three original puzzles and their saves remain unchanged.

AI interprets conversation and proposes bounded progress/endings; local code
validates the response and owns saved transitions. An early exact-quotation
check proved too brittle in live testing and was removed. Natural paraphrases
are not treated as invalid moves. Draft revision guards, stale-result checks,
save limits, and no automatic retry remain in place. The existing key was
explicitly approved for reuse; model and tier settings were not changed.

All native suites, isolated fake-worker IPC, and 22 QML checks pass, including
six-scene persistence, legacy preservation, invalid/late replies, all ending
types, and both orientations. Workspace check/test, shell syntax, diff checks,
the AArch64 build, and checksummed runtime/corresponding-source packaging pass.
The final live sample completed nine synthetic exchanges with three agreement
endings. Earlier samples made five additional requests while diagnosing the
quotation issue. No smoke run opened the user's save or advanced a real game.

USB backups were SHA256-verified before installation. Installed hashes and the
Xovi/AppLoad runtime invariant pass. Physical portrait checks covered the
six-card picker, all new openings/artwork, the briefing, keyboard, and Exit to
AppLoad. Conquest, Alchemy, settings, and every pre-existing Outwit scene/draft
match their pre-update hashes; new scenes remain at turn zero. Physical
landscape and broader dialogue/balance are still owner acceptance checks.

## Three offline games

Paper Arcade 0.5.0 adds Hollowkeep (grid dungeon/deck-building), Ironbound
(telegraphed mech defense), and Hearthlands (hex landscape building). All
gameplay choices are unlocked from the start. Each has an optional guide,
seed replay, and saved progress; Ironbound and Hearthlands also support undo.
The home screen remains six title-only cards. No new AI calls or keys are used.

Native/IPC regression suites, workspace check/test, AArch64 compilation, and
portrait/landscape host rendering pass. Automated play covered 15 complete
dungeon runs, 48 mech campaigns, and 480 tile placements. The new QML suite
passes 12 checks, including the move/undo action-selector regression found
during tablet testing. Existing save fields are preserved by the v1-to-v2
migration, with incompatible saves protected against overwrite.

The final bundle was installed over USB on the reviewed OS after a verified
backup. Installed hashes and the complete Xovi/AppLoad invariant pass. Physical
landscape checks covered all three launches, dungeon movement/card play, mech
movement/undo, and landscape setup. Deeper physical gameplay testing stopped
at the owner's request; physical portrait, game balance, and enjoyment remain
owner acceptance. New games contain short smoke-test runs; NEW GAME starts a
fresh run. Existing Conquest, Alchemy, and Outwit games were not played/reset.

## Three faithful classics and the nine-game home

Paper Arcade 0.6.0 adds offline Klondike Solitaire (Draw One or Draw Three),
144-tile Turtle Mahjong Solitaire, and solo Yahtzee using Hasbro C2406 scoring
and extra-Yahtzee rules. Original vector cards, dice, and tile artwork remain
legible on e-ink; a bundled, renamed OFL font subset supplies traditional tile
characters without relying on installed symbol fonts. All three save progress
and provide optional rules. Solitaire and Mahjong support undo and same-deal
restart; Yahtzee allows correction of the last score until the next roll.
There are no hints, automatic card moves, Mahjong rescues, or scoring previews.

The home screen is a quiet, title-only 3-by-3 grid in both orientations. AI
settings appear only inside Alchemy and Outwit. ARCADE returns to the game
picker; EXIT returns to AppLoad. No AI requests or credential changes were made.

Native rules, save-migration, and real-backend/fake-worker IPC checks pass,
along with all 46 QML checks, workspace check/test, shell syntax, diff checks,
the AArch64 build, and checksummed runtime/corresponding-source packaging.
Host renders were inspected in portrait and landscape. Focused rules tests
cover card legality and stock cycling, solvable Mahjong deals and blocking,
Yahtzee scoring and bonus priority, deterministic nonconstant randomness,
undo boundaries, corrupt-save rejection, and saved-state round trips.

USB installation on the reviewed OS followed SHA256-verified document and
application-state backups. Installed hashes and the full Xovi/AppLoad runtime
invariant pass. The brief physical portrait smoke pass verified all nine home
entries, Solitaire dealing/drawing/undo, traditional Mahjong glyphs and a legal
pair, Yahtzee rolling/holding/scoring/score undo, and EXIT to AppLoad. Reopening
restored the same dice and held state; all three classic save hashes matched
across relaunch. Every pre-existing game, scene, draft, and setting retained its
pre-update component hash, and the live save passed a read-only round trip.

The tablet was left at AppLoad with its sleep policy unchanged. The new games
contain only the short smoke-test starts; NEW DEAL or NEW GAME starts fresh.
Physical landscape play and longer-session enjoyment remain owner acceptance
checks; no extended tablet autoplay or balance testing was performed.

## Illustrated arcade home

Paper Arcade 0.6.1 replaces the oversized title-only cells with nine illustrated
game covers: original monochrome vector artwork, bold titles, rounded paper
cards, offset edges, and immediate pressed feedback. A full-height 3-by-3 shelf
uses both orientations without scrolling; artwork and titles stay grouped in
portrait. The home header retains only the app name and EXIT. No descriptions,
badges, new game mechanics, AI requests, or save-format changes were added.

All 47 QML checks pass, including both orientations, all nine launch targets,
cover/title bounds, and read-only behavior when saving is unavailable. Actual
host renders were inspected in both orientations. The AArch64 build and
checksummed runtime/corresponding-source packaging pass. A verified USB backup
preceded installation; installed hashes and the Xovi/AppLoad invariant pass.
The new home was inspected on the physical tablet in portrait and left open
for owner review. The entire saved-game file remained byte-for-byte unchanged.
Landscape was validated on the host, not physically in this pass. Sleep policy
was not changed, and no additional gameplay testing was needed for this UI-only
update.

## Quiet controls and card gestures

Paper Arcade 0.6.2 separates short input locks from disabled styling. Solitaire,
Mahjong, Yahtzee, Hollowkeep, Ironbound, and Hearthlands no longer dim their
footer/body buttons around each save acknowledgement; duplicate input remains
blocked. Alchemy's local controls use the same quiet lock. Local mixes,
favorites, and fleet-order edits no longer schedule a full-screen clear;
new games, completed turns, AI results, and errors retain the normal refresh.

Solitaire supports real pointer/touch dragging of cards and sequences, whole
column drop targets, valid-target borders, and safe cancellation of invalid or
stale drops. Double-tap prefers a foundation, then the first legal occupied
column, then an empty column for a King. It never performs a pointless whole
King-column rearrangement. All gestures use the existing validated move/undo
path. Unchanged tableau columns retain their delegates across stock draws.
Yahtzee's hold labels no longer shift its buttons; holding dice retains the
selected scoring category. Strategy-game End Turn buttons suppress the second
half of a double-tap, including when a save acknowledgement arrives immediately.

The focused pass completed 55 QML checks, the existing native classics suite,
and the real-backend/fake-worker IPC suite, including the quiet-update/error
boundary. Dragging, double-click sequences, pending-input blocking, stable
opacity, unchanged card delegates, and both orientations are covered. The
AArch64 build, packaging, installed hashes, and Xovi/AppLoad invariant pass.
Installation followed a SHA256-verified USB backup and did not change any save.

The short physical portrait check double-tapped the current waste Ace to its
foundation, undid it, dragged the same card to its foundation, then undid again.
Both gestures committed exactly one move. A canonical hash of every saved
field matched the pre-update state after excluding only Solitaire's incremented
revision counter; the deal, undo history, and every other game were restored.
No game was reset and no real AI request was made. Solitaire was left open,
with sleep policy unchanged. Physical landscape gestures, long-session e-ink
feel, and exhaustive gameplay were deliberately not tested in this bounded pass.

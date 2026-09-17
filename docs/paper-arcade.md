# Paper Arcade

## App shelf (0.9.0)

The shelf includes ten games and an Inkling shortcut, with nine tiles per
page and Previous/Next controls. Apps opened through Arcade are remembered in
most-recent-first order across restarts. Unopened apps retain their original
catalog order; previous releases did not record opening history. Returning from
an Arcade game starts on page one. Opens outside Arcade are not tracked.

Inkling uses AppLoad's existing launcher and its own unchanged canvas, history,
and settings. It is launched only after the recent-app order is saved. If it
is not installed, its tile is unavailable. No AI request is made by opening the
shortcut. Existing save files migrate with an empty recent-app list.

The reviewed AppLoad adapter hides Inkling's duplicate launcher tile while
Paper Arcade is installed. Inkling stays registered and launchable through
Arcade; disabling/removing Arcade restores its standalone AppLoad tile after
the normal runtime restart. Build/install the adapter with
`scripts/build-appload-control.sh` and `scripts/install-appload-control.sh`.
The installer backs up the adapter and restores it if runtime verification
fails; the existing AppLoad adapter rollback workflow also undoes this filter.
Check the filter with `node --test tests/appload-shelf.test.mjs` and verify
both the AppLoad shelf and Arcade-to-Inkling launch on the tablet.

Use the existing install/rollback workflow below. OS 3.28.0.172 remains
unapproved: the released AppLoad package excludes 3.28. The owner's tablet was
returned to its verified existing 3.27.3.0 slot before this release was installed.

An AppLoad Qt Quick application for Paper Pure OS 3.27.3.0. Space Conquest is
offline, with a seeded 10 by 10 board, twelve planets, two normal bots, editable
orders, arrival routes, turn reports, and saved games. Alchemy starts with four
elements and 87 authored recipes; known combinations work offline. An
uncharted mix offers a separately confirmed AI discovery unless AUTO AI is
explicitly enabled. Outwit has three
twelve-turn conversation puzzles and three free-form character conversations.
Version 0.5 adds Hollowkeep, Ironbound, and Hearthlands: three original,
entirely offline games. Version 0.6 adds Solitaire, Mahjong Solitaire, and solo
Yahtzee. The home screen is a 3×3 illustrated game shelf in both orientations,
with original monochrome vector covers and titles, without descriptive copy;
all games remain accessible through pagination. AI SETTINGS appears only in Alchemy and Outwit.
ARCADE returns to the catalog; EXIT returns to AppLoad.

## Tech Origins (0.9.0)

An entirely offline chronology game about Car, Airplane, Camera, Telephone,
Computer, Refrigerator, Electric light, and Printing press. Each story contains
four six-card chapters: 192 appearances of 165 distinct milestones. Every card
has a short definition, story-specific relevance, a deeper explanation, an
honest date or date range, and museum, university, patent, or institutional
sources available on request. Text and original vector illustrations are
bundled; there are no AI requests, network dependencies, or font-based icons.

Choose any story and chapter. One shuffled card anchors the timeline. Tap a
gap to place the next card; dragging is unnecessary. Incorrect placements
leave the state untouched and produce no notice, hint, penalty, or full-screen
refresh. Correct placements reveal the date and relevance, then wait for
CONTINUE. LEARN MORE and previously placed cards open the reading sheet.
Overlapping date intervals and same-year events accept either defensible order;
all pairs are checked, not just adjacent cards. The chronology is not presented
as proof of causation: explanations distinguish components, supporting crafts,
historical evidence, and alternative approaches.

Each story preserves its own unfinished chapter, including the explanation
phase. Replacing an unfinished chapter requires confirmation. Replay keeps
discoveries and completed chapters. LIBRARY contains that story's revealed
cards, and completing all four chapters adds a synthesis. All stories and
chapters are available immediately; there are no scores, timers, lives, streaks,
or unlock requirements. Portrait and landscape use the same tap-first flow.

Content lives in `src/paper-arcade/content/tech-origins/`. Run
`node scripts/build-tech-origins.mjs` to validate references, counts, date bounds,
and text budgets and generate the shared immutable JSON resource. Both the
native engine and QML use that resource; only small state IDs cross AppLoad IPC.
`scripts/test-arcade.sh` exercises all 32 chapters, silent rejection, duplicate
revision protection, save/resume, migration, replay, and both UI orientations.

September 17 validation: all 32 chapters completed through native commands;
64 QML checks passed, including every authored card's explanation layout in
both orientations. The real backend IPC test covers silent wrong placement,
correct reveal, and explanation-phase reopening. Workspace checks/tests and
the Paper Pure cross-build passed. USB installation preserved every preexisting
game field against the verified pre-update backup; live portrait navigation,
wrong placement, correct reveal, and reading were checked. Landscape was
render-tested locally, not physically rotated during this verification.

## Solitaire

Classic Klondike with a 52-card deck, seven tableau columns, and four suited
Ace-to-King foundations. Tableau sequences descend in alternating colors;
only Kings or King-led sequences enter empty columns. Foundation cards can
return to the tableau. Exposing a face-down card turns it over automatically.
Tap a source card/sequence and then a destination, or drag it onto the desired
column or foundation. Drops use the whole destination column, with a dark
border on the valid hovered target; invalid drops leave the cards in place.
Double-tap to place a card: foundation first, then a legal occupied column,
then an empty column for a King. The leftmost legal destination wins ties;
a whole King column is not automatically shuffled to another empty space.
Hearts/diamonds are outlined, spades/clubs filled. These gestures use ordinary
validated moves and remain undoable; there is no autoplay.

NEW DEAL offers Draw One (default) or Draw Three, with unlimited stock passes.
Only the top waste card is playable; partial draws and recycling preserve
the correct order. Ordinary shuffled deals are not guaranteed solvable.
RESTART DEAL reuses the deal and draw mode. UNDO restores up to 256 actions,
including drawing, recycling, and flips. No hints, timer, score, or auto-finish.

Short save acknowledgements block duplicate input without dimming/repainting
the game controls. This also applies to the other five offline games and
Alchemy's local mixes. Yahtzee keeps its dice-control layout fixed when held
labels appear and preserves the selected category when holding/releasing dice.
End Turn buttons ignore the second half of a double-tap.
Local mixes, favorites, and fleet-order edits use partial screen updates;
full clears remain for new games, completed turns, AI results, and errors.

## Mahjong Solitaire

The 144-tile Turtle uses traditional dots, bamboo, characters, winds, dragons,
flowers, and seasons. A tile is free only with no overlapping tile above and
an open left or right side; staggered/partly overlapping tiles count. Identical
ordinary tiles match; flowers match other flowers and seasons other seasons.
Select a free tile and its partner to remove them. Only selection is highlighted.

Each seeded deal is generated around a verified complete clearing order.
Choices can still lead to a dead end. There are no hints, automatic rescues,
reshuffles, timers, or available-pair counters. UNDO restores every removed pair;
RESTART DEAL restores the original arrangement. A blocked board keeps these
controls available. Rules are behind RULES, never recurring explainer text.
Traditional characters use a bundled licensed font subset, not system glyphs.

## Yahtzee

Solo score attack following Hasbro C2406: five dice, up to three rolls per
turn, thirteen categories, and the 35-point upper bonus at 63. Tap dice to
hold/release them. Select an empty category and press SCORE; the committed
value is computed locally, including zero. Empty categories stay blank with
no projected scores, recommended categories, or animation.

An additional five-of-a-kind with Yahtzee already filled must use its matching
upper box if empty, then Three/Four of a Kind if either is empty, then another
lower category (fixed-score full house/straights are allowed), and finally an
unmatched upper box for zero when only those remain. The extra 100-point bonus
requires 50 in the Yahtzee box; zero still invokes placement rules but earns
no bonus. Bonus application happens once on score commitment, never on a roll.
UNDO reverses the last score and associated bonus until the next roll; dice
rolls cannot be undone. Completing thirteen entries preserves the scorecard
and records the personal best. No opponents, online features, or extra modes.

## Hollowkeep

Explore three connected 9×9 dungeon floors and fight on the same grid with
cards. Vanguard, Ember, and Shade starter decks are available immediately.
Standard starts with 30 health; Relaxed starts with 40 and enemies have 75%
health, rounded up. The content includes 24 cards with upgraded variants,
eight relics, six regular enemy types, two floor guardians, and a final Warden.

Cleared-area movement is free. Encounters start with five cards, three energy,
and two movement points; relics can modify these. Select a card and a valid
target, inspect the preview, then PLAY. Enemy targets are hatched. END TURN
resolves burn, enemy actions and movement, then discards the hand and draws the
next one. Discard reshuffles when the draw pile empties; exhausted cards return
next encounter. Block lasts until the next player turn. Pushes interrupt the
target's next attack; collisions add damage. Sentinel armor absorbs two damage
unless the card pierces. Death ends the run; defeating the Warden wins it.

Rewards offer three cards or SKIP; the deck is bounded at 40 cards. Move beside
treasure, tents, shops, or stairs and choose USE. A tent heals 10 or upgrades
one card, once per floor. The second-floor shop sells cards for 20 gold, a relic
for 35, and card removal for 15 (minimum five cards). DECK & RELICS exposes the
deck, draw/discard/exhaust piles, and relic descriptions. Each floor's guardian
holds its stairs key. REPLAY SEED repeats the same initial setup.

## Ironbound

Defend three settlements with a three-mech squad on 6×6 boards. Six authored
terrain layouts and seeded waves provide variation. Each mission lasts five
turns; remaining enemies do not prevent victory. Settlement health carries
between missions: six on Standard, nine on Relaxed. Losing all mechs or all
settlement health ends the campaign. Complete all three missions to win.

Each mech moves up to three spaces once and fires once per turn, in either
order. Brawler deals two damage and pushes; Lancer deals two damage down a
straight line and pushes; Anchor deals one damage and pulls within four spaces.
Weapons stop at the first unit or settlement, including friendly targets.
Water destroys pushed units; collisions damage both sides. Attacks are
telegraphed with numbered order, hatched paths, and reinforcement markers.
END TURN resolves attacks, enemy repositioning, displayed spawns, and then
new intentions. An occupied spawn deals one damage and blocks reinforcement.

UNDO reverses up to six actions within the current player turn, even after
accidental friendly-fire defeat. Ending the turn clears undo. Between missions,
choose +1 damage, +1 range, or +2 maximum health for a mech. All three mechs are
repaired and redeployed at the next settlement.

## Hearthlands

Place 40 tiles on a 91-space hex board, choosing from three offered tiles and
six rotations. Forest, village, field, and water regions use original local
line art; matching edges connect terrain regions. Any empty neighboring space
is legal, including mismatched edges. Matching edges score two each; matching
all six adds twelve. Three distinct terrain objectives reward connected groups
with 20 plus five times the target size. New objectives exceed existing group
sizes so already completed regions cannot automatically farm points.

The placement preview shows score and objective changes. PLACE commits the
tile. UNDO restores the last placement, offers, objectives, and random state.
There is no timer or losing condition. At 40 placements the score is recorded
and the finished landscape stays viewable. Replaying a seed repeats the initial
tile stream; choices and objective completions affect later random draws.

## Offline game saves and rollback

Native engines own rules and accept revision-checked, namespaced commands;
duplicate or stale taps cannot apply an action twice. Success/error receipts
are explicit. Ordinary moves use quiet updates rather than a full-screen clear
after every action. Major transitions and manual REFRESH can clear ghosting.
UI selection and previews do not change a game. There are no new dependencies,
network requests, credential reads, permanent unlocks, or AI integrations.

The shared atomic save is version 4. Versions 1, 2, and 3 load transactionally with all
existing Conquest, Alchemy, Outwit, settings, and drafts retained and the three
newly added games unstarted; v2 also preserves Hollowkeep, Ironbound, and
Hearthlands, and v3 preserves the classics. Tech Origins starts empty for all
older saves. The next successful save writes v4. Invalid, oversized,
or unrecognized saves remain protected from overwrite. New game state includes
exact cards/tiles, RNG state, undo where applicable, and scores. Display-only
card metadata and previews are reconstructed, not stored. Classic-game undo
histories stay on disk rather than inflating AppLoad display packets. All
three classics retain exact decks/tiles/dice, held states, RNG, and undo where
applicable. Legacy random generators are unchanged.

Install/update/disable/uninstall still use `scripts/manage-tablet-app.sh`; see
[lifecycle](experience-lifecycle.md). Installation requires physical USB, the
reviewed OS/runtime, a closed Arcade app, and a verified backup including app
state. The helper preserves the prior bundle and verifies activation hashes
and the complete Xovi/AppLoad invariant. Uninstall does not delete saves.

**Rollback across 0.9:** older binaries reject v4. Preserve the current save
with a verified checksum before any rollback. A binary-only rollback does not
make v4 playable; reinstalling 0.9 resumes it. Restoring the paired pre-upgrade
v3 backup discards subsequent progress and needs the owner's explicit approval.
Never automatically downgrade the save. Disable, enable, and uninstall use the
same USB lifecycle helper and preserve progress.

**Rollback across 0.6:** the 0.5 binary rejects v3 rather than silently deleting
the classics. Before restoring an older save, close Arcade and preserve the
current v3 save outside the app with a verified checksum. Only restore the
verified pre-upgrade v2 copy when the owner chooses that rollback; retain both
copies. A binary-only rollback leaves v3 read-only. Reinstalling 0.6 resumes it.
Likewise, 0.4 cannot read v2 or v3; use its verified v1 backup if intentionally
downgrading that far. No save downgrade runs automatically.

## Space Conquest

The map contains twelve worlds, not just one. In Frontier, each faction starts
with one world; capturing planets expands your territory and production.
Dark worlds with circle badges are yours. Rivals use triangle/square badges;
neutral worlds have a dot. Planet textures and badges are drawn locally, with
no symbol-font dependency, animation, image download, or API call.

Choose your world and then a destination. The route preview shows travel time,
defending ships, production, and accuracy. Change the destination without
reselecting your origin; adjust ships by one or five, or choose HALF/ALL. The
picker shows how many stay home. Queue or clear the preview before End Turn.
FLEETS exposes queued-order cancellation and arrivals; TURN REPORT exposes
battle results. HOW TO PLAY contains the full rules and a first-move guide.
The map and controls stack in portrait. Errors and save warnings remain visible;
routine save notices, empty lists, and unrelated AI settings are not shown.

NEW GAME opens setup without changing the save. Only START NEW GAME replaces
Space Conquest; KEEP PLAYING returns without modifying it. Other games remain
unchanged. All starts contain twelve worlds and two rivals:

- Frontier: one 20-ship home per faction and nine neutral worlds.
- Three Empires: three 25-ship worlds per faction and three neutral worlds.
- Last Outpost: one 60-ship, +14-production player stronghold; each rival starts
  with two 20-ship worlds, leaving seven neutral worlds.

Relaxed/Standard/Hard multiply rival production by 75/100/125 percent, rounded
down per world. Player production and combat rules are unchanged. These are
starting scenarios, not scripted campaigns; each new game generates a new map.
The chosen scenario, difficulty, and random-generator state survive save/resume.
Existing saves default to Frontier/Standard without resetting planets, fleets,
orders, reports, or other games.

## Paper Alchemy

Version 0.8 keeps two editable ingredient slots, with a selected border but no
underline. RECIPES, GOALS and HOW TO PLAY live in the top bar, separated from
AI SETTINGS by a thin rule. The collection count appears only in GOALS.

ALL TYPES opens origin (All / Built-in / AI-created) and Favorites Only filters.
SORT offers Default (favorites first, recent activity within each group),
Recent (last used in a mix or created), and A–Z. Default is selected on launch.
Mix ingredients and results move to the front, including repeat recipes and
unsuccessful offline mixes. Selecting or favoriting an element does not count
as using it. Recency survives restarts; old saves recover available usage from
their mix history, with discovery order as the fallback.
Version 0.8.2 validates this optional saved recency index and keeps unknown
offline mixes reloadable without adding an invalid null no-result cache.
Filters and sorting are independent and compose with search. Scroll positions are
retained per filter/sort/search combination. Origin records how an element was
first discovered, not whether it is real or fictional. Existing AI recipes win
over newly authored recipes for the same pair, so an update cannot change a
player's discovered combination. Legacy origins are inferred from the AI cache;
new discoveries persist their provenance.

Hold an element or a filled slot for its one-sentence definition; new results
show theirs immediately. Authored definitions cover all built-in elements and
the early AI vocabulary (including the biology branch). Other legacy names
get a neutral fallback rather than invented factual claims. New AI replies must
include a bounded definition and an icon from a local allowlist. The expanded
original line-art library includes DNA, cells, planets, crystals, books, food,
animals, tools, weather, boats, music and fungi. No image generation, emoji
font, external asset download, or API call is needed for icon rendering or
legacy definitions. Recipes are game associations, not chemistry instructions.

The 87 reachable built-in recipes span nature, food, building, transport,
inventions and space. GOALS has 38 retroactive milestones: unique discoveries
(excluding the four starters), AI/built-in counts, specific discoveries, and
themed sets. It includes a biology set without making biology the only path.
There is no three-ingredient mode yet; that remains a separate possible unlock.

MIX checks the saved AI cache, then built-in recipes, then remembered no-results.
By default only an uncharted pair offers the explicitly paid DISCOVER WITH AI
action. AUTO AI is an opt-in setting: one MIX sends at most one paid request
for an uncharted pair. It never sends on selection, filtering, startup or a
snapshot, and does not automatically retry errors or cancellations. Turning it
off restores the separate confirmation button. Negative discoveries are cached
with their short reason, so repeating one is free; a later authored recipe can
supersede a cached negative. All cache/metadata additions are optional in v3
saves, with bounded validation and atomic persistence.

AI SETTINGS has VIEW PROMPT (the same instruction string used by the backend)
and LAST REQUEST (exact Alchemy instructions/input prepared this session, held
in memory only). Inputs contain the two ingredient names/definitions and the
discovered-name list to discourage synonyms. The prompt welcomes imaginative
connections, avoids gratuitous technical jargon, and permits no-result answers
when no satisfying connection exists, without random failures or quotas.

Use the shared USB install/update/rollback/disable/uninstall workflow below;
it backs up state and preserves prior binaries. Rolling back binaries preserves
discoveries, although older versions do not expose these controls or definitions.
Validate the old save read-only before deployment and verify both orientations,
origin/favorite/sort combinations, definitions, goals, prompt view, default High
reasoning, opt-in AI behavior and cached no-results. Native and IPC tests use a
fake AI worker; live synthetic smoke testing does not read or write player saves.

September 17 validation: native recipe reachability, metadata, legacy-save,
reasoning and no-result tests passed; the IPC suite exercised opt-in auto AI,
offline reuse and no-result persistence. All 58 QML checks passed. On Paper
Pure 3.27.3.0, the updated workbench, existing discovery icons, grouped goals,
and default High/Ask First settings were visually checked. One isolated paid
synthetic request passed the new structured-output schema without touching
player data. The USB deployment retained the previous binary and verified the
full Xovi/AppLoad runtime invariant.

## Outwit

Version 0.4 adds three original conversations alongside the original puzzles:

- **The Other Voice (sci-fi):** persuade Commander Mara Venn to preserve a
  transmission in her missing brother's voice without endangering her crew.
- **The Briar Oath (fantasy):** find a way for a disgraced knight to protect
  your village without abandoning the wounded dragon he guards.
- **The Last Broadcast (mystery):** convince a radio host to release a missing
  reporter's evidence without exposing the source.

These are text conversations with fictional characters, not voice calls. Each
character has a distinct voice, motives, uncertainty and boundaries, with several
plausible paths to agreement. No object commands or exact phrases are required.
The UI shows the person and goal, with optional BRIEFING/OPENERS/HOW TO PLAY;
it omits clue and resource controls. Openers only fill a draft. Conversations
can reach an agreement, end in parting ways, or remain unresolved after 24
exchanges. There is no real-time countdown. The six-card picker adapts to both
orientations and scrolls when needed; new conversations appear first.

For the original puzzles, each scene shows a drawn vignette, turns left,
and relevant resources. BRIEFING holds the starting facts; CLUES contains only
inspected discoveries from the conversation. Dialogue and locally authoritative
OUTCOME/CLUE FOUND cards are rendered separately, including old combined logs
without rewriting them. ACTION IDEAS fills an editable draft and never sends;
replacing an existing draft requires confirmation. Ideas only reference public
scene objects, not hidden answers or uninspected clues.

SCENES shows New/In progress/Solved/Finished status, with resume/view separate
from confirmed restart. Each scene saves its own draft after a short typing
pause, before switching, and on exit. Drafts can be edited while AI is pending;
only the exact accepted text/revision is cleared. Failure/cancellation keeps
the draft and does not consume a turn. Drafts of up to 16,384 characters are
retained, but a move must be 1–600 characters; larger pastes visibly ask to be
trimmed before they can be saved or sent. Unsent drafts never enter AI prompts.

The conversation follows the bottom when sending or already reading the latest
reply. Scrolling back disables following; LATEST sits inside the conversation,
above the editor and keyboard. All log rows (25 for puzzles, 49 for conversations) are laid out directly,
avoiding virtual-list height estimates and unrelated snapshot scroll jumps.

## Build and test

Run scripts/setup-paperboard-sdk.sh to prepare the pinned SDK, then
scripts/build-arcade.sh. Run scripts/test-arcade.sh for engine and offscreen UI
tests. Host tests require a C++17 compiler, pkg-config, Qt6 Core/Quick/Test,
libcurl development headers and the curl runtime. Debian-family packages are
qt6-base-dev, qt6-declarative-dev, qt6-declarative-dev-tools, libcurl4-openssl-dev,
and libjson-c-dev (the latter for Chat tests). Tests also accept locally staged
development headers under build/host-dev without requiring system installation.

After the tests build, pipe an existing private save directly into
build/arcade-qa/test-arcade --check-save for a read-only schema and exact-field
round-trip check. It prints only a verdict and never rewrites or displays the
save. UI tests cover portrait/landscape, help/setup cancellation, route preview,
ship bounds, queue/cancel, and visible save errors. Engine tests cover all nine
scenario/difficulty combinations, deterministic resume, and legacy saves.
The polish suite also covers ingredient replacement, explicit AI opt-in,
collection scroll/search, recipe reuse, durable scene drafts, double-send guards,
older reply/newer draft races, long conversations, keyboard resize, and both
orientations. The IPC suite runs the actual backend loop with a fake AI worker
and a temporary save, checking cancellation, failure, close/reopen persistence,
and refusal to overwrite corrupt saves. It makes no network requests and reads
no key. The `ARCADE_TESTING` directory override exists only in that host test
binary; the tablet build retains its fixed private save path.
Background draft acknowledgements do not trigger a full-screen e-ink refresh;
game results and visible errors retain the normal cleanup refresh.

The offline-game suite exercises 480 tile placements, 48 complete mech
campaigns, all 48 base/upgraded card variants, and 15 complete dungeon runs
through real game commands. It checks seeds, undo, rewards, shops, endings,
corrupt-save protection, revision guards, v1 migration, and legacy-game
isolation. IPC fixtures check save/reopen for all three games. Twelve additional
QML checks cover both orientations, controls, previews, and move/undo selection.
Automated playthroughs validate rules and completion, not human enjoyment.

The classics suite adds focused rule fixtures for stock cycling/partial draws,
sequence moves, flips, bounded undo, layered Turtle geometry, solvable deals,
dead ends, score categories/zeros, full scorecards, bonus placement, and
transactional round trips. Different-seed checks guard against constant random
output. IPC verifies quiet actions, stale-command rejection, held-dice/undo
restoration, migration, and close/reopen with all other games preserved.
Classic UI checks cover the nine-item catalog, both orientations, long card
columns, bundled glyph loading, tile selection, and blank uncommitted scores.
No additional long-running game-playing policy is required for the classics.

The additional story suite checks all six saves/drafts, three ending types,
role-separated history, bounded progress, duplicate/stale
responses, legacy save preservation, and all 24 exchanges surviving resume.
UI fixtures check every scene card and all three new scenes in both orientations.
The IPC fake worker also exercises new conversations without a network or key.

Optional **paid** live check on the tablet: run the installed Arcade backend
with `--story-smoke`. It sends at most nine authored synthetic exchanges using
the default Luna model and existing key, stops on failure, and has no automatic retries. It exits
before opening any save or AppLoad socket, so no personal gameplay is read or
changed. Output includes only the synthetic dialogue and sanitized verdicts.
This is a dialogue-quality sample, not proof that every path is balanced.

## AI and privacy

The native backend uses the existing owner-approved Inkling API key. It never
loads Inkling canvases, chat history, or documents. Each AI request contains
only Alchemy ingredient definitions/discovered names or the current Outwit game context. Requests use
the Responses API, strict structured output, store=false, bounded timeouts,
and no automatic retry. Failed/cancelled requests do not advance a turn.
Luna is the default model. Model, tier, and Low/Medium/High reasoning controls
are independent of Inkling. Reasoning defaults to High, including older saves
without that setting; this applies to Alchemy and Outwit. The output budget is
6,000 tokens to leave room for reasoning as well as the short structured reply.
API use incurs charges. No live AI request is needed for offline tests.

Player dialogue is supplied as user input, separate from authored instructions.
New conversations retain actual user/assistant roles for the selected scene
only. Their versioned prompts and strict schemas follow the official
[prompting](https://developers.openai.com/api/docs/guides/prompt-engineering)
and [Structured Outputs](https://developers.openai.com/api/docs/guides/structured-outputs)
guidance. Models and service tiers have not changed.

For natural conversations, AI judges whether an argument meaningfully changes
the character's position; this is not a deterministic semantic validator. The
engine validates the response schema, bounds progress to
one step, rejects identical-line progress farming, and gates agreements until
at least three exchanges and sufficient rapport. It displays the proposed
closing only when the ending is accepted, otherwise the nonfinal reply. Hidden
bookkeeping never appears as a score or recurring OUTCOME card. Prompt injection
resistance and believable behavior depend partly on the model; offline tests
cannot prove the quality of its judgment.

State lives in /home/root/.local/share/paper-arcade/state.json and is atomically
saved. Invalid saves are not silently overwritten. Back up a damaged save
before moving it aside to start fresh. Uninstall preserves saves and the shared
API key. See experience-lifecycle.md for install/rollback/recovery commands.

Use scripts/manage-tablet-app.sh install --app paper-arcade for the USB-only,
backed-up update; rollback, disable, enable, and uninstall use the same helper.
When rolling back from 0.2 to 0.1, preserve the latest save first: the old engine
does not understand difficulty and will apply Standard production. Restore the
verified pre-update save as well if exact old-version gameplay is required;
do not silently replace a newer game save.
Version 0.3 adds optional draft and result fields without resetting v1 saves.
Older binaries do not support durable drafts and may discard them on their next
save, so preserve the 0.3 save before rollback. Never restore a pre-update save
over newer progress without the owner's explicit approval.
Version 0.4 remains compatible with existing v1 saves and creates new scenes only
when selected. Once a new conversation or its draft is saved, 0.3 and earlier
will reject that expanded save rather than resume it. Preserve the 0.4 save
before rollback; restoring an older backup loses subsequent progress and needs
the owner's explicit approval. Uninstall still preserves all saves and the key.

## Licensing

Space Conquest adapts KDE Konquest v26.08.0 rules and bot behavior under GPL-2.0
or later. LICENSE and NOTICE.md identify upstream authors and changes. Alchemy
recipes, Outwit scenarios, UI, and icon are original. Release packaging includes
the runtime license and a corresponding-source archive with the build recipe.

## Acceptance

Check portrait and landscape, queued-order editing, complete games, save/resume,
all five Alchemy challenges, one paid discovery and its offline cache, and each
Outwit win/loss/restart. Confirm cancellation and failure preserve game state.
Fun, balance, and e-ink interaction quality remain owner acceptance criteria.

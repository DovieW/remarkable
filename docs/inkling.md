# Inkling

Inkling is a deliberately ephemeral conversation for the Paper Pure. The
owner writes or draws on one persistent page; after a configurable one-to-five
second pause (five seconds by default), the entire page is sent to OpenAI as
the next turn. Inkling shows one short
plain-text answer. There is no Send button and no transcript browser.

## Current status

Inkling `0.5.3` is installed on the tested Paper Pure running OS `3.27.3.0`.
Its aarch64 bundle, credential boundary, launch, native drawing, configurable
one-to-five-second auto-send, live GPT-5.6 response path, visible reply, exit,
and post-deployment runtime invariant were accepted over physical USB on
August 11, 2026.

The first live test found that Qt's `grabToImage` compositor-layer path can
crash `xochitl` on this image. Version `0.1.1` replaced it with backend-side
Cairo rendering from normalized strokes; the repeated live test completed
without a `xochitl` restart. Version `0.1.2` kept the explicit EXIT button clear
of AppLoad's top-right swipe hint. Version `0.1.3` stops every QML timer before
unload so a delayed idle callback cannot revive the AppLoad endpoint after
EXIT. Version `0.2.0` adds model-directed canvas clearing and quadrant vector
drawing, deliberate e-ink cleanup refreshes, and the simplified toolbar. The
`0.3.0` release adds live conversation status, manual and automatic
compaction, conversation-only clearing, an exact deployed-prompt viewer, and
an incremental ink renderer that avoids copying and repainting the whole page
for every stylus sample. The prompt now explicitly treats ordinary handwritten
text as the user's normal language. The diagnostic conversation and local test
page from the initial acceptance were deleted afterward. Later upgrades
preserve the owner's existing canvas, reply, and durable conversation.

Version `0.3.1` fixes a status crash found during physical testing. AppLoad
transports headers and bodies as separate packet records, and a zero-length
control body can be mistaken for a closed socket. All conversation controls now
send explicit nonempty payloads. The network worker also disables libcurl
signals and the AppLoad receive loop retries interrupted reads. A physical
STATUS-button test confirmed that the modal opens while Inkling remains loaded.

Version `0.4.3` pares the prompt down around interesting, non-generic
replies; adds persistent selectors for GPT-5.6 Luna, Terra, and Sol plus normal
or Fast/Priority routing; moves canvas persistence off the pen-up path; uses
the ultra-fast display method while a stroke is active; and accepts only the
native pen mouse-event source so finger touches and palms cannot create strokes. A
canceled stylus grab now completes its partial stroke and arms the five-second
timer instead of silently losing the submission. A temporary physical probe
confirmed that this firmware reports pen contacts as native source `0` and
touch contacts as system-synthesized source `2`; the probe was removed before
the final build. Earlier `0.4.0` and `0.4.1` pointer-handler candidates did not
receive this firmware's forwarded pen events and were replaced during the same
physical acceptance session.

The final physical test confirmed working pen input, automatic submission, and
an improvement over the earlier Canvas behavior. Palm contacts used the
filtered synthesized source during the probe. Ink latency nevertheless remains
visibly behind the stock notebook. `UFast` improves the e-ink update mode but
does not remove QML `Canvas`, JavaScript point handling, scene-graph scheduling,
or texture updates. Approaching stock latency will require a native renderer;
the safest next experiment is a small C++ `QQuickItem` scene-graph ink surface.
A direct QTFB/framebuffer frontend is a larger fallback if that remains too
slow. Exact parity with the stock proprietary ink pipeline is not assumed.

Version `0.5.1` tested a custom `QSGGeometryNode` scene-graph renderer. It
launched and accepted input on the Paper Pure, but no ink reached the visible
framebuffer. The reviewed adapter was rolled back immediately, restoring the
Canvas fallback without removing the application or its state.

Version `0.5.2` replaced that failed assumption with the pattern used by
AppLoad's QTFB controller: a persistent native `QQuickPaintedItem` raster
surface with bounded dirty-region updates. Its first physical test made ink
much faster and fully visible, but declaring a partially updated painted
texture opaque exposed the retained AppLoad menu between dirty rectangles. A
redundant full-canvas repaint at pen-up then filled the page a moment later.

Version `0.5.3` composites that surface over Inkling's opaque white page and
keeps a completed stroke in place while transferring it into persistent state,
without a redundant full-canvas repaint. Stylus sampling and painting remain
in C++, and completed strokes cross into QML only at pen-up. The native item
rejects synthesized mouse events and does not accept touch events. Existing
normalized stroke persistence, submission, model tools, and the 256/1,000
state bounds are unchanged. The matching reviewed AppLoad adapter registers
the native QML type; Inkling loads it dynamically and keeps the Canvas/input
path as a launch-safe fallback. STATUS reports which renderer is active. The
release also includes persistent `1` through `5` second send-delay buttons;
older saved state defaults to five seconds.
The final framebuffer capture showed no AppLoad-menu bleed-through, and the
owner accepted the substantially improved physical ink response. Exact parity
with the stock proprietary ink pipeline is still not claimed.

## Interaction design

- The page fills the space between a compact toolbar and the answer panel.
- Pen and eraser are explicit controls. Clear acts immediately without a
  confirmation step.
- Releasing the pen starts the selected one-to-five-second timer. Another
  stroke restarts it.
- Inkling requests a full e-ink cleanup when a page is submitted, cleared,
  restored, rearranged, or answered, plus every seven completed strokes.
- Blank, unchanged, already-submitted, and currently-busy pages are not sent.
- The full visible page is captured, so retained marks remain part of the next
  turn. Stroke coordinates are normalized so portrait/landscape changes keep
  their placement.
- Only the newest AI response is displayed. It defaults to the bottom and can
  move to the right with the top-toolbar `SIDEBAR` control; that preference
  persists.
- A deliberate Clear affects the page, not the displayed response or OpenAI
  conversation. There is intentionally no transcript, Send button, or Undo.
- `STATUS` shows the model, exact current context use, app context limit,
  selected and last fulfilled service tiers, compaction count, and completed
  turn count. The modal also changes the model, requested service tier, and
  one-to-five-second send delay; all three choices persist across app and
  tablet restarts.
- `COMPACT` immediately compacts the durable conversation. `CLEAR CHAT`
  deletes it and starts fresh without clearing the canvas. `PROMPT` shows the
  exact prompt loaded by the backend; none of these operations has a
  confirmation dialog.
- Canvas strokes, layout, submission revision, latest reply, and conversation
  identifier survive an ordinary app close or tablet restart.

The upstream AppLoad fullscreen wrapper normally overlays a `<Swipe>` button at
the top-right to reveal its hidden window bar. The reviewed AppLoad adapter
hides that hint for Inkling only because Inkling has its own EXIT control; the
normal top-edge swipe remains available and other AppLoad apps are unchanged.

The initial release limits one page to 256 strokes and 1,000 sampled points per
stroke. This bounds local state below the backend's 16 MiB message ceiling. A
full page asks the owner to clear it rather than silently dropping old marks.

## OpenAI behavior

The backend makes direct HTTPS requests to the OpenAI API. The status modal
selects one of these strictly allowed request profiles:

```text
model: gpt-5.6-luna | gpt-5.6-terra | gpt-5.6-sol
reasoning.effort: low
service_tier: auto (NORMAL) | fast (FAST / PRIORITY)
image detail: original
max output tokens: 320
```

The API may report the fulfilled service tier as `priority`; Inkling records
that non-secret value locally for diagnostics. The model and request contract
are based on the official [GPT-5.6 Luna model
reference](https://developers.openai.com/api/docs/models/gpt-5.6-luna), [Fast
mode guide](https://developers.openai.com/api/docs/guides/fast-mode), and
[conversation-state guide](https://developers.openai.com/api/docs/guides/conversation-state).

Inkling creates one durable OpenAI Conversation and supplies its identifier on
every Responses API request. Each user turn contains the complete current page
as an original-detail PNG. The system instructions are the reviewed,
version-controlled [`src/inkling/prompt.txt`](../src/inkling/prompt.txt).

The reduced prompt asks for specific, curious, witty, surprising, or gently
provocative plain-text replies and explicitly rejects generic encouragement,
canned friendliness, therapy-speak, summaries, and empty follow-up questions.
It permits `hmm`, `...`, or genuine silence. Exact model output
`<SILENCE>` becomes an empty answer panel; the token itself is never shown.
It also states directly that ordinary handwritten words and sentences are the
user's normal language and should be answered for their meaning.

Inkling deliberately exposes a 128,000-token standard context budget rather
than the model's million-token maximum. The backend asks the Responses API to
compact automatically at 120,000 tokens. The status modal gets the current
durable Conversation's exact input-token count from `/responses/input_tokens`.
It also pages through that Conversation's stored items to reconstruct all user
turns and compaction items, including those created before this app version.
Its `COMPACT` action sends a `compaction_trigger` through `/responses`, which
stores the returned compaction item in that same Conversation so later turns
continue from it. `CLEAR CHAT` confirms server-side deletion before removing
the local identifier; it clears the newest reply but preserves page strokes.
See the official [compaction guide](https://developers.openai.com/api/docs/guides/compaction)
and [Responses API reference](https://developers.openai.com/api/reference/resources/responses).

The functions available to the model are:

```text
forget_everything({ final_line: string })
clear_canvas({})
draw_vector({ quadrant, paths })
```

When invoked, the backend first durably records the conversation identifier
and final line, then deletes the conversation through the OpenAI Conversations
API. Only after confirmed deletion does it remove the local identifier and
show the final line. If deletion fails, the pending reset remains recoverable
and is retried on the next launch or turn. A new conversation is created only
after the old deletion is confirmed. This prevents a local reset from merely
hiding server-side history.

`clear_canvas` removes the current marks but retains the OpenAI conversation and
latest reply. `draw_vector` accepts up to eight paths of 64 normalized points
and places them in one of four named quadrants. The frontend clamps the paths
again before adding them as ordinary persistent pen strokes. Tool results are
returned to the Responses API before the model's short textual follow-up.

## Architecture and data flow

```text
stylus -> native C++ input filter -> painted raster ink + dirty rectangles
       -> completed stroke crosses into QML only at pen-up
       -> normalized strokes -> deferred local persistence -> selected timer
       -> local Unix socket -> C backend -> PNG page render
       -> OpenAI Responses API + durable Conversation
       -> newest text only -> QML answer panel
```

The QML frontend is compiled into `resources.rcc`. A small aarch64 C backend
uses AppLoad's local `SOCK_SEQPACKET` broker, Cairo, libcurl, json-c, and
pthreads. The
network worker never blocks drawing. A new stroke made while a response is in
flight becomes dirty and starts its own selected wait after that response
finishes.

The native ink item is deliberately compiled into this repository's pinned
AppLoad adapter, not shipped as an unreviewed per-app plugin. AppLoad registers
application resource bundles but has no supported per-app native QML plugin
loader. Dynamic creation lets the same Inkling bundle fall back to Canvas if
the adapter is absent or an older adapter is restored.

Tablet paths are intentionally separated:

```text
/home/root/xovi/exthome/appload/inkling/       reviewed application bundle
/home/root/.config/inkling/openai-api-key      credential, root-owned mode 0600
/home/root/.local/share/inkling/                canvas, reply, IDs, rollback data
```

Submission PNGs are rendered in backend memory from the persisted normalized
strokes; Inkling does not use Qt's compositor-layer capture path. The API key
is read into a bounded buffer for a request worker, never sent to the QML
frontend, and zeroed afterward. Inkling uses a stable random anonymous safety
identifier rather than tablet identity. API errors shown in the UI are generic
and do not include credentials, response bodies, or conversation IDs.

The page and newest reply can still contain personal material. Backups and
diagnostic screenshots must therefore be handled as sensitive owner data.

## Host build and checks

The pinned SDK location can be overridden with `REMARKABLE_SDK_ROOT`:

```bash
scripts/remarkable build inkling --clean
scripts/test-inkling.sh
scripts/build-appload-control.sh
file build/inkling-tatsu/backend/entry
file build/appload-control/appload/xovi/appload.so
sha256sum -c build/appload-control/appload.so.sha256
```

The expected backend is an aarch64 ELF. The completed runtime bundle is:

```text
build/inkling-tatsu/
  manifest.json
  resources.rcc
  icon.png
  prompt.txt
  backend/entry
```

`scripts/remarkable check host` validates the source contract and secret scan.
`scripts/remarkable check release` also cross-builds Inkling and includes a
reproducible, checksummed `inkling-VERSION-tatsu.tar.gz` archive.

## Deployment procedure

The ordinary command deploys the application bundle and therefore remains
usable with the Canvas fallback. To activate `0.5.3`'s native renderer, build
both reviewed artifacts and use the combined USB-only deployment:

```bash
scripts/remarkable build inkling --clean
scripts/build-appload-control.sh
scripts/deploy-inkling-native.sh --host remarkable-usb --dry-run
scripts/deploy-inkling-native.sh --host remarkable-usb
```

Deployment fails closed unless the physical USB target identifies as
`imx93-tatsu`, `aarch64`, and an approved OS. It runs a verified backup before
writing. The combined path copies the fallback-capable app without restarting,
then checksum-verifies and atomically replaces the adapter, takes the one
USB-only Xovi restart, and checks the full runtime invariant. If the new adapter
cannot activate cleanly, its installer restores the previous adapter and
re-verifies the runtime; Inkling remains launchable through Canvas. The existing
owner-only API key and conversation data are preserved, so a key configuration
step is not required for this upgrade.

On another tablet or OS image, verify in order:

1. The normal `xochitl`/Xovi/AppLoad/read-only-root invariant after deployment.
2. Physical launch and return without a `xochitl` restart.
3. STATUS says `INK RENDERER: native painted surface` rather than `QML Canvas
   fallback`.
4. Stylus drawing latency, palm rejection, erasing, clearing, orientation, and
   one- and five-second inactivity behavior, including a stroke canceled at an
   edge.
5. One live low-reasoning response after each model and tier selection, with
   persistence verified after closing and reopening Inkling.
6. Persistence across app close, and later across a separately approved reboot.
7. A controlled `forget_everything` test only if the owner accepts deletion of
   that test conversation.

Hardware-eraser integration remains unverified. The on-screen eraser is complete;
mapping the Paper Pure eraser end needs a runtime input-event probe and should
be added only after its event semantics are observed without weakening normal
touch handling.

## Rollback and removal

After a future deployment, rollback remains physical-USB-only:

```bash
scripts/rollback-inkling.sh --host remarkable-usb --dry-run
scripts/rollback-inkling.sh --host remarkable-usb
```

Rolling back Inkling restores the previous app bundle; the extra registered
native type then remains dormant. To also restore the exact previous AppLoad
adapter, use the timestamped backup retained by the adapter installer:

```bash
scripts/rollback-appload-control.sh --host remarkable-usb --dry-run
scripts/rollback-appload-control.sh --host remarkable-usb
```

Both rollback helpers require physical USB, back up first, restart only through
the reviewed helper when necessary, and verify the full runtime invariant.

Ordinary removal keeps the credential, local page, reply, and conversation ID
so reinstalling can resume the same conversation:

```bash
scripts/remove-inkling.sh --host remarkable-usb
```

Explicit purge first asks the backend to delete all stored OpenAI conversation
IDs. It removes the local state and key only after server deletion succeeds:

```bash
scripts/remove-inkling.sh --host remarkable-usb --purge-data
```

Both mutating paths back up first, refuse to operate while Inkling is open,
restart AppLoad through physical USB, and recheck the runtime invariant.

#!/usr/bin/env bash

set -Eeuo pipefail

readonly ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
qml="$ROOT/src/inkling/qml/Main.qml"
backend="$ROOT/src/inkling/backend/inkling-backend.c"
prompt="$ROOT/src/inkling/prompt.txt"
manifest="$ROOT/src/inkling/packaging/manifest.json"

die() { printf 'test-inkling.sh: %s\n' "$*" >&2; exit 1; }
grep -Fq 'interval: 5000' "$qml" || die 'five-second inactivity timer is missing'
grep -Fq 'model: ["PEN", "ERASER", "CLEAR", "SIDEBAR", "STATUS"]' "$qml" || die 'required top toolbar controls are missing'
! grep -Fq 'clearArmed' "$qml" || die 'Clear must not require confirmation'
grep -Fq 'anchors.right: parent.right; anchors.rightMargin: 16 * unit' "$qml" || die 'EXIT must remain at the top-right edge'
! grep -Fq '"SEND"' "$qml" || die 'Inkling must not expose a Send button'
grep -Fq 'replyOnRight = !replyOnRight' "$qml" || die 'reply-panel placement toggle is missing'
grep -Fq 'fullRefresh("inkling drawing cadence")' "$qml" || die 'periodic e-ink cleanup refresh is missing'
grep -Fq 'fullRefresh("inkling submission")' "$qml" || die 'submission e-ink cleanup refresh is missing'
grep -Fq 'lastSubmittedRevision' "$qml" || die 'unchanged-page suppression is missing'
! grep -Fq 'grabToImage' "$qml" || die 'Qt compositor image capture is unsafe on Paper Pure'
grep -Fq 'points.length >= 1000' "$qml" || die 'per-stroke state bound is missing'
grep -Fq 'rows.length >= 256' "$qml" || die 'page state bound is missing'
grep -Fq 'queueInkSegment' "$qml" || die 'incremental low-latency ink path is missing'
grep -Fq 'text: "CONVERSATION STATUS"' "$qml" || die 'conversation status modal is missing'
grep -Fq 'model: ["COMPACT", "CLEAR CHAT", "PROMPT", "CLOSE"]' "$qml" || die 'conversation controls are missing'
grep -Fq 'endpoint.sendMessage(3, "status")' "$qml" || die 'STATUS must carry a nonempty AppLoad payload'
grep -Fq 'endpoint.sendMessage(4, "compact")' "$qml" || die 'COMPACT must carry a nonempty AppLoad payload'
grep -Fq 'endpoint.sendMessage(5, "clear")' "$qml" || die 'CLEAR CHAT must carry a nonempty AppLoad payload'
grep -Fq 'endpoint.sendMessage(6, "prompt")' "$qml" || die 'PROMPT must carry a nonempty AppLoad payload'
! grep -Eq 'endpoint\.sendMessage\([3456], ""\)' "$qml" || die 'AppLoad control payloads must never be empty'
grep -Fq 'text: "SYSTEM PROMPT"' "$qml" || die 'system prompt modal is missing'
grep -Fq 'property bool shuttingDown: false' "$qml" || die 'unload race guard is missing'
grep -Fq 'idleTimer.stop()' "$qml" || die 'idle timer shutdown is missing'
grep -Fq '#define MODEL "gpt-5.6-luna"' "$backend" || die 'model is not pinned to GPT-5.6 Luna'
grep -Fq 'json_object_new_string("low")' "$backend" || die 'low reasoning effort is missing'
grep -Fq 'json_object_new_string("fast")' "$backend" || die 'Fast service tier is missing'
grep -Fq 'json_object_new_string("original")' "$backend" || die 'original image detail is missing'
grep -Fq 'CURLOPT_NOSIGNAL' "$backend" || die 'thread-safe libcurl signal handling is missing'
grep -Fq 'errno == EINTR' "$backend" || die 'interrupted AppLoad receive recovery is missing'
grep -Fq '#define CONTEXT_LIMIT 128000U' "$backend" || die 'standard app context window is missing'
grep -Fq '#define COMPACT_THRESHOLD 120000U' "$backend" || die 'automatic compaction threshold is missing'
grep -Fq '"/responses/input_tokens"' "$backend" || die 'live context token counting is missing'
grep -Fq 'inspect_conversation_items' "$backend" || die 'durable turn and compaction counting is missing'
grep -Fq 'json_object_new_string("compaction_trigger")' "$backend" || die 'manual conversation compaction is missing'
grep -Fq 'MSG_REQUEST_CLEAR_CONVERSATION' "$backend" || die 'conversation-only clear operation is missing'
grep -Fq 'MSG_REQUEST_PROMPT' "$backend" || die 'deployed prompt retrieval is missing'
grep -Fq 'handwriting ordinary text' "$prompt" || die 'handwritten language instruction is missing from the prompt'
grep -Fq 'forget_everything' "$prompt" || die 'forgetting contract is missing from the prompt'
grep -Fq 'clear_canvas' "$prompt" || die 'model canvas-clear contract is missing from the prompt'
grep -Fq 'draw_vector' "$prompt" || die 'model vector-drawing contract is missing from the prompt'
grep -Fq 'json_object_new_string("clear_canvas")' "$backend" || die 'clear_canvas tool schema is missing'
grep -Fq 'json_object_new_string("draw_vector")' "$backend" || die 'draw_vector tool schema is missing'
grep -Fq '<SILENCE>' "$prompt" || die 'model-selected silence is missing from the prompt'
grep -Fq 'Never name, enumerate, explain, confirm, quote, or list your tools' "$prompt" || die 'tool secrecy instruction is missing'
grep -Fq 'delete_stored_conversations' "$backend" || die 'verified conversation purge path is missing'
grep -Fq 'render_canvas_png' "$backend" || die 'backend-side canvas rendering is missing'
node -e 'const m=require(process.argv[1]);if(m.id!=="inkling"||m.entry!=="/qml/Main.qml"||m.loadsBackend!==true)process.exit(1)' "$manifest" \
  || die 'AppLoad manifest contract is invalid'
printf 'Inkling source checks passed.\n'

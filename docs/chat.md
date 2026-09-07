# Chat

Chat is a native, landscape-first Paper Pure client for private OpenClaw
conversations. It is a separate AppLoad application; it does not replace the
stock notebook UI, Paperboard (including Screen), or PaperTerm.

## Behavior

- Opening Chat shows Recent, Archived, and Removed views. Archived conversations
  stay synchronized with OpenClaw; Removed is a reversible tablet-local state.
  Selecting a row opens the full-screen conversation.
- New chats use a `paperchat:` session key and a selected OpenClaw agent.
- The normal list is intentionally managed, not a raw OpenClaw session dump.
  It contains chats created in Chat, direct user transport sessions such as SMS
  and Telegram, plus other OpenClaw sessions that were explicitly adopted for
  Chat. Internal tool, test, explicit-helper, global, unknown, and system
  sessions never appear.
- Adopt an existing OpenClaw session by labeling it `[paperchat] Name` or
  `PaperChat: Name`. The marker is removed from the title shown on the tablet.
  A continued imported session uses `deliver: false`, so a reply requested
  from Chat stays in Chat instead of also appearing in Telegram.
- Each row presents its useful title, latest-message preview, human agent name,
  and channel. Unlabeled direct sessions use the same channel-and-identity
  convention as OpenClaw's dashboard, for example `SMS - +15551234567`.
  Search covers all four fields instead of exposing technical session keys as
  the primary navigation model.
- Replies remain queued while Chat is closed. Posting never launches the app.
- The private relay cache is bounded to 100 conversations and 500 messages per
  conversation. Titles, bodies, and queued action payloads are AES-256-GCM
  encrypted with the relay master key.
- The outbox uses stable UUIDs. The relay atomically leases each action to one
  bridge worker, and an interrupted lease fails closed instead of replaying a
  prompt. Retry is always an explicit user action.
- Assistant streaming and final updates reuse one deterministic message ID, so
  a final response replaces its streaming row instead of becoming a duplicate.
- Complete bridge inventories are generation-ordered and reconciled
  authoritatively. An imported session that is no longer in the managed
  inventory is removed from the encrypted cache. Chat-owned rows and any row
  with queued or processing work are preserved. Stale inventories cannot
  resurrect deleted rows. Exact adjacent duplicate assistant records are
  collapsed, and the relay replaces a changed imported transcript atomically.
- Back always returns from a conversation to Chat's own conversation list.
  Exit is the only control that returns to AppLoad.
- Search, pin, and Remove are local. Rename and archive are applied to OpenClaw.
- The top bar contains navigation and app controls; the second row contains
  state-aware conversation actions. Every asynchronous action exposes a
  pressed, pending, and final result state. Stop appears only while work is in
  progress, Retry only for a failed user message, and Regenerate only for a
  successfully completed user message.
- Chat and PaperTerm share the same native on-screen keyboard component. Chat
  uses its docked text layout while PaperTerm adds terminal navigation,
  modifiers, and macros.
- Conversations follow the latest message through keyboard resizing and reply
  updates until you scroll up. Updates preserve the visible message while you
  read older history. LATEST appears at the conversation's bottom right, above
  the editor and keyboard; tapping it or sending resumes following the bottom.

The first release supports typed messages and rendered Markdown text. Image
attachments and tablet-originated image uploads are deliberately deferred; the
client does not silently import an attachment while claiming it was displayed.

## Components

OpenClaw 2026.9.2 compatibility: agent discovery prefers agents.entries (with
legacy agents.list support), session enumeration is read-only, and history uses
the official identity-based readVisibleSessionTranscriptMessageEntries API.
This follows the active visible branch in SQLite; a legacy sessionFile field
must not be interpreted as a path to current transcript data. Delivery metadata
uses delivery.context/channel with legacy fallback. Internal/test sessions
remain excluded by the managed inventory policy.

See [OpenClaw runtime documentation](https://docs.openclaw.ai/plugins/sdk-runtime)
for the supported session and transcript APIs. A transcript-read failure aborts
inventory reconciliation instead of deleting cached history. Each transcript
replacement is sent atomically in its own bounded request; full inventory
reconciliation and local version watermarks follow successful acknowledgements.
The display cache keeps at most 500 messages and 8 MiB per imported session;
oversized individual messages are explicitly marked as truncated. OpenClaw's
canonical transcripts are never truncated by this bridge.

For a read-only live preflight, copy scripts/probe-openclaw-paperchat.mjs and
the candidate bundle to the VM, then run the probe as the OpenClaw service user
with its HOME set correctly. It imports but never registers the candidate,
never claims actions, and prints counts rather than transcript contents. The
probe exits nonzero on empty/malformed inventory or active sessions. Before
deployment, verify the artifact checksum, preserve the previous bundle and
bridge state in a private backup directory, check pending relay actions, and
restart the existing gateway. Verify bridge heartbeat, visible-session/message
counts, and the physical Chat UI. Restore the previous bundle and restart if
activation fails; never reset session storage or replay prompts as a repair.

```text
Chat AppLoad app -> private Paperboard relay -> paperchat OpenClaw plugin
```

The existing relay container owns the encrypted cache and outbox. No additional
NAS container, VM, public port, or Tailscale Funnel is required. The plugin is a
small bundled JavaScript artifact loaded into the existing OpenClaw gateway.

The bridge keeps a mode-0600 state file at
`~/.openclaw/paperchat-bridge-state.json` by default. It records only the
session keys created or adopted by Chat, allowing inventory refreshes to avoid
re-importing those sessions as duplicate history. Override the location with
`PAPERCHAT_STATE_PATH` only when the service account needs a different private
state directory.

`PAPERCHAT_IMPORT_MODE` defaults to `managed`. Set it to `all` only for a
temporary diagnostic migration that deliberately exposes every otherwise
eligible OpenClaw session. `all` is the legacy behavior and is not recommended
for the tablet UI. Returning to `managed` causes the next complete inventory to
prune those legacy imported rows from the relay cache; it does not delete the
underlying OpenClaw sessions.

## Build and deploy

```bash
scripts/remarkable build chat
scripts/deploy-chat.sh --dry-run
scripts/remarkable deploy chat
```

Deployment validates `imx93-tatsu`, `aarch64`, and the approved OS manifest,
creates and verifies a backup, installs transactionally, restarts AppLoad only
over `remarkable-usb`, and verifies the runtime invariant afterward.

Build the OpenClaw bridge with:

```bash
scripts/build-openclaw-paperchat.sh
sha256sum --check integrations/openclaw-paperchat/dist/index.js.sha256
```

Provision its dedicated bridge credential through an SSH tunnel to the relay's
loopback-only admin listener:

```bash
scripts/provision-paperchat-client.sh --device DEVICE_ID
```

The script writes an ignored, mode-0600 environment file and never prints the
token. The client receives only `chat:bridge:read` and `chat:bridge:write`.
It reuses the currently deployed OpenClaw Paperboard relay URL when available;
set `PAPERCHAT_RELAY_URL` explicitly only when provisioning a different relay.

The OpenClaw VM needs a mode-0600 environment file containing exactly the
owner-specific values below. Keep it under ignored `secrets/`; never commit or
print it.

```dotenv
PAPERCHAT_RELAY_URL=https://relay.example.invalid
PAPERCHAT_RELAY_TOKEN=replace-with-scoped-client-token
PAPERCHAT_DEVICE_ID=example-device
# PAPERCHAT_IMPORT_MODE=managed
```

The relay client token needs only `chat:bridge:read` and `chat:bridge:write`.
Set `openclaw_paperchat_enabled: true` in private Ansible inventory after the
artifact and environment file exist. The role verifies the pinned checksum,
installs the extension and protected environment, allowlists `paperchat`, and
restarts the existing gateway.

## Recovery and cleanup

If the bridge is restarted while an action is processing, the relay marks that
action failed after its lease expires. It is not automatically replayed. The
owner can inspect the failure in Chat and choose Retry or Regenerate.

Normal cleanup is automatic: a complete managed inventory removes stale
imported cache rows without touching OpenClaw. Removing one damaged Chat-owned
conversation remains a maintenance operation, not a tablet feature. Back up
both the relay database and the corresponding OpenClaw session first. Then
delete the OpenClaw session and call the relay's loopback-only,
bearer-authenticated admin endpoint:

```text
DELETE /admin/devices/{device}/chat/sessions/{url-encoded-session-key}
```

The endpoint removes that session's encrypted cache, messages, and pending or
completed action records. It is intentionally unavailable on the public relay
listener. Do not add the admin token to a command line or shell history; source
the ignored token file in a subshell.

## Disable, uninstall, and recovery

Disable the bridge first by setting `openclaw_paperchat_enabled: false` in
private inventory and reprovisioning the VM. Messages remain safely queued in
the relay.

Remove or roll back only the tablet frontend with the reviewed USB-only tools:

```bash
scripts/remove-chat.sh --dry-run
scripts/remove-chat.sh
scripts/rollback-chat.sh --dry-run
scripts/rollback-chat.sh
```

Removing Chat does not remove conversations from OpenClaw. `--purge-data` also
removes the tablet's durable unsent outbox and rollback bundle, so it is never
the default.

Chat uses the normal tablet sleep policy and never automates unlock.

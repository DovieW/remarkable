#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
plugin_root="$ROOT/integrations/openclaw-paperchat"
"$plugin_root/node_modules/.bin/esbuild" "$plugin_root/src/index.ts" \
  --bundle \
  --platform=node \
  --format=esm \
  --target=node24 \
  --external:openclaw/* \
  --outfile="$plugin_root/dist/index.js"
test -s "$ROOT/integrations/openclaw-paperchat/dist/index.js"
sha256sum "$ROOT/integrations/openclaw-paperchat/dist/index.js" > "$ROOT/integrations/openclaw-paperchat/dist/index.js.sha256"
printf 'OpenClaw PaperChat plugin built: %s\n' "$ROOT/integrations/openclaw-paperchat/dist/index.js"

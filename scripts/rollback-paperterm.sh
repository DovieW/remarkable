#!/usr/bin/env bash
set -Eeuo pipefail
readonly ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Shared activation uses restart-appload-runtime.sh and verified USB rollback.
host="$(printenv REMARKABLE_HOST || true)"
[[ -n "$host" ]] || host=remarkable-usb
options=()
while (($#)); do
  case "$1" in
    --host) (($#>=2)) || exit 2;host="$2";shift 2;;
    --bundle) (($#>=2)) || exit 2;options+=(--bundle "$2");shift 2;;
    --dry-run) options+=(--dry-run);shift;;
    --no-restart-xovi) echo 'Unactivated deployments are no longer supported. Use the shared USB transaction.' >&2;exit 2;;
    --purge-data) echo 'This lifecycle preserves user state and shared credentials. Data/key deletion needs a separate reviewed operation.' >&2;exit 2;;
    -h|--help) echo 'Usage: rollback-paperterm.sh [--host remarkable-usb] [--bundle DIR] [--dry-run]';exit 0;;
    *) echo "Unknown argument: $1" >&2;exit 2;;
  esac
done
[[ "$host" == remarkable-usb ]] || { echo 'App lifecycle changes require physical USB.' >&2;exit 1; }
exec bash "$ROOT/scripts/manage-tablet-app.sh" rollback --app paperterm "${options[@]}"

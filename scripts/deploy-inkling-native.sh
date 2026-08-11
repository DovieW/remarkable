#!/usr/bin/env bash

set -Eeuo pipefail

readonly PROGRAM_NAME="${0##*/}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
host=remarkable-usb
dry_run=false

die() { printf '%s: %s\n' "$PROGRAM_NAME" "$*" >&2; exit 1; }

while (($#)); do
  case "$1" in
    --host) (($# >= 2)) || die '--host requires a value'; host="$2"; shift 2 ;;
    --dry-run) dry_run=true; shift ;;
    -h|--help) printf 'Usage: %s [--host remarkable-usb] [--dry-run]\n' "$PROGRAM_NAME"; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
done

[[ "$host" == remarkable-usb ]] || die 'native Inkling deployment requires physical USB via remarkable-usb'

if $dry_run; then
  "$ROOT/scripts/deploy-inkling.sh" --host "$host" --dry-run --no-restart-xovi
  "$ROOT/scripts/install-appload-control.sh" --host "$host" --dry-run
  printf 'Native Inkling deployment dry run passed; no tablet files were changed.\n'
  exit 0
fi

# Copy the fallback-capable application first. The adapter installation then
# performs the one required USB-only Xovi restart and verifies the combined
# runtime. If adapter activation fails, its installer restores the old adapter;
# Inkling 0.5.0 will still open through its QML Canvas fallback.
"$ROOT/scripts/deploy-inkling.sh" --host "$host" --no-restart-xovi
"$ROOT/scripts/install-appload-control.sh" --host "$host"
"$ROOT/scripts/verify-appload-runtime.sh" --host "$host"
printf 'Native Inkling deployment is active; confirm INK RENDERER in STATUS and perform the physical pen test.\n'

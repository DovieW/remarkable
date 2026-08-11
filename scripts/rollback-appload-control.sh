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

[[ "$host" == remarkable-usb ]] || die 'AppLoad adapter rollback requires physical USB via remarkable-usb'
ssh_options=(
  -o BatchMode=yes
  -o ConnectTimeout=10
  -o StrictHostKeyChecking=yes
  -o PasswordAuthentication=no
  -o KbdInteractiveAuthentication=no
)
identity="$(ssh "${ssh_options[@]}" "$host" \
  'printf "%s|%s|" "$(hostname)" "$(uname -m)"; sed -n '\''s/^IMG_VERSION="\(.*\)"/\1/p'\'' /etc/os-release')"
IFS='|' read -r platform architecture os_version <<<"$identity"
[[ "$platform" == imx93-tatsu && "$architecture" == aarch64 ]] || die 'target is not a Paper Pure'
node -e 'const c=require(process.argv[1]); process.exit(c.approved_os[process.argv[2]] ? 0 : 1)' \
  "$ROOT/config/compatibility.json" "$os_version" || die "OS $os_version is not approved"

backup="$(ssh "${ssh_options[@]}" "$host" \
  'latest=; for path in /home/root/.local/share/paperboard/backups/appload.so.[0-9]*; do test -f "$path" || continue; latest=$path; done; printf "%s" "$latest"')"
[[ "$backup" == /home/root/.local/share/paperboard/backups/appload.so.[0-9]* ]] || die 'no previous AppLoad adapter backup is available'
printf 'Rollback source: %s\n' "${backup##*/}"

if $dry_run; then
  "$ROOT/scripts/backup.sh" --host "$host" --dry-run
  printf 'Would restore the newest previous adapter, restart through USB, and verify the full runtime invariant.\n'
  exit 0
fi

"$ROOT/scripts/backup.sh" --host "$host"
remote=/home/root/xovi/extensions.d/appload.so
current="/home/root/.local/share/paperboard/backups/appload.so.before-rollback.$(date -u +%Y%m%dT%H%M%SZ)"
ssh "${ssh_options[@]}" "$host" sh -s -- "$backup" "$remote" "$current" <<'REMOTE'
set -eu
backup=$1; remote=$2; current=$3
test "$(hostname)" = imx93-tatsu
test -s "$backup"
test -s "$remote"
cp -p "$remote" "$current"
cp -p "$backup" "$remote"
REMOTE

if ! "$ROOT/scripts/restart-appload-runtime.sh" --host "$host"; then
  printf '%s: rollback adapter failed runtime verification; restoring the adapter from before this attempt\n' "$PROGRAM_NAME" >&2
  ssh "${ssh_options[@]}" "$host" "cp -p -- '$current' '$remote'"
  "$ROOT/scripts/restart-appload-runtime.sh" --host "$host" || \
    die 'pre-rollback adapter was restored but the runtime invariant is still unhealthy'
  die 'adapter rollback was reversed after failed verification'
fi

"$ROOT/scripts/verify-appload-runtime.sh" --host "$host"
printf 'Restored the previous AppLoad adapter and verified the full runtime invariant.\n'

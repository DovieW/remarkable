#!/usr/bin/env bash

set -Eeuo pipefail
readonly PROGRAM_NAME="${0##*/}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"; readonly ROOT
host="${REMARKABLE_HOST:-remarkable-usb}"; dry_run=false
die(){ printf '%s: %s\n' "$PROGRAM_NAME" "$*" >&2; exit 1; }
while (($#)); do case "$1" in --host)(($# >= 2)) || die '--host requires a value';host=$2;shift 2;;--dry-run)dry_run=true;shift;;-h|--help)printf 'Usage: %s [--host remarkable-usb] [--dry-run]\n' "$PROGRAM_NAME";exit 0;;*)die "unknown argument: $1";;esac;done
! $dry_run && [[ $host != remarkable-usb ]] && die 'Inkling rollback requires --host remarkable-usb'
identity="$(ssh -o BatchMode=yes -o ConnectTimeout=10 "$host" 'printf "%s|%s|" "$(hostname)" "$(uname -m)"; sed -n '\''s/^IMG_VERSION="\(.*\)"/\1/p'\'' /etc/os-release')"
IFS='|' read -r platform architecture os_version <<<"$identity"
[[ $platform == imx93-tatsu && $architecture == aarch64 ]] || die 'target is not a Paper Pure'
node -e 'const c=require(process.argv[1]);process.exit(c.approved_os[process.argv[2]]?0:1)' "$ROOT/config/compatibility.json" "$os_version" || die "OS $os_version is not approved"
if $dry_run; then ssh -o BatchMode=yes "$host" 'test -d /home/root/.local/share/inkling/deployment-previous'; printf 'Inkling rollback dry run passed.\n'; exit 0; fi
"$ROOT/scripts/backup.sh" --host "$host"
ssh -o BatchMode=yes "$host" sh <<'REMOTE'
set -eu
current=/home/root/xovi/exthome/appload/inkling; previous=/home/root/.local/share/inkling/deployment-previous
test -d "$previous" || { echo 'No previous Inkling release is available.' >&2; exit 1; }
if ps | grep -F 'backend/entry /tmp/inkling.sock' | grep -v grep >/dev/null; then echo 'Inkling is running. Exit it before rollback.' >&2; exit 1; fi
failed=/home/root/.local/share/inkling/deployment-failed.$$
test ! -d "$current" || mv "$current" "$failed"
mv "$previous" "$current"
rm -rf "$failed"
test ! -s /home/root/.local/share/inkling/deployment-previous-release || mv /home/root/.local/share/inkling/deployment-previous-release /home/root/.local/share/inkling/current-release
test "$(/home/root/xovi/exthome/appload/inkling/backend/entry --self-test)" = 'inkling backend self-test: ok'
REMOTE
"$ROOT/scripts/restart-appload-runtime.sh" --host "$host"
"$ROOT/scripts/verify-appload-runtime.sh" --host "$host"
printf 'Inkling rolled back.\n'

#!/usr/bin/env bash

set -Eeuo pipefail

readonly PROGRAM_NAME="${0##*/}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
host="${REMARKABLE_HOST:-remarkable-usb}"
bundle="${INKLING_BUILD_DIR:-$ROOT/build/inkling-tatsu}"
dry_run=false
restart=true

die() { printf '%s: %s\n' "$PROGRAM_NAME" "$*" >&2; exit 1; }
while (($#)); do
  case "$1" in
    --host) (($# >= 2)) || die '--host requires a value'; host=$2; shift 2 ;;
    --bundle) (($# >= 2)) || die '--bundle requires a value'; bundle=$2; shift 2 ;;
    --dry-run) dry_run=true; shift ;;
    --no-restart-xovi) restart=false; shift ;;
    -h|--help) printf 'Usage: %s [--host HOST] [--bundle DIRECTORY] [--dry-run] [--no-restart-xovi]\n' "$PROGRAM_NAME"; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
done
$restart && ! $dry_run && [[ $host != remarkable-usb ]] && die 'Xovi/AppLoad restarts require --host remarkable-usb'
for file in manifest.json resources.rcc icon.png prompt.txt backend/entry; do [[ -s "$bundle/$file" ]] || die "missing bundle file: $file"; done
release="$({ for file in manifest.json resources.rcc backend/entry icon.png prompt.txt; do sha256sum "$bundle/$file" | cut -d' ' -f1; done; } | sha256sum | cut -c1-16)"
identity="$(ssh -o BatchMode=yes -o ConnectTimeout=10 "$host" 'printf "%s|%s|" "$(hostname)" "$(uname -m)"; sed -n '\''s/^IMG_VERSION="\(.*\)"/\1/p'\'' /etc/os-release')"
IFS='|' read -r platform architecture os_version <<<"$identity"
[[ $platform == imx93-tatsu && $architecture == aarch64 ]] || die "unexpected target: $platform/$architecture"
node -e 'const d=require(process.argv[1]);if(!d.approved_os[process.argv[2]])process.exit(1)' "$ROOT/config/compatibility.json" "$os_version" || die "OS $os_version is not approved"
printf 'Target: %s (%s, OS %s)\n' "$platform" "$architecture" "$os_version"
if $dry_run; then "$ROOT/scripts/backup.sh" --host "$host" --dry-run; exit 0; fi
"$ROOT/scripts/backup.sh" --host "$host"
stage="/home/root/.inkling-stage.$$"
trap 'ssh -o BatchMode=yes "$host" "rm -rf -- $stage" >/dev/null 2>&1 || true' EXIT
ssh -o BatchMode=yes "$host" "rm -rf -- '$stage'; mkdir -m 700 -p '$stage/backend'"
scp -q -o BatchMode=yes "$bundle/manifest.json" "$bundle/resources.rcc" "$bundle/icon.png" "$bundle/prompt.txt" "$host:$stage/"
scp -q -o BatchMode=yes "$bundle/backend/entry" "$host:$stage/backend/entry"
ssh -o BatchMode=yes "$host" sh -s -- "$stage" "$release" <<'REMOTE'
set -eu
stage=$1; release=$2
chmod 0644 "$stage/manifest.json" "$stage/resources.rcc" "$stage/icon.png" "$stage/prompt.txt"
chmod 0755 "$stage/backend/entry"
test -d /home/root/xovi/exthome/appload
mkdir -p /home/root/.local/share/inkling
chmod 0700 /home/root/.local/share/inkling
rm -rf /home/root/.local/share/inkling/deployment-previous
test ! -d /home/root/xovi/exthome/appload/inkling || mv /home/root/xovi/exthome/appload/inkling /home/root/.local/share/inkling/deployment-previous
rm -f /home/root/.local/share/inkling/deployment-previous-release
test ! -s /home/root/.local/share/inkling/current-release || mv /home/root/.local/share/inkling/current-release /home/root/.local/share/inkling/deployment-previous-release
mv "$stage" /home/root/xovi/exthome/appload/inkling
printf '%s\n' "$release" > /home/root/.local/share/inkling/current-release
test "$(/home/root/xovi/exthome/appload/inkling/backend/entry --self-test)" = 'inkling backend self-test: ok'
REMOTE
trap - EXIT
if $restart; then "$ROOT/scripts/restart-appload-runtime.sh" --host "$host"; fi
"$ROOT/scripts/verify-appload-runtime.sh" --host "$host"
"$ROOT/scripts/deployment-summary.sh" --host "$host" --app inkling --release "$release" --os "$os_version" --activation physical-only
printf 'Inkling deployed. Configure its OpenAI key, then select Inkling from AppLoad.\n'

#!/usr/bin/env bash

set -Eeuo pipefail

readonly PROGRAM_NAME="${0##*/}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
host=remarkable-usb
dry_run=false

usage() {
  printf 'Usage: %s [--host remarkable-usb] [--dry-run]\n' "$PROGRAM_NAME"
}

die() { printf '%s: %s\n' "$PROGRAM_NAME" "$*" >&2; exit 1; }

while (($#)); do
  case "$1" in
    --host) (($# >= 2)) || die '--host requires a value'; host="$2"; shift 2 ;;
    --dry-run) dry_run=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
done

readonly artifact="$ROOT/build/appload-control/appload/xovi/appload.so"
readonly checksum="$ROOT/build/appload-control/appload.so.sha256"
readonly remote=/home/root/xovi/extensions.d/appload.so
ssh_options=(
  -o BatchMode=yes
  -o ConnectTimeout=10
  -o StrictHostKeyChecking=yes
  -o PasswordAuthentication=no
  -o KbdInteractiveAuthentication=no
)

[[ "$host" == remarkable-usb ]] || die 'AppLoad adapter changes require physical USB via remarkable-usb'
for tool in ssh scp sha256sum file strings; do
  command -v "$tool" >/dev/null || die "$tool is required"
done
test -f "$artifact" || die 'build the reviewed adapter first with scripts/build-appload-control.sh'
test -f "$checksum" || die 'adapter checksum is missing'
read -r expected_checksum _ < "$checksum"
[[ "$expected_checksum" =~ ^[0-9a-f]{64}$ ]] || die 'adapter checksum file is invalid'
actual_checksum="$(sha256sum "$artifact" | awk '{print $1}')"
[[ "$actual_checksum" == "$expected_checksum" ]] || die 'adapter checksum verification failed'
file "$artifact" | grep -q 'ELF 64-bit.*ARM aarch64' || die 'adapter is not an aarch64 ELF shared object'
strings "$artifact" | grep -F 'net.asivery.Inkling' >/dev/null || die 'adapter does not register the Inkling native type'
printf '%s: OK\n' "$artifact"

identity="$(ssh "${ssh_options[@]}" "$host" \
  'printf "%s|%s|" "$(hostname)" "$(uname -m)"; sed -n '\''s/^IMG_VERSION="\(.*\)"/\1/p'\'' /etc/os-release')"
IFS='|' read -r platform architecture os_version <<<"$identity"
[[ "$platform" == imx93-tatsu && "$architecture" == aarch64 ]] || die 'target is not a Paper Pure'
test -s "$ROOT/build/appload-control/appload.version" || die 'rebuild adapter to record its firmware-specific version'
adapter_version=$(<"$ROOT/build/appload-control/appload.version")
case "$os_version:$adapter_version" in
  3.27.3.0:0.5.3|3.28.0.172:0.6.0) ;;
  *) die "AppLoad $adapter_version is not approved for OS $os_version" ;;
esac
node -e 'const c=require(process.argv[1]); process.exit(c.approved_os[process.argv[2]] ? 0 : 1)' \
  "$ROOT/config/compatibility.json" "$os_version" || die "OS $os_version is not approved"
ssh "${ssh_options[@]}" "$host" "test -s '$remote'" || die 'installed AppLoad adapter is missing'
printf 'Target: %s (%s, OS %s)\n' "$platform" "$architecture" "$os_version"

if $dry_run; then
  "$ROOT/scripts/backup.sh" --host "$host" --dry-run
  printf 'Would back up and atomically replace %s, restart through USB, and verify the full runtime invariant.\n' "$remote"
  exit 0
fi

"$ROOT/scripts/backup.sh" --host "$host"
stamp="$(date -u +%Y%m%dT%H%M%SZ)"
stage="/home/root/.appload-adapter-stage.$$"
backup="/home/root/.local/share/paperboard/backups/appload.so.$stamp"
cleanup() {
  ssh "${ssh_options[@]}" "$host" "rm -f -- '$stage'" >/dev/null 2>&1 || true
}
trap cleanup EXIT
scp -q "${ssh_options[@]}" -- "$artifact" "$host:$stage"
ssh "${ssh_options[@]}" "$host" sh -s -- "$stage" "$remote" "$backup" "$expected_checksum" <<'REMOTE'
set -eu
stage=$1; remote=$2; backup=$3; expected=$4
test "$(hostname)" = imx93-tatsu
test "$(uname -m)" = aarch64
test -s "$remote"
test "$(sha256sum "$stage" | awk '{print $1}')" = "$expected"
mkdir -p "${backup%/*}"
chmod 0700 "${backup%/*}"
cp -p "$remote" "$backup"
chmod 0755 "$stage"
mv "$stage" "$remote"
REMOTE
trap - EXIT

if ! "$ROOT/scripts/restart-appload-runtime.sh" --host "$host"; then
  printf '%s: new adapter failed runtime verification; restoring the previous adapter\n' "$PROGRAM_NAME" >&2
  ssh "${ssh_options[@]}" "$host" "cp -p -- '$backup' '$remote'"
  "$ROOT/scripts/restart-appload-runtime.sh" --host "$host" || \
    die 'rollback adapter was restored but the runtime invariant is still unhealthy'
  die 'new adapter was rolled back after failed verification'
fi

installed_checksum="$(ssh "${ssh_options[@]}" "$host" "sha256sum '$remote'" | awk '{print $1}')"
[[ "$installed_checksum" == "$expected_checksum" ]] || die 'installed adapter checksum does not match the reviewed build'
"$ROOT/scripts/verify-appload-runtime.sh" --host "$host"
printf 'Installed the reviewed AppLoad adapter and verified the full runtime invariant.\n'

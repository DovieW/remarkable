#!/usr/bin/env bash

set -Eeuo pipefail

readonly PROGRAM_NAME="${0##*/}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
readonly MANIFEST="$ROOT/config/vellum-apps.json"

command_name="${1:-list}"
if (($#)); then shift; fi
host=remarkable-usb
backup_root="${REMARKABLE_BACKUP_DIR:-$HOME/remarkable-backups}"
dry_run=false
host_stage=""
remote_stage=""

ssh_options=(
  -o BatchMode=yes
  -o ConnectTimeout=10
  -o StrictHostKeyChecking=yes
  -o PasswordAuthentication=no
  -o KbdInteractiveAuthentication=no
)
scp_options=("${ssh_options[@]}")

usage() {
  cat <<'EOF'
Install the exact reviewed Puzzles, NetSurf, and reMarkdown package set.

Usage:
  manage-reviewed-apps.sh list [options]
  manage-reviewed-apps.sh install [options]

Options:
  --host remarkable-usb  Physical USB alias (default: remarkable-usb)
  --backup-root DIR      Backup parent (default: ~/remarkable-backups)
  --dry-run              Validate, simulate, and download-check without tablet writes
  -h, --help             Show this help

The install path requires an already healthy Vellum/Xovi/AppLoad foundation.
It is pinned to config/vellum-apps.json, creates a fresh verified backup,
verifies package hashes and Vellum signatures, and installs one change at a
time with a complete core runtime check after every tablet write.
EOF
}

die() { printf '%s: %s\n' "$PROGRAM_NAME" "$*" >&2; exit 1; }

cleanup_host_stage() {
  if [[ -n "$host_stage" && -d "$host_stage" ]]; then
    [[ "$host_stage" == /tmp/remarkable-reviewed-apps.* ]] \
      || { printf '%s: refusing unsafe temporary cleanup: %s\n' "$PROGRAM_NAME" "$host_stage" >&2; return; }
    rm -rf -- "$host_stage"
  fi
}
trap cleanup_host_stage EXIT INT TERM

while (($#)); do
  case "$1" in
    --host) (($# >= 2)) || die '--host requires a value'; host=$2; shift 2 ;;
    --backup-root) (($# >= 2)) || die '--backup-root requires a value'; backup_root=$2; shift 2 ;;
    --dry-run) dry_run=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
done

case "$command_name" in
  list|install) ;;
  -h|--help|help) usage; exit 0 ;;
  *) die 'command must be list or install' ;;
esac
[[ "$host" == remarkable-usb ]] || die 'application changes require physical USB via remarkable-usb'
[[ -s "$MANIFEST" ]] || die 'reviewed application manifest is missing'
for tool in curl node scp sha256sum ssh; do
  command -v "$tool" >/dev/null || die "$tool is required"
done

declare -A versions hashes directories manifests entrypoints
launcher_id="$(node -p 'require(process.argv[1]).launcher.id' "$MANIFEST")"
launcher_version="$(node -p 'require(process.argv[1]).launcher.version' "$MANIFEST")"
launcher_hash="$(node -p 'require(process.argv[1]).launcher.artifact_sha256' "$MANIFEST")"
artifact_base_url="$(node -p 'require(process.argv[1]).artifact_base_url' "$MANIFEST")"
upstream_extension_hash="$(node -p 'require(process.argv[1]).launcher.upstream_extension_sha256' "$MANIFEST")"
mapfile -t allowed_launcher_upgrades < <(node -e \
  'for (const value of require(process.argv[1]).launcher.allowed_upgrade_from) console.log(value)' "$MANIFEST")
mapfile -t preserved_extension_hashes < <(node -e \
  'for (const value of require(process.argv[1]).launcher.preserved_extension_sha256) console.log(value)' "$MANIFEST")
packages=()
while IFS=$'\t' read -r package version hash directory manifest entrypoint; do
  packages+=("$package")
  versions[$package]=$version
  hashes[$package]=$hash
  directories[$package]=$directory
  manifests[$package]=$manifest
  entrypoints[$package]=$entrypoint
done < <(node - "$MANIFEST" <<'NODE'
const data = require(process.argv[2]);
for (const item of data.packages) {
  console.log([item.id, item.version, item.artifact_sha256, item.directory,
    item.manifest, item.entrypoint].join("\t"));
}
NODE
)

identity="$(ssh "${ssh_options[@]}" "$host" \
  'printf "%s|%s|" "$(hostname)" "$(uname -m)"; sed -n '\''s/^IMG_VERSION="\(.*\)"/\1/p'\'' /etc/os-release')"
IFS='|' read -r platform architecture os_version <<<"$identity"
node - "$MANIFEST" "$platform" "$architecture" "$os_version" <<'NODE' \
  || die 'the connected device does not match the reviewed application manifest'
const data = require(process.argv[2]);
const actual = process.argv.slice(3);
const expected = [data.device.platform, data.device.architecture, data.device.os];
process.exit(actual.every((value, index) => value === expected[index]) ? 0 : 1);
NODE

ssh "${ssh_options[@]}" "$host" \
  'test -x /home/root/.vellum/bin/vellum && test -x /home/root/xovi/"start" && test -s /home/root/xovi/extensions.d/appload.so' \
  || die 'the Vellum/Xovi/AppLoad foundation is not installed'
"$ROOT/scripts/verify-appload-runtime.sh" --host "$host" --core-only --wait 0
mapfile -t baseline_manifests < <(ssh "${ssh_options[@]}" "$host" \
  'find /home/root/xovi/exthome/appload -type f \( -name manifest.json -o -name external.manifest.json \) -print | sort')

installed_snapshot() {
  ssh "${ssh_options[@]}" "$host" '/home/root/.vellum/bin/vellum list --installed'
}

installed_version() {
  local package=$1 snapshot=$2
  sed -n "s/^${package}-\\([^ ]*\\) .*/\\1/p" <<<"$snapshot" | head -1
}

print_list() {
  local snapshot package actual status
  snapshot="$(installed_snapshot)"
  printf '%-12s %-14s %-14s %s\n' PACKAGE REVIEWED INSTALLED STATUS
  for package in "$launcher_id" "${packages[@]}"; do
    if [[ "$package" == "$launcher_id" ]]; then
      actual="$(installed_version "$package" "$snapshot")"
      if [[ "$actual" == "$launcher_version" ]]; then status=ready; elif [[ -z "$actual" ]]; then status=missing; else status=mismatch; fi
      printf '%-12s %-14s %-14s %s\n' "$package" "$launcher_version" "${actual:--}" "$status"
    else
      actual="$(installed_version "$package" "$snapshot")"
      if [[ "$actual" == "${versions[$package]}" ]]; then status=ready; elif [[ -z "$actual" ]]; then status=missing; else status=mismatch; fi
      printf '%-12s %-14s %-14s %s\n' "$package" "${versions[$package]}" "${actual:--}" "$status"
    fi
  done
}

verify_app_files() {
  local package=$1
  ssh "${ssh_options[@]}" "$host" sh -s -- \
    "$package" "${versions[$package]}" "${directories[$package]}" \
    "${manifests[$package]}" "${entrypoints[$package]}" <<'REMOTE'
set -eu
package=$1
version=$2
directory=$3
manifest=$4
entrypoint=$5
/home/root/.vellum/bin/vellum list --installed | grep -Fq "$package-$version "
test -s "/home/root/xovi/exthome/appload/$directory/$manifest"
test -x "/home/root/xovi/exthome/appload/$directory/$entrypoint"
REMOTE
}

[[ "$command_name" == install ]] || { print_list; exit 0; }

snapshot="$(installed_snapshot)"
launcher_actual="$(installed_version "$launcher_id" "$snapshot")"
launcher_change=false
preserve_extension=false
if [[ "$launcher_actual" != "$launcher_version" ]]; then
  ((${#allowed_launcher_upgrades[@]})) || die 'no reviewed AppLoad upgrade path is configured'
  printf '%s\n' "${allowed_launcher_upgrades[@]}" | grep -Fqx "$launcher_actual" \
    || die "AppLoad ${launcher_actual:-(missing)} is not a reviewed upgrade source"
  extension_hash="$(ssh "${ssh_options[@]}" "$host" \
    'sha256sum /home/root/xovi/extensions.d/appload.so | cut -d" " -f1')"
  if [[ "$extension_hash" == "$upstream_extension_hash" ]]; then
    preserve_extension=false
  elif printf '%s\n' "${preserved_extension_hashes[@]}" | grep -Fqx "$extension_hash"; then
    preserve_extension=true
  else
    die 'installed appload.so is not recognized; refusing to overwrite it'
  fi
  launcher_change=true
fi

changes=()
for package in "${packages[@]}"; do
  actual="$(installed_version "$package" "$snapshot")"
  [[ -z "$actual" || "$actual" == "${versions[$package]}" ]] \
    || die "$package $actual is installed instead of the reviewed ${versions[$package]}"
  [[ "$actual" == "${versions[$package]}" ]] || changes+=("$package")
done

if ! $launcher_change && ((${#changes[@]} == 0)); then
  for package in "${packages[@]}"; do verify_app_files "$package"; done
  printf 'All reviewed applications are already installed at the pinned versions.\n'
  print_list
  exit 0
fi

specs=()
$launcher_change && specs+=("$launcher_id=$launcher_version")
for package in "${changes[@]}"; do specs+=("$package=${versions[$package]}"); done
for spec in "${specs[@]}"; do
  package=${spec%%=*}
  version=${spec#*=}
  ssh "${ssh_options[@]}" "$host" sh -s -- "$package" "$version" <<'REMOTE'
set -eu
package=$1
version=$2
/home/root/.vellum/bin/vellum policy "$package" | grep -Fq "  $version:"
/home/root/.vellum/bin/vellum add --simulate "$package=$version"
REMOTE
done

host_stage="$(mktemp -d /tmp/remarkable-reviewed-apps.XXXXXX)"
download_artifact() {
  local package=$1 version=$2 expected=$3 destination="$host_stage/$package-$version.apk"
  curl --proto '=https' --tlsv1.2 -fsSLo "$destination" \
    "$artifact_base_url/$package-$version.apk"
  printf '%s  %s\n' "$expected" "$destination" | sha256sum -c - >/dev/null
  printf 'Verified host artifact: %s-%s\n' "$package" "$version"
}
$launcher_change && download_artifact "$launcher_id" "$launcher_version" "$launcher_hash"
for package in "${changes[@]}"; do
  download_artifact "$package" "${versions[$package]}" "${hashes[$package]}"
done

if $dry_run; then
  "$ROOT/scripts/backup.sh" --host "$host" --destination "$backup_root" --dry-run
  printf 'Dry run passed: compatibility, package policy, simulation, and artifact hashes verified.\n'
  printf 'No tablet state was changed.\n'
  exit 0
fi

"$ROOT/scripts/backup.sh" --host "$host" --destination "$backup_root"
"$ROOT/scripts/verify-latest-backup.sh" --root "$backup_root" --os "$os_version"

remote_stage="/tmp/remarkable-reviewed-apps-$$-$RANDOM"
[[ "$remote_stage" =~ ^/tmp/remarkable-reviewed-apps-[0-9]+-[0-9]+$ ]] \
  || die 'invalid remote staging path'
ssh "${ssh_options[@]}" "$host" "mkdir -m 0700 '$remote_stage'"
scp "${scp_options[@]}" -q "$host_stage"/*.apk "$host:$remote_stage/"
"$ROOT/scripts/verify-appload-runtime.sh" --host "$host" --core-only --wait 0
ssh "${ssh_options[@]}" "$host" sh -s -- "$remote_stage" <<'REMOTE'
set -eu
stage=$1
for artifact in "$stage"/*.apk; do
  /home/root/.vellum/bin/vellum verify "$artifact"
done
REMOTE

runtime_guard() {
  if ! "$ROOT/scripts/verify-appload-runtime.sh" --host "$host" --core-only --wait 0; then
    printf '%s: runtime invariant failed; attempting guarded USB recovery\n' "$PROGRAM_NAME" >&2
    "$ROOT/scripts/recover-appload-runtime.sh" --core-only || true
    die 'runtime recovery is required before another package change'
  fi
  ssh "${ssh_options[@]}" "$host" sh -s -- "${baseline_manifests[@]}" <<'REMOTE' \
    || die 'an AppLoad manifest present before the transaction disappeared'
set -eu
for manifest do test -s "$manifest"; done
REMOTE
}

install_local_package() {
  local package=$1 version=$2
  ssh "${ssh_options[@]}" "$host" \
    "/home/root/.vellum/bin/vellum add '$remote_stage/$package-$version.apk'"
  runtime_guard
}

if $launcher_change; then
  adapter_backup=""
  if $preserve_extension; then
    adapter_backup="/home/root/.local/share/remarkable-reviewed-apps/appload.so.before-$launcher_version-$(date -u +%Y%m%dT%H%M%SZ)"
    ssh "${ssh_options[@]}" "$host" sh -s -- "$adapter_backup" <<'REMOTE'
set -eu
backup=$1
mkdir -p "${backup%/*}"
chmod 0700 "${backup%/*}"
cp /home/root/xovi/extensions.d/appload.so "$backup"
chmod 0600 "$backup"
REMOTE
    runtime_guard
  fi
  install_local_package "$launcher_id" "$launcher_version"
  if $preserve_extension; then
    ssh "${ssh_options[@]}" "$host" sh -s -- "$adapter_backup" <<'REMOTE'
set -eu
backup=$1
cp "$backup" /home/root/xovi/extensions.d/appload.so
chmod 0755 /home/root/xovi/extensions.d/appload.so
REMOTE
    runtime_guard
  fi
  "$ROOT/scripts/restart-appload-runtime.sh" --host "$host" --core-only
  snapshot="$(installed_snapshot)"
  [[ "$(installed_version "$launcher_id" "$snapshot")" == "$launcher_version" ]] \
    || die 'AppLoad version verification failed'
fi

for package in "${changes[@]}"; do
  install_local_package "$package" "${versions[$package]}"
  "$ROOT/scripts/restart-appload-runtime.sh" --host "$host" --core-only
  verify_app_files "$package"
  runtime_guard
done

ssh "${ssh_options[@]}" "$host" sh -s -- "$remote_stage" <<'REMOTE'
set -eu
stage=$1
case "$stage" in /tmp/remarkable-reviewed-apps-[0-9]*-[0-9]*) ;; *) exit 1 ;; esac
for artifact in "$stage"/*.apk; do test ! -e "$artifact" || rm -f -- "$artifact"; done
rmdir "$stage"
REMOTE
remote_stage=""
runtime_guard
for package in "${packages[@]}"; do verify_app_files "$package"; done
print_list
printf 'PASS  Reviewed Puzzles, NetSurf, and reMarkdown installation verified.\n'

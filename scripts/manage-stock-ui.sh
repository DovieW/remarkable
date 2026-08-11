#!/usr/bin/env bash

set -Eeuo pipefail

readonly PROGRAM_NAME="${0##*/}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
readonly MANIFEST="$ROOT/config/stock-ui.json"

host=remarkable-usb
backup_root="${REMARKABLE_BACKUP_DIR:-$HOME/remarkable-backups}"
dry_run=false
command_name="${1:-menu}"
if (($#)); then shift; fi

ssh_options=(
  -o BatchMode=yes
  -o ConnectTimeout=10
  -o StrictHostKeyChecking=yes
  -o PasswordAuthentication=no
  -o KbdInteractiveAuthentication=no
)

usage() {
  cat <<'EOF'
Manage the reviewed stock-UI improvements on a Paper Pure.

Usage:
  manage-stock-ui.sh menu [options]
  manage-stock-ui.sh list [options]
  manage-stock-ui.sh apply-defaults [options]
  manage-stock-ui.sh enable PACKAGE... [options]
  manage-stock-ui.sh disable PACKAGE... [options]

Options:
  --host remarkable-usb  Physical USB alias (default: remarkable-usb)
  --backup-root DIR      Verified backup parent
  --dry-run              Validate and print the transaction without changing it
  -h, --help             Show this help

The menu uses host-side fzf. Vellum remains the package source of truth. Each
transaction is constrained to config/stock-ui.json, uses exact reviewed
versions, and restarts Xovi only through the repository's USB safety helper.
EOF
}

die() { printf '%s: %s\n' "$PROGRAM_NAME" "$*" >&2; exit 1; }

requested=()
while (($#)); do
  case "$1" in
    --host) (($# >= 2)) || die '--host requires a value'; host=$2; shift 2 ;;
    --backup-root) (($# >= 2)) || die '--backup-root requires a value'; backup_root=$2; shift 2 ;;
    --dry-run) dry_run=true; shift ;;
    -h|--help) usage; exit 0 ;;
    --) shift; requested+=("$@"); break ;;
    -*) die "unknown option: $1" ;;
    *) requested+=("$1"); shift ;;
  esac
done

[[ -f "$MANIFEST" ]] || die 'stock UI manifest is missing'
[[ "$host" == remarkable-usb ]] || die 'stock UI changes require physical USB via remarkable-usb'
for tool in node ssh sha256sum; do command -v "$tool" >/dev/null || die "$tool is required"; done

declare -A versions labels descriptions groups defaults
while IFS=$'\t' read -r package version group default_enabled label description; do
  versions[$package]=$version
  groups[$package]=$group
  defaults[$package]=$default_enabled
  labels[$package]=$label
  descriptions[$package]=$description
done < <(node - "$MANIFEST" <<'NODE'
const data = require(process.argv[2]);
for (const item of data.packages) {
  console.log([item.id, item.version, item.group, item.default_enabled,
    item.label, item.description].join("\t"));
}
NODE
)

validate_package() {
  [[ -n "${versions[$1]+present}" ]] || die "package is not reviewed: $1"
}

identity="$(ssh "${ssh_options[@]}" "$host" \
  'printf "%s|%s|" "$(hostname)" "$(uname -m)"; sed -n '\''s/^IMG_VERSION="\(.*\)"/\1/p'\'' /etc/os-release')"
IFS='|' read -r platform architecture os_version <<<"$identity"
node - "$MANIFEST" "$platform" "$architecture" "$os_version" <<'NODE' \
  || die 'the connected device does not match the reviewed stock UI manifest'
const data = require(process.argv[2]);
const actual = process.argv.slice(3);
const expected = [data.device.platform, data.device.architecture, data.device.os];
process.exit(actual.every((value, index) => value === expected[index]) ? 0 : 1);
NODE

installed_snapshot() {
  ssh "${ssh_options[@]}" "$host" '/home/root/.vellum/bin/vellum list --installed'
}

is_expected_installed() {
  local package=$1 snapshot=$2
  grep -Fq "${package}-${versions[$package]} " <<<"$snapshot"
}

has_other_version() {
  local package=$1 snapshot=$2
  grep -Eq "^${package}-[0-9]" <<<"$snapshot" && ! is_expected_installed "$package" "$snapshot"
}

check_policy() {
  local package=$1 version=${versions[$1]}
  ssh "${ssh_options[@]}" "$host" sh -s -- "$package" "$version" <<'REMOTE'
set -eu
package=$1
version=$2
/home/root/.vellum/bin/vellum policy "$package" | grep -Fq "  $version:"
REMOTE
}

print_list() {
  local snapshot status package
  snapshot="$(installed_snapshot)"
  printf '%-10s  %-30s  %-12s  %s\n' STATUS PACKAGE GROUP DESCRIPTION
  while IFS= read -r package; do
    if is_expected_installed "$package" "$snapshot"; then
      status=enabled
    elif has_other_version "$package" "$snapshot"; then
      status=mismatch
    else
      status=disabled
    fi
    printf '%-10s  %-30s  %-12s  %s\n' \
      "$status" "$package" "${groups[$package]}" "${descriptions[$package]}"
  done < <(printf '%s\n' "${!versions[@]}" | sort)
}

select_menu() {
  command -v fzf >/dev/null || die 'fzf is required for the interactive menu'
  local action snapshot package status rows selection
  action="$(printf '%s\n' enable disable | fzf --height=8 --reverse --prompt='Stock UI action > ')" || exit 0
  snapshot="$(installed_snapshot)"
  rows=""
  while IFS= read -r package; do
    if is_expected_installed "$package" "$snapshot"; then status=enabled; else status=disabled; fi
    [[ "$action" == enable && "$status" == disabled ]] || \
      [[ "$action" == disable && "$status" == enabled ]] || continue
    rows+="${package}"$'\t'"${labels[$package]} — ${descriptions[$package]}"$'\n'
  done < <(printf '%s\n' "${!versions[@]}" | sort)
  [[ -n "$rows" ]] || { printf 'Nothing is currently available to %s.\n' "$action"; exit 0; }
  selection="$(printf '%s' "$rows" | fzf --multi --height=80% --reverse \
    --delimiter=$'\t' --with-nth=1,2 --prompt="$action stock UI > ")" || exit 0
  mapfile -t requested < <(cut -f1 <<<"$selection")
  command_name=$action
}

rollback_transaction() {
  local action=$1; shift
  local packages=("$@") specs=() package
  printf '%s: transaction verification failed; attempting rollback\n' "$PROGRAM_NAME" >&2
  if [[ "$action" == enable ]]; then
    ssh "${ssh_options[@]}" "$host" /home/root/.vellum/bin/vellum del "${packages[@]}" || true
  else
    for package in "${packages[@]}"; do specs+=("$package=${versions[$package]}"); done
    ssh "${ssh_options[@]}" "$host" /home/root/.vellum/bin/vellum add "${specs[@]}" || true
  fi
  "$ROOT/scripts/restart-appload-runtime.sh" --host "$host" || true
}

apply_transaction() {
  local action=$1; shift
  local candidates=("$@") snapshot package
  local changes=() specs=()
  snapshot="$(installed_snapshot)"
  for package in "${candidates[@]}"; do
    validate_package "$package"
    if has_other_version "$package" "$snapshot"; then
      die "$package is installed at an unreviewed version"
    fi
    if [[ "$action" == enable ]]; then
      is_expected_installed "$package" "$snapshot" && continue
      check_policy "$package" || die "$package=${versions[$package]} is unavailable in the signed Vellum index"
    else
      is_expected_installed "$package" "$snapshot" || continue
    fi
    changes+=("$package")
  done
  ((${#changes[@]})) || { printf 'No stock UI package changes are needed.\n'; return; }

  "$ROOT/scripts/verify-latest-backup.sh" --root "$backup_root" --os "$os_version"
  "$ROOT/scripts/verify-appload-runtime.sh" --host "$host" --wait 0

  printf '%s reviewed stock UI packages:\n' "${action^}"
  printf '  %s\n' "${changes[@]}"
  $dry_run && { printf 'Dry run complete; no tablet state was changed.\n'; return; }

  if [[ "$action" == enable ]]; then
    for package in "${changes[@]}"; do specs+=("$package=${versions[$package]}"); done
    ssh "${ssh_options[@]}" "$host" /home/root/.vellum/bin/vellum add "${specs[@]}"
  else
    ssh "${ssh_options[@]}" "$host" /home/root/.vellum/bin/vellum del "${changes[@]}"
  fi

  if ! "$ROOT/scripts/verify-appload-runtime.sh" --host "$host" --wait 0 || \
     ! "$ROOT/scripts/restart-appload-runtime.sh" --host "$host"; then
    rollback_transaction "$action" "${changes[@]}"
    die 'stock UI transaction was rolled back; inspect the tablet before retrying'
  fi
  printf 'PASS  Stock UI transaction and Xovi/AppLoad runtime verified.\n'
}

case "$command_name" in
  list) ((${#requested[@]} == 0)) || die 'list takes no package names'; print_list ;;
  menu) ((${#requested[@]} == 0)) || die 'menu takes no package names'; select_menu; apply_transaction "$command_name" "${requested[@]}" ;;
  apply-defaults)
    ((${#requested[@]} == 0)) || die 'apply-defaults takes no package names'
    mapfile -t requested < <(for package in "${!defaults[@]}"; do [[ "${defaults[$package]}" == true ]] && echo "$package"; done | sort)
    apply_transaction enable "${requested[@]}"
    ;;
  enable|disable)
    ((${#requested[@]})) || die "$command_name requires at least one package"
    apply_transaction "$command_name" "${requested[@]}"
    ;;
  -h|--help|help) usage ;;
  *) die "unknown command: $command_name" ;;
esac

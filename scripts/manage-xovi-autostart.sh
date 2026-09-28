#!/usr/bin/env bash

set -Eeuo pipefail

readonly PROGRAM_NAME="${0##*/}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
readonly ACTIVATE_SOURCE="$ROOT/deploy/tablet/xovi-autostart-activate.sh"
readonly UNIT_SOURCE="$ROOT/deploy/tablet/remarkable-xovi-autostart.service"
readonly REMOTE_BASE=/home/root/.local/share/remarkable-xovi-autostart
readonly UNIT_NAME=remarkable-xovi-autostart.service

command_name="${1:-status}"
if (($#)); then shift; fi
host=remarkable-usb
backup_root="${REMARKABLE_BACKUP_DIR:-$HOME/remarkable-backups}"
dry_run=false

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
Manage guarded Xovi/AppLoad startup across Paper Pure reboots.

Usage: manage-xovi-autostart.sh COMMAND [options]

Commands:
  status      Report installation, enablement, and current runtime mode
  install     Install, enable, and verify guarded startup
  enable      Enable an installed startup service
  disable     Disable future automatic startup; keep the current UI running
  uninstall   Remove the service and reviewed source; keep the current UI running

Options:
  --host remarkable-usb  Physical USB alias (default: remarkable-usb)
  --backup-root DIR      Verified backup parent
  --dry-run              Validate and describe the operation without changing it
  -h, --help             Show this help

The activation service starts Xovi only on the exact approved OS. It verifies
the core runtime and returns to stock xochitl if Xovi/AppLoad fails. Installation
modifies persistent /etc only after a current backup and only through USB.
EOF
}

die() { printf '%s: %s\n' "$PROGRAM_NAME" "$*" >&2; exit 1; }

while (($#)); do
  case "$1" in
    --host) (($# >= 2)) || die '--host requires a value'; host=$2; shift 2 ;;
    --backup-root) (($# >= 2)) || die '--backup-root requires a value'; backup_root=$2; shift 2 ;;
    --dry-run) dry_run=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
done

[[ "$host" == remarkable-usb ]] || die 'persistent Xovi changes require physical USB via remarkable-usb'
[[ -s "$ACTIVATE_SOURCE" && -s "$UNIT_SOURCE" ]] || die 'autostart deployment sources are missing'
for tool in ssh scp node; do command -v "$tool" >/dev/null || die "$tool is required"; done

identity="$(ssh "${ssh_options[@]}" "$host" \
  'printf "%s|%s|" "$(hostname)" "$(uname -m)"; sed -n '\''s/^IMG_VERSION="\(.*\)"/\1/p'\'' /etc/os-release')"
IFS='|' read -r platform architecture os_version <<<"$identity"
[[ "$platform" == imx93-tatsu && "$architecture" == aarch64 ]] || die 'target is not a Paper Pure'
node -e 'const c=require(process.argv[1]);process.exit(c.approved_os[process.argv[2]]?0:1)' \
  "$ROOT/config/compatibility.json" "$os_version" || die "OS $os_version is not approved"

remote_status() {
  ssh "${ssh_options[@]}" "$host" sh <<'REMOTE'
set -u
base=/home/root/.local/share/remarkable-xovi-autostart
if test -x "$base/activate" && test -s "$base/approved-os"; then echo installed=yes; else echo installed=no; fi
printf 'enabled='; if systemctl is-enabled --quiet remarkable-xovi-autostart.service 2>/dev/null; then echo yes; else echo no; fi
printf 'service='; systemctl is-active remarkable-xovi-autostart.service 2>/dev/null || true
pid=$(systemctl show --property MainPID --value xochitl.service)
printf 'runtime='
if test "$pid" -gt 1 && grep -Fq /home/root/xovi/xovi.so "/proc/$pid/maps" 2>/dev/null; then echo xovi-appload; else echo stock; fi
mount | grep ' on / '
REMOTE
}

verify_backup() {
  "$ROOT/scripts/verify-latest-backup.sh" --root "$backup_root" --os "$os_version"
}

install_home_sources() {
  local stage="/home/root/.remarkable-xovi-autostart-stage.$$.$RANDOM"
  ssh "${ssh_options[@]}" "$host" "mkdir -m 700 -p '$stage'"
  scp "${scp_options[@]}" -q "$ACTIVATE_SOURCE" "$UNIT_SOURCE" "$host:$stage/"
  ssh "${ssh_options[@]}" "$host" sh -s -- "$stage" "$REMOTE_BASE" "$os_version" <<'REMOTE'
set -eu
stage=$1
base=$2
os_version=$3
mkdir -p "$base"
chmod 0700 "$base"
cp "$stage/xovi-autostart-activate.sh" "$base/activate"
cp "$stage/remarkable-xovi-autostart.service" "$base/remarkable-xovi-autostart.service"
chmod 0700 "$base/activate"
chmod 0600 "$base/remarkable-xovi-autostart.service"
printf '%s\n' "$os_version" >"$base/approved-os"
chmod 0600 "$base/approved-os"
rm -rf "$stage"
REMOTE
}

install_persistent_unit() {
  ssh "${ssh_options[@]}" "$host" sh -s -- "$REMOTE_BASE" "$UNIT_NAME" <<'REMOTE'
set -eu
base=$1
unit=$2
mount_tool=/home/root/.vellum/bin/mount-rw
restore_tool=/home/root/.vellum/bin/mount-restore
test -x "$mount_tool" -a -x "$restore_tool"
"$mount_tool"
restore_root() { "$restore_tool"; }
trap restore_root EXIT INT TERM
cp "$base/$unit" "/etc/systemd/system/$unit"
chmod 0644 "/etc/systemd/system/$unit"
systemctl daemon-reload
systemctl enable "$unit"
restore_root
trap - EXIT INT TERM
mount | grep -Eq '^/dev/mmcblk0p[23] on / type ext4 \(ro[,]'
REMOTE
}

remove_persistent_unit() {
  ssh "${ssh_options[@]}" "$host" sh -s -- "$UNIT_NAME" <<'REMOTE'
set -eu
unit=$1
systemctl stop "$unit" 2>/dev/null || true
mount_tool=/home/root/.vellum/bin/mount-rw
restore_tool=/home/root/.vellum/bin/mount-restore
"$mount_tool"
restore_root() { "$restore_tool"; }
trap restore_root EXIT INT TERM
systemctl disable "$unit" 2>/dev/null || true
rm -f "/etc/systemd/system/$unit"
systemctl daemon-reload
restore_root
trap - EXIT INT TERM
mount | grep -Eq '^/dev/mmcblk0p[23] on / type ext4 \(ro[,]'
REMOTE
}

case "$command_name" in
  status)
    remote_status
    ;;
  install)
    verify_backup
    "$ROOT/scripts/verify-appload-runtime.sh" --host "$host" --wait 0
    if $dry_run; then
      printf 'Would install guarded Xovi startup source under encrypted /home.\n'
      printf 'Would install and enable %s in persistent /etc.\n' "$UNIT_NAME"
      exit 0
    fi
    install_home_sources
    "$ROOT/scripts/verify-appload-runtime.sh" --host "$host" --wait 0
    install_persistent_unit
    if ! ssh "${ssh_options[@]}" "$host" systemctl start "$UNIT_NAME" || \
       ! "$ROOT/scripts/verify-appload-runtime.sh" --host "$host" --wait 30; then
      remove_persistent_unit || true
      die 'autostart verification failed; the persistent unit was removed'
    fi
    remote_status
    ;;
  enable)
    verify_backup
    if $dry_run; then printf 'Would enable and start %s.\n' "$UNIT_NAME"; exit 0; fi
    install_persistent_unit
    ssh "${ssh_options[@]}" "$host" systemctl start "$UNIT_NAME"
    "$ROOT/scripts/verify-appload-runtime.sh" --host "$host" --wait 90
    ;;
  disable)
    verify_backup
    if $dry_run; then printf 'Would disable future automatic Xovi startup.\n'; exit 0; fi
    remove_persistent_unit
    "$ROOT/scripts/verify-appload-runtime.sh" --host "$host" --wait 0
    ;;
  uninstall)
    verify_backup
    if $dry_run; then printf 'Would remove the persistent unit and its reviewed /home source.\n'; exit 0; fi
    remove_persistent_unit
    ssh "${ssh_options[@]}" "$host" "rm -rf '$REMOTE_BASE'"
    "$ROOT/scripts/verify-appload-runtime.sh" --host "$host" --wait 0
    ;;
  -h|--help|help) usage ;;
  *) die "unknown command: $command_name" ;;
esac

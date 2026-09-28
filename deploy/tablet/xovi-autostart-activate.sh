#!/bin/sh

set -eu

readonly BASE=/home/root/.local/share/remarkable-xovi-autostart
readonly ALLOWED_OS="$BASE/approved-os"
readonly LOCK=/run/remarkable-xovi-autostart.lock

log() { printf 'remarkable-xovi-autostart: %s\n' "$*"; }

core_runtime_healthy() {
  test "$(hostname)" = imx93-tatsu || return 1
  test "$(uname -m)" = aarch64 || return 1
  test "$(systemctl is-active xochitl.service)" = active || return 1
  pid=$(systemctl show --property MainPID --value xochitl.service)
  test "$pid" -gt 1 || return 1
  tr '\0' '\n' <"/proc/$pid/environ" \
    | grep -qx 'LD_PRELOAD=/home/root/xovi/xovi.so' || return 1
  test -p /run/xovi-mb || return 1
  test -s /home/root/xovi/extensions.d/appload.so || return 1
  grep -Fq /home/root/xovi/extensions.d/appload.so "/proc/$pid/maps" || return 1
  for app in paperboard paperterm chat; do
    test -s "/home/root/xovi/exthome/appload/$app/manifest.json" || return 1
  done
  mount | grep -Eq '^/dev/mmcblk0p[23] on / type ext4 \(ro[,)]' || return 1
}

stock_runtime_healthy() {
  test "$(systemctl is-active xochitl.service)" = active || return 1
  pid=$(systemctl show --property MainPID --value xochitl.service)
  test "$pid" -gt 1 || return 1
  ! grep -Fq /home/root/xovi/xovi.so "/proc/$pid/maps"
}

wait_for_core_runtime() {
  remaining=90
  while test "$remaining" -gt 0; do
    core_runtime_healthy && return 0
    sleep 3
    remaining=$((remaining - 3))
  done
  return 1
}

if ! mkdir "$LOCK" 2>/dev/null; then
  log 'another activation is already running'
  exit 0
fi
trap 'rmdir "$LOCK" 2>/dev/null || true' EXIT INT TERM

test -s "$ALLOWED_OS" || { log 'approved OS record is missing'; exit 1; }
os_version=$(sed -n 's/^IMG_VERSION="\(.*\)"/\1/p' /etc/os-release)
grep -Fqx "$os_version" "$ALLOWED_OS" \
  || { log "OS $os_version is not approved; leaving the stock UI active"; exit 0; }
test -x /home/root/xovi/start -a -x /home/root/xovi/stock \
  || { log 'Xovi lifecycle scripts are unavailable'; exit 1; }

if core_runtime_healthy; then
  log 'Xovi/AppLoad is already healthy'
  exit 0
fi

systemctl is-active --quiet xochitl.service \
  || { log 'stock xochitl is not active; refusing an automatic restart'; exit 1; }

log 'starting Xovi/AppLoad'
systemctl reset-failed xochitl.service
/home/root/xovi/start

if wait_for_core_runtime; then
  log 'Xovi/AppLoad startup verified'
  exit 0
fi

log 'Xovi/AppLoad did not become healthy; rolling back to stock xochitl'
/home/root/xovi/stock || true
remaining=45
while test "$remaining" -gt 0; do
  stock_runtime_healthy && exit 1
  sleep 3
  remaining=$((remaining - 3))
done
log 'stock rollback also failed; physical USB recovery is required'
exit 1

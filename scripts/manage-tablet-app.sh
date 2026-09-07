#!/usr/bin/env bash
set -Eeuo pipefail
readonly ROOT="$(cd "$(dirname "$0")/.." && pwd)"
action="";app="";bundle="";dry_run=false
die(){ printf 'manage-tablet-app.sh: %s\n' "$*" >&2;exit 1; }
while (($#)); do
  case "$1" in
    install|rollback|disable|enable|uninstall) [[ -z "$action" ]] || die 'choose one action';action="$1";shift;;
    --app) app="$2";shift 2;;
    --bundle) bundle="$2";shift 2;;
    --dry-run) dry_run=true;shift;;
    -h|--help) printf 'Usage: manage-tablet-app.sh install|rollback|disable|enable|uninstall --app APP [--bundle DIR] [--dry-run]\nUSB only. Each action backs up user state, preserves previous binaries, verifies and rolls back on failure.\n';exit 0;;
    *) die "unknown argument: $1";;
  esac
done
[[ -n "$action" ]] || die 'action required'
case "$app" in chat|chat-diagnostic|paperterm|inkling|paper-arcade) ;;*)die 'unsupported app';;esac
[[ -n "$bundle" ]] || bundle="$ROOT/build/$app-tatsu"
[[ "$app" != chat-diagnostic || "$bundle" != "$ROOT/build/chat-diagnostic-tatsu" ]] || bundle="$ROOT/build/chat-diagnostic"
ssh_options=(-o BatchMode=yes -o StrictHostKeyChecking=yes -o PasswordAuthentication=no -o KbdInteractiveAuthentication=no -o ConnectTimeout=5)
remote(){ ssh "${ssh_options[@]}" remarkable-usb "$@"; }
verify(){ "$ROOT/scripts/verify-appload-runtime.sh" --host remarkable-usb "${verify_options[@]}"; }
verify_options=()
if [[ "$action" == disable || "$action" == uninstall || "$action" == enable ]]; then verify_options=(--allow-missing-app "$app");fi
if [[ "$action" == install ]]; then
  for file in manifest.json resources.rcc icon.png backend/entry; do
    [[ -s "$bundle/$file" && ! -L "$bundle/$file" ]] || die "missing or symlinked runtime file: $file"
  done
  node -e 'const m=require(process.argv[1]);if(m.id!==process.argv[2]||!m.loadsBackend||!m.supportsScaling)process.exit(1)' "$bundle/manifest.json" "$app" || die 'manifest mismatch'
  readelf -h "$bundle/backend/entry" | rg -q 'AArch64' || die 'backend architecture mismatch'
fi
remote 'test "$(id -u)" = 0 && test "$(hostname)" = imx93-tatsu && test "$(uname -m)" = aarch64 && grep -qx '\''IMG_VERSION="3.27.3.0"'\'' /etc/os-release' || die 'requires reviewed Paper Pure OS 3.27.3.0'
verify
remote sh -s -- "$app" <<'REMOTE'
set -eu
app=$1
! ps | grep -F "backend/entry /tmp/$app.sock" | grep -v grep >/dev/null || { echo "Close the target app before deployment." >&2;exit 1; }
for path in /home/root/xovi/exthome/appload /home/root/.local/share/tablet-app-deploy; do test ! -L "$path";done
test ! -L "/home/root/xovi/exthome/appload/$app"
REMOTE
if $dry_run; then
  remote sh -s -- "$action" "$app" <<'REMOTE'
set -eu
store="/home/root/.local/share/tablet-app-deploy/$2"
case "$1" in
 rollback) test -d "$store/previous" && test ! -L "$store/previous";;
 enable) test -d "$store/disabled" && test ! -L "$store/disabled";;
 disable|uninstall) test -d "/home/root/xovi/exthome/appload/$2";;
esac
REMOTE
  "$ROOT/scripts/backup.sh" --host remarkable-usb --include-app-state --dry-run
  printf 'Would %s %s through USB; preserve app data/key, restart, verify, and restore prior binaries on failure.\n' "$action" "$app"
  exit 0
fi
"$ROOT/scripts/backup.sh" --host remarkable-usb --include-app-state
before="$(remote 'find /home/root/xovi/exthome/appload -mindepth 2 -maxdepth 2 -type f -name "*manifest.json" | LC_ALL=C sort')"
stamp="$(date -u +%Y%m%dT%H%M%SZ)-$$"
remote_stage=""
local_stage="$(mktemp -d)"
cleanup(){
  # Exact mktemp paths only; failed/previous deployments and saves are retained.
  if [[ -n "$remote_stage" && "$remote_stage" == /home/root/.local/share/tablet-app-deploy/stage.* ]]; then
    remote sh -s -- "$remote_stage" <<'REMOTE' >/dev/null 2>&1 || true
set -eu
case "$1" in /home/root/.local/share/tablet-app-deploy/stage.*) test ! -L "$1";rm -rf -- "$1";;*)exit 1;;esac
REMOTE
  fi
  find "$local_stage" -mindepth 1 -delete;rmdir "$local_stage"
}
trap cleanup EXIT
remote_stage="$(remote 'umask 077;mkdir -p /home/root/.local/share/tablet-app-deploy;mktemp -d /home/root/.local/share/tablet-app-deploy/stage.XXXXXX')"
[[ "$remote_stage" =~ ^/home/root/.local/share/tablet-app-deploy/stage\.[A-Za-z0-9]+$ ]] || die 'unsafe remote staging path'
verify
if [[ "$action" == install ]]; then
  mkdir -p "$local_stage/runtime/backend"
  for file in manifest.json resources.rcc icon.png; do install -m 0644 "$bundle/$file" "$local_stage/runtime/$file";done
  install -m 0755 "$bundle/backend/entry" "$local_stage/runtime/backend/entry"
  for file in prompt.txt LICENSE NOTICE.md LICENSE.libvterm LICENSE.nerd-fonts.txt LICENSE.noto-cjk; do
    if [[ -f "$bundle/$file" ]]; then install -m 0644 "$bundle/$file" "$local_stage/runtime/$file";fi
  done
  if [[ "$app" == paperterm ]]; then
    mkdir -p "$local_stage/runtime/fonts"
    install -m 0644 "$bundle/fonts/NotoMonoNerdFontMono-Regular.ttf" "$local_stage/runtime/fonts/"
  fi
  (cd "$local_stage/runtime";find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum > "$local_stage/SHA256SUMS")
  install -m 0644 "$local_stage/SHA256SUMS" "$local_stage/runtime/SHA256SUMS"
  tar -C "$local_stage/runtime" -czf "$local_stage/runtime.tar.gz" .
  checksum="$(sha256sum "$local_stage/runtime.tar.gz" | cut -d' ' -f1)"
  scp -q "${ssh_options[@]}" "$local_stage/runtime.tar.gz" "remarkable-usb:$remote_stage/runtime.tar.gz"
  verify
  remote sh -s -- "$remote_stage" "$checksum" <<'REMOTE'
set -eu
test "$(sha256sum "$1/runtime.tar.gz" | cut -d' ' -f1)" = "$2"
mkdir "$1/runtime";tar -xzf "$1/runtime.tar.gz" -C "$1/runtime"
(cd "$1/runtime";sha256sum -c SHA256SUMS >/dev/null)
REMOTE
  verify
fi
# Store the exact prior target before activation. Never delete a save/config/key.
restore(){
  remote sh -s -- "$app" "$remote_stage" "$stamp" <<'REMOTE'
set -eu
app=$1;stage=$2;stamp=$3;target="/home/root/xovi/exthome/appload/$app";store="/home/root/.local/share/tablet-app-deploy/$app"
if test -d "$store/before-$stamp";then
  if test -d "$target";then mv "$target" "$store/failed-$stamp";fi
  mv "$store/before-$stamp" "$target"
elif test ! -f "$stage/had-target" && test -f "$stage/activating" && test -d "$target";then
  mv "$target" "$store/failed-$stamp"
fi
REMOTE
  "$ROOT/scripts/restart-appload-runtime.sh" --host remarkable-usb --allow-missing-app "$app"
}
trap 'trap - ERR; restore || true' ERR
remote sh -s -- "$action" "$app" "$remote_stage" "$stamp" <<'REMOTE'
set -eu
action=$1;app=$2;stage=$3;stamp=$4
target="/home/root/xovi/exthome/appload/$app"
store="/home/root/.local/share/tablet-app-deploy/$app"
test ! -L "$store";mkdir -p "$store";chmod 0700 "$store"
case "$action" in
 install) source="$stage/runtime";;
 rollback) source="$store/previous";;
 enable) source="$store/disabled";;
 disable|uninstall) source="";test -d "$target";;
 *)exit 1;;
esac
test -z "$source" || { test -d "$source";test ! -L "$source"; }
if test -d "$target";then touch "$stage/had-target";fi
touch "$stage/activating"
if test -d "$target";then mv "$target" "$store/before-$stamp";fi
if test -n "$source";then mv "$source" "$target";fi
printf '%s\n' "$store/before-$stamp" > "$stage/prior"
REMOTE
# A failed invariant or restart restores exactly the previous target; even a
# failed first install returns to the original no-app state.
if ! verify || ! "$ROOT/scripts/restart-appload-runtime.sh" --host remarkable-usb "${verify_options[@]}"; then
  restore || die 'rollback attempted; USB runtime repair still needed'
  die 'deployment failed verification and was rolled back'
fi
after="$(remote 'find /home/root/xovi/exthome/appload -mindepth 2 -maxdepth 2 -type f -name "*manifest.json" | LC_ALL=C sort')"
while IFS= read -r manifest; do
  [[ -n "$manifest" ]] || continue
  [[ "$manifest" != "/home/root/xovi/exthome/appload/$app/"* ]] || continue
  if ! printf '%s\n' "$after" | grep -Fxq "$manifest";then restore;die 'another AppLoad manifest disappeared; rolled back';fi
done <<<"$before"
if [[ "$action" == install ]];then
  if ! remote "cd /home/root/xovi/exthome/appload/$app && sha256sum -c SHA256SUMS >/dev/null";then restore;die 'installed checksum mismatch; rolled back';fi
fi
trap - ERR
remote sh -s -- "$app" "$action" "$stamp" <<'REMOTE'
set -eu
store="/home/root/.local/share/tablet-app-deploy/$1";action=$2;stamp=$3
if test -d "$store/before-$stamp";then
  destination=previous
  case "$action" in disable)destination=disabled;;uninstall)destination="removed-$stamp";;esac
  if test -d "$store/$destination";then mv "$store/$destination" "$store/older-$stamp";fi
  mv "$store/before-$stamp" "$store/$destination"
fi
REMOTE
verify
cleanup
remote_stage="";trap - EXIT
printf 'Verified %s: %s. Previous binaries and all user state were preserved.\n' "$action" "$app"

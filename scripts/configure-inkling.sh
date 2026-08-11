#!/usr/bin/env bash

set -Eeuo pipefail

readonly PROGRAM_NAME="${0##*/}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
host="${REMARKABLE_HOST:-remarkable-usb}"
key_file=""
dry_run=false

die() { printf '%s: %s\n' "$PROGRAM_NAME" "$*" >&2; exit 1; }
usage() { printf 'Usage: %s --key-file FILE [--host remarkable-usb] [--dry-run]\n' "$PROGRAM_NAME"; }
while (($#)); do
  case "$1" in
    --host) (($# >= 2)) || die '--host requires a value'; host=$2; shift 2 ;;
    --key-file) (($# >= 2)) || die '--key-file requires a value'; key_file=$2; shift 2 ;;
    --dry-run) dry_run=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
done
[[ -n "$key_file" ]] || die '--key-file is required'
[[ -f "$key_file" && ! -L "$key_file" && -s "$key_file" ]] || die 'key file must be a nonempty regular file, not a symlink'
[[ $(stat -c %u "$key_file") == "$(id -u)" ]] || die 'key file must be owned by the current user'
mode=$(stat -c %a "$key_file")
(( (8#$mode & 077) == 0 )) || die 'key file must not be accessible by group or other users'
size=$(stat -c %s "$key_file")
(( size >= 32 && size <= 511 )) || die 'key file has an unexpected size'

identity="$(ssh -o BatchMode=yes -o ConnectTimeout=10 "$host" 'printf "%s|%s|" "$(hostname)" "$(uname -m)"; sed -n '\''s/^IMG_VERSION="\(.*\)"/\1/p'\'' /etc/os-release')"
IFS='|' read -r platform architecture os_version <<<"$identity"
[[ $platform == imx93-tatsu && $architecture == aarch64 ]] || die 'target is not a Paper Pure'
node -e 'const c=require(process.argv[1]);process.exit(c.approved_os[process.argv[2]]?0:1)' "$ROOT/config/compatibility.json" "$os_version" \
  || die "OS $os_version is not approved"
ssh -o BatchMode=yes -o ConnectTimeout=10 "$host" 'test -s /home/root/xovi/exthome/appload/inkling/manifest.json' \
  || die 'deploy Inkling before configuring its key'
if $dry_run; then
  printf 'Inkling key configuration dry run passed for Paper Pure OS %s.\n' "$os_version"
  exit 0
fi

temporary="/home/root/.inkling-key.$$"
trap 'ssh -o BatchMode=yes "$host" "rm -f -- $temporary" >/dev/null 2>&1 || true' EXIT
scp -q -o BatchMode=yes -- "$key_file" "$host:$temporary"
ssh -o BatchMode=yes "$host" sh -s -- "$temporary" <<'REMOTE'
set -eu
source=$1
test -f "$source" && test ! -L "$source"
size=$(stat -c %s "$source")
test "$size" -ge 32 && test "$size" -le 511
mkdir -p /home/root/.config/inkling
chmod 0700 /home/root/.config/inkling
chmod 0600 "$source"
mv "$source" /home/root/.config/inkling/openai-api-key
chmod 0600 /home/root/.config/inkling/openai-api-key
REMOTE
trap - EXIT
"$ROOT/scripts/verify-appload-runtime.sh" --host "$host" --wait 0
printf 'Inkling OpenAI credential installed without displaying it.\n'

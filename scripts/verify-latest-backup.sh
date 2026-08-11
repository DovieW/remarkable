#!/usr/bin/env bash

set -Eeuo pipefail

readonly PROGRAM_NAME="${0##*/}"
backup_root="${REMARKABLE_BACKUP_DIR:-$HOME/remarkable-backups}"
os_version=""
max_age_days=7
quiet=false

usage() {
  cat <<'EOF'
Verify the newest local Paper Pure backup before a tablet change.

Usage: verify-latest-backup.sh --os VERSION [options]

Options:
  --root DIRECTORY   Backup parent (default: ~/remarkable-backups)
  --max-age DAYS     Maximum accepted age (default: 7)
  --quiet            Print only failures
  -h, --help         Show this help
EOF
}

die() { printf '%s: %s\n' "$PROGRAM_NAME" "$*" >&2; exit 1; }

while (($#)); do
  case "$1" in
    --os) (($# >= 2)) || die '--os requires a value'; os_version=$2; shift 2 ;;
    --root) (($# >= 2)) || die '--root requires a value'; backup_root=$2; shift 2 ;;
    --max-age) (($# >= 2)) || die '--max-age requires a value'; max_age_days=$2; shift 2 ;;
    --quiet) quiet=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
done

[[ -n "$os_version" ]] || die '--os is required'
[[ "$max_age_days" =~ ^[0-9]+$ ]] || die '--max-age must be a nonnegative integer'
[[ -d "$backup_root" ]] || die "backup directory is unavailable: $backup_root"

shopt -s nullglob
backups=("${backup_root%/}/paper-pure-${os_version}-"*)
((${#backups[@]})) || die "no Paper Pure $os_version backup exists under $backup_root"
latest="${backups[-1]}"
[[ -d "$latest" && -f "$latest/SHA256SUMS" && -f "$latest/README.txt" ]] \
  || die 'latest backup is incomplete'
find "$latest" -maxdepth 0 -mtime "-$((max_age_days + 1))" -print -quit | grep -q . \
  || die "latest backup is older than $max_age_days days"
grep -Fqx "OS image: $os_version" "$latest/README.txt" \
  || die 'latest backup records a different OS image'
(cd "$latest" && sha256sum -c SHA256SUMS >/dev/null) \
  || die 'latest backup checksum verification failed'

$quiet || printf 'PASS  Latest Paper Pure %s backup is current and checksum-verified.\n' "$os_version"

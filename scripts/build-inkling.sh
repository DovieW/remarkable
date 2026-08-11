#!/usr/bin/env bash

set -Eeuo pipefail

readonly PROGRAM_NAME="${0##*/}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
sdk_root="${REMARKABLE_SDK_ROOT:-$HOME/.local/share/remarkable-sdk/tatsu-3.27.0.97}"
build_directory="${INKLING_BUILD_DIR:-$ROOT/build/inkling-tatsu}"
clean=false

die() { printf '%s: %s\n' "$PROGRAM_NAME" "$*" >&2; exit 1; }
while (($#)); do
  case "$1" in
    --sdk-root) (($# >= 2)) || die '--sdk-root requires a value'; sdk_root=$2; shift 2 ;;
    --clean) clean=true; shift ;;
    -h|--help) printf 'Usage: %s [--sdk-root DIRECTORY] [--clean]\n' "$PROGRAM_NAME"; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
done

mapfile -t environments < <(find "$sdk_root" -maxdepth 1 -type f -name 'environment-setup-*' -print)
(( ${#environments[@]} == 1 )) || die "expected one SDK environment file under $sdk_root"
if command -v rsvg-convert >/dev/null; then
  icon_renderer=rsvg
elif command -v ffmpeg >/dev/null; then
  icon_renderer=ffmpeg
else
  die 'rsvg-convert or ffmpeg is required to render the icon'
fi
$clean && rm -rf "$build_directory"
# shellcheck disable=SC1090
source "${environments[0]}"
export LANG=en_US.utf8 LC_ALL=en_US.utf8
mkdir -p "$build_directory/backend"
(cd "$ROOT/src/inkling" && "$OECORE_NATIVE_SYSROOT/usr/libexec/rcc" --binary -o "$build_directory/resources.rcc" application.qrc)
install -m 0644 "$ROOT/src/inkling/packaging/manifest.json" "$build_directory/manifest.json"
install -m 0644 "$ROOT/src/inkling/prompt.txt" "$build_directory/prompt.txt"
if [[ $icon_renderer == rsvg ]]; then
  rsvg-convert --width 100 --height 100 --output "$build_directory/icon.png" "$ROOT/src/inkling/packaging/icon.svg"
else
  ffmpeg -loglevel error -i "$ROOT/src/inkling/packaging/icon.svg" -vf scale=100:100 -frames:v 1 "$build_directory/icon.png"
fi
read -r -a compiler <<<"$CC"
read -r -a json_c_cflags <<<"$(pkg-config --cflags json-c)"
read -r -a cairo_cflags <<<"$(pkg-config --cflags cairo)"
read -r -a cairo_libs <<<"$(pkg-config --libs cairo)"
"${compiler[@]}" -std=c11 -Os -Wall -Wextra -Werror "${json_c_cflags[@]}" "${cairo_cflags[@]}" \
  "$ROOT/src/inkling/backend/inkling-backend.c" -lcurl -ljson-c -lpthread "${cairo_libs[@]}" \
  -o "$build_directory/backend/entry"
for required in manifest.json resources.rcc icon.png prompt.txt backend/entry; do
  [[ -s "$build_directory/$required" ]] || die "Inkling bundle is incomplete: $required"
done
printf 'Inkling AppLoad bundle complete: %s\n' "$build_directory"

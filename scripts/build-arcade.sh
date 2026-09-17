#!/usr/bin/env bash
set -Eeuo pipefail
readonly ROOT="$(cd "$(dirname "$0")/.." && pwd)"
sdk_root="$(printenv REMARKABLE_SDK_ROOT || true)"
[[ -n "$sdk_root" ]] || sdk_root="$HOME/.local/share/remarkable-sdk/tatsu-3.27.0.97"
output="$ROOT/build/paper-arcade-tatsu"
while (($#)); do
  case "$1" in
    --sdk-root) sdk_root="$2";shift 2;;
    --clean) shift;; # Every output is regenerated; no recursive deletion required.
    --output) output="$2";shift 2;;
    *) printf 'Usage: build-arcade.sh [--sdk-root DIR] [--clean] [--output DIR]\n' >&2;exit 2;;
  esac
done
[[ "$output" == "$ROOT/build/"* && "$output" != *"/../"* ]] || { echo 'Output must be beneath repository build/' >&2;exit 1; }
mapfile -t environments < <(find "$sdk_root" -maxdepth 1 -type f -name 'environment-setup-*' -print)
(( ${#environments[@]} == 1 )) || exit 1
# shellcheck disable=SC1090
source "${environments[0]}"
export LANG=C.utf8 LC_ALL=C.utf8
mkdir -p "$output/backend"
node "$ROOT/scripts/build-tech-origins.mjs"
"$OECORE_NATIVE_SYSROOT/usr/libexec/rcc" -name tech_origins "$ROOT/src/paper-arcade/content/tech-origins.qrc" -o "$output/tech-origins-resource.cpp"
(cd "$ROOT/src/paper-arcade" && "$OECORE_NATIVE_SYSROOT/usr/libexec/rcc" --binary --format-version 1 -o "$output/resources.rcc" application.qrc)
read -r -a compiler <<<"$CXX"
read -r -a qt_flags <<<"$(pkg-config --cflags Qt6Core)"
read -r -a qt_libs <<<"$(pkg-config --libs Qt6Core)"
"${compiler[@]}" -std=c++17 -Os -Wall -Wextra -Werror -fPIC "${qt_flags[@]}" \
  "$ROOT/src/paper-arcade/backend/main.cpp" "$ROOT/src/paper-arcade/backend/ArcadeEngine.cpp" \
  "$ROOT/src/paper-arcade/backend/Konquest.cpp" "$ROOT/src/paper-arcade/backend/AiClient.cpp" \
  "$ROOT/src/paper-arcade/backend/OutwitStories.cpp" \
  "$ROOT/src/paper-arcade/backend/TechOrigins.cpp" "$output/tech-origins-resource.cpp" \
  "$ROOT/src/paper-arcade/backend/Hollowkeep.cpp" "$ROOT/src/paper-arcade/backend/Ironbound.cpp" "$ROOT/src/paper-arcade/backend/Hearthlands.cpp" \
  "$ROOT/src/paper-arcade/backend/Solitaire.cpp" "$ROOT/src/paper-arcade/backend/Mahjong.cpp" "$ROOT/src/paper-arcade/backend/Yahtzee.cpp" \
  "${qt_libs[@]}" -lcurl -lpthread -o "$output/backend/entry"
install -m 0644 "$ROOT/src/paper-arcade/packaging/manifest.json" "$ROOT/src/paper-arcade/packaging/icon.png" \
  "$ROOT/src/paper-arcade/LICENSE" "$ROOT/src/paper-arcade/NOTICE.md" "$ROOT/src/paper-arcade/LICENSE.noto-cjk" "$output/"
printf 'Paper Arcade native AppLoad bundle built: %s\n' "$output"

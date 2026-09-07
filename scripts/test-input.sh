#!/usr/bin/env bash
set -Eeuo pipefail
readonly ROOT="$(cd "$(dirname "$0")/.." && pwd)"
runner="$(printenv QMLTESTRUNNER || true)"
[[ -n "$runner" ]] || runner=/usr/lib/qt6/bin/qmltestrunner
[[ -x "$runner" ]] || { printf 'Qt Quick Test runner is required: %s\n' "$runner" >&2; exit 1; }
QT_QPA_PLATFORM=offscreen QSG_RHI_BACKEND=software QML_DISABLE_DISK_CACHE=1 \
  "$runner" -input "$ROOT/tests/qml/tst_input.qml"
mkdir -p "$ROOT/build/input-qa"
/usr/lib/qt6/libexec/moc "$ROOT/src/shared/native/TextNavigation.h" -o "$ROOT/build/input-qa/moc-TextNavigation.cpp"
c++ -std=c++17 -Wall -Wextra -Werror $(pkg-config --cflags Qt6Core) \
  "$ROOT/tests/native/test-navigation.cpp" "$ROOT/build/input-qa/moc-TextNavigation.cpp" \
  $(pkg-config --libs Qt6Core) -o "$ROOT/build/input-qa/test-navigation"
"$ROOT/build/input-qa/test-navigation"

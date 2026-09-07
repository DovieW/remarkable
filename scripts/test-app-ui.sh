#!/usr/bin/env bash
set -Eeuo pipefail
readonly ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p build/inkling-qa build/paperterm-qa
install -m 0644 src/inkling/qml/Main.qml build/inkling-qa/
install -m 0644 src/paperterm/qml/Main.qml src/shared/qml/OnScreenKeyboard.qml build/paperterm-qa/
QT_QPA_PLATFORM=offscreen QSG_RHI_BACKEND=software QML_DISABLE_DISK_CACHE=1 \
    /usr/lib/qt6/bin/qmltestrunner -import tests/qml/imports -input tests/qml/tst_apps.qml

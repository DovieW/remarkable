#!/usr/bin/env bash
set -Eeuo pipefail
readonly ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
scripts/build-chat.sh --clean
scripts/build-chat.sh --diagnostic --clean
bash scripts/test-input.sh
mkdir -p build/input-qa
install -m 0644 src/chat/qml/Main.qml src/shared/qml/OnScreenKeyboard.qml src/shared/qml/TextComposer.qml build/input-qa/
QT_QPA_PLATFORM=offscreen QSG_RHI_BACKEND=software QML_DISABLE_DISK_CACHE=1 \
    /usr/lib/qt6/bin/qmltestrunner -import tests/qml/imports -input tests/qml/tst_chat.qml
cc -std=c11 -Wall -Wextra -Werror -Ibuild/host-dev/usr/include -Ibuild/host-dev/usr/include/x86_64-linux-gnu \
    tests/native/test-chat.c -l:libjson-c.so.5 -l:libcurl.so.4 -lpthread -o build/input-qa/test-chat
build/input-qa/test-chat
printf 'Chat production and isolated diagnostic builds, QML behavior, and native tests passed.\n'

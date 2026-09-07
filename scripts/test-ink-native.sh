#!/usr/bin/env bash
set -Eeuo pipefail
readonly ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p build/input-qa
/usr/lib/qt6/libexec/moc src/inkling/native/InkSurface.h -o build/input-qa/moc-InkSurface.cpp
c++ -std=c++17 -O2 -Wall -Wextra -Werror $(pkg-config --cflags Qt6Quick) tests/native/test-ink.cpp \
    build/input-qa/moc-InkSurface.cpp $(pkg-config --libs Qt6Quick) -o build/input-qa/test-ink
QT_QPA_PLATFORM=offscreen build/input-qa/test-ink

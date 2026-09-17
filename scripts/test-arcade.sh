#!/usr/bin/env bash
set -Eeuo pipefail
readonly ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p build/arcade-qa
node scripts/build-tech-origins.mjs
/usr/lib/qt6/libexec/rcc -name tech_origins src/paper-arcade/content/tech-origins.qrc -o build/arcade-qa/tech-origins-resource.cpp
classic_sources=(src/paper-arcade/backend/Solitaire.cpp src/paper-arcade/backend/Mahjong.cpp src/paper-arcade/backend/Yahtzee.cpp)
classic_sources+=(src/paper-arcade/backend/TechOrigins.cpp build/arcade-qa/tech-origins-resource.cpp)
c++ -std=c++17 -O2 -Wall -Wextra -Werror $(pkg-config --cflags Qt6Core) \
    tests/native/test-classics.cpp "${classic_sources[@]}" $(pkg-config --libs Qt6Core) -o build/arcade-qa/test-classics
build/arcade-qa/test-classics
build/arcade-qa/test-classics --fixture > build/arcade-qa/classic-fixture.json
c++ -std=c++17 -O2 -Wall -Wextra -Werror $(pkg-config --cflags Qt6Core) \
    tests/native/test-arcade.cpp "${classic_sources[@]}" src/paper-arcade/backend/Konquest.cpp src/paper-arcade/backend/ArcadeEngine.cpp \
    src/paper-arcade/backend/OutwitStories.cpp \
    src/paper-arcade/backend/Hollowkeep.cpp src/paper-arcade/backend/Ironbound.cpp src/paper-arcade/backend/Hearthlands.cpp \
    $(pkg-config --libs Qt6Core) -o build/arcade-qa/test-arcade
build/arcade-qa/test-arcade
c++ -std=c++17 -O2 -Wall -Wextra -Werror $(pkg-config --cflags Qt6Core) \
    tests/native/test-tech-origins.cpp "${classic_sources[@]}" src/paper-arcade/backend/Konquest.cpp src/paper-arcade/backend/ArcadeEngine.cpp \
    src/paper-arcade/backend/OutwitStories.cpp src/paper-arcade/backend/Hollowkeep.cpp src/paper-arcade/backend/Ironbound.cpp src/paper-arcade/backend/Hearthlands.cpp \
    $(pkg-config --libs Qt6Core) -o build/arcade-qa/test-tech-origins
build/arcade-qa/test-tech-origins
build/arcade-qa/test-tech-origins --fixture > build/arcade-qa/origins-fixture.json
c++ -std=c++17 -O2 -Wall -Wextra -Werror $(pkg-config --cflags Qt6Core) \
    tests/native/test-offline-games.cpp "${classic_sources[@]}" src/paper-arcade/backend/Konquest.cpp src/paper-arcade/backend/ArcadeEngine.cpp \
    src/paper-arcade/backend/OutwitStories.cpp src/paper-arcade/backend/Hollowkeep.cpp \
    src/paper-arcade/backend/Ironbound.cpp src/paper-arcade/backend/Hearthlands.cpp \
    $(pkg-config --libs Qt6Core) -o build/arcade-qa/test-offline-games
build/arcade-qa/test-offline-games
build/arcade-qa/test-offline-games --fixture > build/arcade-qa/offline-fixture.json
c++ -std=c++17 -O2 -Wall -Wextra -Werror $(pkg-config --cflags Qt6Core) \
    tests/native/test-outwit-stories.cpp "${classic_sources[@]}" src/paper-arcade/backend/Konquest.cpp \
    src/paper-arcade/backend/ArcadeEngine.cpp src/paper-arcade/backend/OutwitStories.cpp \
    src/paper-arcade/backend/Hollowkeep.cpp src/paper-arcade/backend/Ironbound.cpp src/paper-arcade/backend/Hearthlands.cpp \
    $(pkg-config --libs Qt6Core) -o build/arcade-qa/test-outwit-stories
build/arcade-qa/test-outwit-stories
build/arcade-qa/test-outwit-stories --fixture > build/arcade-qa/story-fixture.json
c++ -std=c++17 -O2 -Wall -Wextra -Werror $(pkg-config --cflags Qt6Core) \
    -Ibuild/host-dev/usr/include/x86_64-linux-gnu tests/native/test-arcade-ai.cpp src/paper-arcade/backend/AiClient.cpp \
    $(pkg-config --libs Qt6Core) -l:libcurl.so.4 -o build/arcade-qa/test-arcade-ai
build/arcade-qa/test-arcade-ai
c++ -std=c++17 -O2 -Wall -Wextra -Werror $(pkg-config --cflags Qt6Core) \
    -Ibuild/host-dev/usr/include/x86_64-linux-gnu src/paper-arcade/backend/*.cpp build/arcade-qa/tech-origins-resource.cpp \
    $(pkg-config --libs Qt6Core) -l:libcurl.so.4 -lpthread -o build/arcade-qa/backend
build/arcade-qa/backend --fixture > build/arcade-qa/fixture.json
c++ -std=c++17 -O2 -Wall -Wextra -Werror -DARCADE_TESTING $(pkg-config --cflags Qt6Core) \
    -Ibuild/host-dev/usr/include/x86_64-linux-gnu src/paper-arcade/backend/main.cpp \
    src/paper-arcade/backend/Konquest.cpp src/paper-arcade/backend/ArcadeEngine.cpp tests/native/arcade-fake-ai.cpp "${classic_sources[@]}" \
    src/paper-arcade/backend/OutwitStories.cpp \
    src/paper-arcade/backend/Hollowkeep.cpp src/paper-arcade/backend/Ironbound.cpp src/paper-arcade/backend/Hearthlands.cpp \
    $(pkg-config --libs Qt6Core) -l:libcurl.so.4 -lpthread -o build/arcade-qa/backend-test
c++ -std=c++17 -O2 -Wall -Wextra -Werror $(pkg-config --cflags Qt6Core) tests/native/test-arcade-ipc.cpp \
    $(pkg-config --libs Qt6Core) -o build/arcade-qa/test-arcade-ipc
timeout 30 build/arcade-qa/test-arcade-ipc
install -m 0644 src/paper-arcade/qml/*.qml src/paper-arcade/qml/*.js src/shared/qml/OnScreenKeyboard.qml src/shared/qml/TextComposer.qml build/arcade-qa/
mkdir -p build/arcade-qa/assets
mkdir -p build/arcade-qa/tech-origins
install -m 0644 build/tech-origins/catalog.json build/arcade-qa/tech-origins/
install -m 0644 src/paper-arcade/qml/assets/MahjongCJK.otf build/arcade-qa/assets/
for suite in tests/qml/tst_arcade.qml tests/qml/tst_arcade_polish.qml tests/qml/tst_offline_games.qml tests/qml/tst_classics.qml tests/qml/tst_tech_origins.qml; do
    QT_QPA_PLATFORM=offscreen QSG_RHI_BACKEND=software QML_DISABLE_DISK_CACHE=1 QML_XHR_ALLOW_FILE_READ=1 \
        /usr/lib/qt6/bin/qmltestrunner -import tests/qml/imports -input "$suite"
done

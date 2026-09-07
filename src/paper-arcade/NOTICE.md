# Paper Arcade source and licenses

Paper Arcade is GPL-2.0-or-later. It comes without warranty. See LICENSE.

Space Conquest adapts the fleet arrival, battle and normal computer-player
algorithms from KDE Konquest **v26.08.0**:
https://github.com/KDE/konquest/tree/v26.08.0

Upstream files: src/game.cpp, src/map/map.cc, src/planet.cc, src/fleet.cc,
src/players/ai/default/default.cpp. Copyright 2003 Russell Steffen and
Stephan Zehetner; 2006 Dmitry Suzdalev, Inge Wallin and Pierre Ducroquet.
Their GPL notices are retained in Konquest.cpp.

Changes: standalone Qt Core data engine, deterministic stored RNG, fixed
12-planet/three-player setup, editable pre-turn orders, configurable starting
garrisons (20 ships in Frontier), visible fleet routes, integer percentage rolls, save validation,
bounded ship counts, no KDE GUI or upstream graphics. Neutral production is
off. Starting home worlds are separated by at least four grid squares.

Paper Alchemy uses original recipes and presentation; inspired by the
combine-two-things genre. Outwit uses six original scenarios: three rule-based
puzzles and three character-driven conversations. Its conversation-game
inspiration is CivAI's We Need to Talk (https://civai.org/p/talk-explainer).
No CivAI dialogue, assets or code is bundled. Shared keyboard/editor code
retains the repository's original license.
The element icons, abstract discovery specimens, and scene vignettes in version
0.3 and 0.4 are original programmatic line art. No external artwork or icon font is used.
The nine illustrated game covers introduced in 0.6.1 are also original
programmatic vector artwork, distributed under the application's GPL license.

Distribute this directory, the included shared QML components, build scripts,
and all modifications as corresponding source alongside binary releases.

Hollowkeep, Ironbound, and Hearthlands (0.5) use original code, rules/content,
and programmatic artwork under this same license. Genre inspirations:

- Slay the Spire: https://www.megacrit.com/press-kits/slay-the-spire/
- Into the Breach: https://www.subsetgames.com/itb.html
- Dorfromantik: https://www.toukana.com/dorfromantik

No code, commercial artwork, card text, names of characters, music, or other
assets from those games are bundled. These are not ports or official versions.

Solitaire, Mahjong Solitaire, and Yahtzee (0.6) are original implementations of
classic rules, not official or endorsed products. References:

- Klondike: https://docs.kde.org/stable_kf6/en/kpat/kpat/rules-specific.html
- Mahjong Solitaire: https://docs.kde.org/stable_kf6/en/kmahjongg/kmahjongg/rules.html
- Yahtzee: https://instructions.hasbro.com/api/download/C2406_en-us_yahtzee.pdf

No code, logos, scorecard artwork, or instruction prose from those sources is
bundled. Card suits, pips, dice, tile ornaments, and the Turtle geometry are
drawn locally. YAHTZEE is a Hasbro trademark.

Traditional tile characters use a renamed subset of Noto Serif CJK TC Bold
2.003, copyright 2017-2024 Adobe, under the SIL Open Font License 1.1.
See LICENSE.noto-cjk. The source-font checksum, subset characters, and reproducible
generation recipe are in tools/subset-mahjong-font.py (fontTools 4.61.1).
The bundled font is 9,868 bytes; SHA-256:
053b887a15aa1fc253ac04c3f093c87669c8e632204b75515d4d47d30b194f7f

#!/usr/bin/env python3
"""Mechanically generate the bundled tile-face font from Noto Serif CJK TC Bold.

Requires fontTools. Input: NotoSerifCJK-Bold.ttc, font number 3 (Traditional
Chinese). Source: https://github.com/notofonts/noto-cjk/tree/main/Serif
No network access, system font installation, or tablet writes.
"""
import argparse
import hashlib
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("input", type=Path)
parser.add_argument("output", type=Path)
args = parser.parse_args()
if args.input.resolve() == args.output.resolve():
    raise SystemExit("The source font must not be overwritten")
if hashlib.sha256(args.input.read_bytes()).hexdigest() != "1505ee3b9c0890fae6302ee0e9c6fd74d690f4a55a6ace1d9944f3f6352d622d":
    raise SystemExit("Expected the reviewed Noto Serif CJK Bold 2.003 collection")
font = TTFont(args.input, fontNumber=3, recalcTimestamp=False)
if font["name"].getDebugName(1) != "Noto Serif CJK TC":
    raise SystemExit("Expected Noto Serif CJK TC at collection index 3")
options = subset.Options()
options.name_IDs = [0, 1, 2, 3, 4, 5, 6, 13, 14, 16, 17]
options.layout_features = []
subsetter = subset.Subsetter(options=options)
subsetter.populate(text="一二三四五六七八九萬東南西北中發春夏秋冬梅蘭菊竹")
subsetter.subset(font)
names = {1: "Paper Arcade Mahjong", 2: "Bold", 3: "PaperArcadeMahjong-Bold",
         4: "Paper Arcade Mahjong Bold", 6: "PaperArcadeMahjong-Bold",
         16: "Paper Arcade Mahjong", 17: "Bold"}
for name_id, value in names.items():
    font["name"].removeNames(nameID=name_id)
    font["name"].setName(value, name_id, 3, 1, 0x409)
if "CFF " in font:
    cff = font["CFF "].cff
    cff.fontNames[0] = "PaperArcadeMahjong-Bold"
    cff.topDictIndex[0].FamilyName = "Paper Arcade Mahjong"
    cff.topDictIndex[0].FullName = "Paper Arcade Mahjong Bold"
args.output.parent.mkdir(parents=True, exist_ok=True)
font.save(args.output)
print(f"Generated {args.output.name}: {args.output.stat().st_size} bytes")

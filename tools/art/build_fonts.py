#!/usr/bin/env python3
"""Subsets the open-licensed fonts to the characters the game can show.
usage: build_fonts.py <folder with the original files>   (needs fonttools)"""
import json
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/fonts"
LATIN = "".join(chr(c) for c in range(0x20, 0x7F)) + "×·…–—−+±≈°％→←↑↓©“”‘’•"
CJK_MARKS = "，。、：；！？（）《》「」中"  # 中: badge of the language button


def characters() -> str:
    strings = json.loads((ROOT / "data/strings.json").read_text())
    text = "".join("".join(entry.values()) for entry in strings.values())
    return "".join(sorted(set(text + LATIN + CJK_MARKS)))


def write(font: TTFont, name: str, text: str) -> None:
    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.notdef_outline = True
    worker = subset.Subsetter(options)
    worker.populate(text=text)
    worker.subset(font)
    OUT.mkdir(parents=True, exist_ok=True)
    font.save(OUT / name)
    print(name, (OUT / name).stat().st_size // 1024, "KB")


def main() -> None:
    source = Path(sys.argv[1])
    text = characters()
    write(TTFont(source / "zcoolxiaowei/ZCOOLXiaoWei-Regular.ttf"), "display.ttf", text)
    write(TTFont(source / "barlowsemicondensed/BarlowSemiCondensed-SemiBold.ttf"), "numbers.ttf", LATIN)
    body = instancer.instantiateVariableFont(TTFont(source / "notosanssc/NotoSansSC_wght.ttf"), {"wght": 500})
    write(body, "body.ttf", text)
    for folder, name in (("zcoolxiaowei", "display"), ("barlowsemicondensed", "numbers"), ("notosanssc", "body")):
        (OUT / f"{name}-OFL.txt").write_text((source / folder / "OFL.txt").read_text())


if __name__ == "__main__":
    main()

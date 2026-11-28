"""Build the reader's WOFF2 subset from Adobe's SourceHanSerifCN-VF.ttf."""

import argparse
from html import unescape
from pathlib import Path
import re
import unicodedata

from fontTools import subset
from fontTools.ttLib import TTFont


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("font", type=Path)
    parser.add_argument("preview", type=Path)
    args = parser.parse_args()

    # GB 2312 level-one ideographs cover common additions between updates.
    common = {
        ord(bytes((row, cell)).decode("gb2312"))
        for row in range(0xB0, 0xD8)
        for cell in range(0xA1, 0xFF if row < 0xD7 else 0xFA)
    }
    html = unescape(args.preview.read_text(encoding="utf-8"))
    site_ideographs = {
        ord(char) for char in set(html)
        if unicodedata.name(char, "").startswith("CJK ")
    }
    punctuation = set(range(0x3000, 0x3040)) | set(range(0xFF01, 0xFF61))

    options = subset.Options()
    options.name_IDs += [13, 14, 16, 21, 25]
    font = TTFont(args.font, recalcTimestamp=False)
    if missing := site_ideographs - font.getBestCmap().keys():
        parser.error("font lacks site characters " + " ".join(map(chr, sorted(missing))))
    subsetter = subset.Subsetter(options=options)
    subsetter.populate(unicodes=common | site_ideographs | punctuation)
    subsetter.subset(font)

    # Adobe reserves the name "Source" for the upstream font under the OFL.
    font_dir = Path(__file__).parent
    license_text = (font_dir / "source-han-serif-OFL.txt").read_text(encoding="utf-8")
    postscript_name_ids = {6, 25} | {
        instance.postscriptNameID for instance in font["fvar"].instances
        if instance.postscriptNameID != 0xFFFF
    }
    family_name_ids = {1, 3, 4, 16, 21} | postscript_name_ids
    for record in font["name"].names:
        if record.nameID in family_name_ids:
            family_name = "AkademeiaHanSerif"
            if record.nameID not in postscript_name_ids:
                family_name = "Akademeia Han Serif"
            record.string = re.sub(
                r"Source\s*Han\s*Serif\s*CN\s*VF",
                family_name,
                record.toUnicode(),
            )
        elif record.nameID == 13:
            record.string = license_text

    font.flavor = "woff2"
    font.save(font_dir / "akademeia-han-serif.woff2")


if __name__ == "__main__":
    main()

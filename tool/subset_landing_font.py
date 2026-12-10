"""Cuts Noto Sans SC Bold down to the few characters the landing page draws.

The landing page shows a handful of bold Chinese characters (the hero
易华, the speech bubble, the 测 and 字 accents, the footer name). Asking
google_fonts for bold Noto Sans SC made it load the full 4.9 MB
NotoSansSC-Bold.ttf (kept for the report PDFs) on every visit (Lighthouse
2026-12-10). This keeps only those characters (a few KB).

Usage (fonttools on the path, e.g. `pip install --target <dir> fonttools`):
    py -I tool/subset_landing_font.py
Writes assets/fonts/NotoSansSC-Landing.ttf. Add a character here when the
landing page gets new Chinese text styled with LandingBrand.han.
"""
import os

from fontTools import subset

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "assets", "fonts", "NotoSansSC-Bold.ttf")
OUT = os.path.join(ROOT, "assets", "fonts", "NotoSansSC-Landing.ttf")

CHARS = "易华你好字测文教中心!?！？"


def main():
    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.notdef_outline = True
    font = subset.load_font(SRC, options)
    sub = subset.Subsetter(options)
    sub.populate(text=CHARS)
    sub.subset(font)
    subset.save_font(font, OUT, options)
    print(OUT, os.path.getsize(OUT), "bytes")


if __name__ == "__main__":
    main()

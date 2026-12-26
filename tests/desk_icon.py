#!/usr/bin/env python3
"""Check that the show desktop button is the thin outline icon, not a fallback. usage: desk_icon.py <picture>"""
import sys
from PIL import Image

im = Image.open(sys.argv[1]).convert("L")
w, h = im.size
box = im.crop((w - 48, h - 46, w - 16, h - 14))
share = sum(1 for v in box.getdata() if v > 90) / (box.width * box.height)
print(f"bright share {share:.2f}")
sys.exit(not 0.04 < share < 0.20)

#!/usr/bin/env python3
"""Measure the bar in a screenshot. usage: bar_position.py shot.png left|center   (needs Pillow)"""
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("L"); w, h = im.size
top, bottom = h - 42, h - 18
full = [max(im.crop((x, top, x + 1, bottom)).get_flattened_data()) for x in range(w)] if hasattr(im, "get_flattened_data") else [max(im.crop((x, top, x + 1, bottom)).getdata()) for x in range(w)]
used, groups = [x for x in range(14, w - 14) if full[x] > 70], []
for x in used:
    if groups and x - groups[-1][1] < 90: groups[-1][1] = x
    else: groups.append([x, x])
print("groups", groups)
ok = groups[0][0] < 60 and groups[-1][1] > w - 60
if sys.argv[2] == "center": ok &= len(groups) == 3 and abs(sum(groups[1]) / 2 - w / 2) <= 12
else: ok &= len(groups) == 2 and groups[0][1] < w / 2
sys.exit(0 if ok else 1)

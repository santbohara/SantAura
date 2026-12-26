#!/usr/bin/env python3
"""Measure the app icons in the bar in a screenshot. usage: app_icons.py shot.png bottom|top|left|right   (needs Pillow)
Prints the size of the biggest icon and the usual distance from one to the next."""
import statistics
import sys
from PIL import Image

EDGE, BAR, MARK = 8, 44, 7  # the gap to the screen edge, the bar, and the part of it with the line of an open app
im, side = Image.open(sys.argv[1]).convert("L"), sys.argv[2]
if side in ("left", "right"):
    im = im.transpose(Image.TRANSPOSE)  # now it runs along the top or the bottom
w, h = im.size
top = EDGE if side in ("top", "left") else h - EDGE - BAR
inside = (top + MARK, top + BAR) if side in ("top", "left") else (top, top + BAR - MARK)
groups = []
for x in range(12, 420):
    rows = [y for y in range(*inside) if im.getpixel((x, y)) > 85]
    if rows and groups and x - groups[-1][1] <= 6:
        groups[-1] = [groups[-1][0], x, min(groups[-1][2], rows[0]), max(groups[-1][3], rows[-1])]
    elif rows:
        groups.append([x, x, rows[0], rows[-1]])
apps = [g for g in groups if g[1] - g[0] > 2][1:]  # the first one is the launcher
middles = [(a + b) / 2 for a, b, *_ in apps]
print(max(max(b - a, d - c) + 1 for a, b, c, d in apps), round(statistics.mean(b - a for a, b in zip(middles, middles[1:]))))

#!/usr/bin/env python3
"""Check the built files: every SVG parses, has the pieces of the stock Plasma style, and text contrast is at least 4.5:1."""
import gzip, json, pathlib, re, sys
import xml.etree.ElementTree as ET
root = pathlib.Path(__file__).resolve().parent.parent
ours, stock = root / "dist/plasma/desktoptheme/Santaura-Dark", pathlib.Path("/usr/share/plasma/desktoptheme/default")
bad = 0
def ids(p):
    data = p.read_bytes()
    return {e.get("id") for e in ET.fromstring(gzip.decompress(data) if data[:2] == b"\x1f\x8b" else data).iter() if e.get("id")}
piece = re.compile(r"(^|-)(hint-|topleft|topright|bottomleft|bottomright|top|bottom|left|right|center|separator)|slider-|handle|^(horizontal|vertical)-")
junk = re.compile(r"^(g|path|rect|svg|defs|namedview|stop|linearGradient|radialGradient|filter|fe|use|layer|metadata|base|current|circle|clipPath|tspan|text|image|grid|style|mask|XMLID|SVGID)[\d_-]*[\d.-]*$", re.I)
# Left out on purpose: our fills are flat (no tiling), our frames have no shadow inside them (no insets), and the
# "blurred" set is optional. The rest are leftovers in the stock drawings that Plasma never asks for.
optional = re.compile(r"hint-tile-center$|^(hint|blurred)-.*inset$|^blurred-|^private-hint|-\d+$|^border-bottomleft$|^hint-stretch-borders$|^toolbutton-pressed-center$")
for f in sorted(ours.rglob("*.svg")):
    rel = f.relative_to(ours); s = next((p for p in (stock / rel, stock / (str(rel) + "z")) if p.exists()), None)
    have = ids(f)
    if s:
        missing = sorted(i for i in ids(s) - have if piece.search(i) and not junk.match(i) and not (optional.search(i) and not (i.startswith("toolbutton") and rel.name == "button.svg")))
        if missing: bad += 1; print(f"{rel}: missing {len(missing)}: {' '.join(missing)[:420]}")
c = json.loads((root / "tokens.json").read_text())["color"]
def lum(h): return sum(k * (v / 12.92 if v <= .03928 else ((v + .055) / 1.055) ** 2.4) for k, v in zip((.2126, .7152, .0722), (int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))))
def ratio(a, b): a, b = sorted((lum(a), lum(b)), reverse=True); return (a + .05) / (b + .05)
for a, b in [("text", "window"), ("text", "control"), ("text", "view"), ("textDim", "window"), ("textDim", "control"), ("link", "window"), ("negative", "window"), ("neutral", "window"), ("positive", "window")]:
    r = ratio(c[a], c[b])
    if r < 4.5: bad += 1; print(f"contrast {a} on {b}: {r:.2f}")
r = ratio("#FFFFFF", c["accentFill"]); bad += r < 4.5
print("white on selection", round(r, 2)); print("problems:", bad); sys.exit(bool(bad))

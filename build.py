#!/usr/bin/env python3
"""Build Sant Aura Dark from tokens.json into dist/. Needs only the Python standard library. usage: build.py [--blur]"""
import base64, json, math, pathlib, shutil, struct, sys, zlib

ROOT = pathlib.Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "scripts"))
import gtk_theme

OUT = ROOT / "dist"
T = json.loads((ROOT / "tokens.json").read_text())
C, R, O, B = T["color"], T["radius"], T["opacity"], T["blur"]
BLUR = "--blur" in sys.argv[1:]
if BLUR:
    O.update(popup=B["popup"], panel=B["panel"])
VERSION = "0.1.0"
SIDES = ("topleft", "top", "topright", "left", "center", "right", "bottomleft", "bottom", "bottomright")


def rgb(h):
    return ",".join(str(int(h[i:i + 2], 16)) for i in (1, 3, 5))


# ---------------------------------------------------------------- colour scheme
def color_scheme(see_through=False):
    """With see_through, for the blurred apps: one see-through window background; what lies on it only lightens it a little."""
    def group(name, bg, alt, fg=None, dim=None, link=None, visited=None):
        rows = {
            "BackgroundAlternate": alt, "BackgroundNormal": bg,
            "DecorationFocus": C["accent"], "DecorationHover": C["accent"],
            "ForegroundActive": link or C["link"], "ForegroundInactive": dim or C["textDim"],
            "ForegroundLink": link or C["link"], "ForegroundNegative": C["negative"],
            "ForegroundNeutral": C["neutral"], "ForegroundNormal": fg or C["text"],
            "ForegroundPositive": C["positive"], "ForegroundVisited": visited or C["visited"],
        }
        values = {k: rgb(v) for k, v in rows.items()}
        kind = name.removeprefix("Colors:").split("]")[0]
        if see_through and kind in ("Window", "Header", "View", "Button"):
            values["BackgroundNormal"] = {"View": faint("view"), "Button": faint("control")}.get(kind, window)
            values["BackgroundAlternate"] = faint("raised")
        return f"[{name}]\n" + "".join(f"{k}={v}\n" for k, v in values.items()) + "\n"

    faint = lambda name: f"{rgb(B[name][0])},{round(255 * B[name][1])}"
    window = rgb(C["window"]) + (f",{round(255 * B['window'])}" if see_through else "")

    s = ("[ColorEffects:Disabled]\nColor=56,56,58\nColorAmount=0\nColorEffect=0\nContrastAmount=0.65\n"
         "ContrastEffect=1\nIntensityAmount=0.1\nIntensityEffect=2\n\n"
         "[ColorEffects:Inactive]\nChangeSelectionColor=false\nColor=112,111,110\nColorAmount=0\nColorEffect=0\n"
         "ContrastAmount=0\nContrastEffect=0\nEnable=false\nIntensityAmount=0\nIntensityEffect=0\n\n")
    s += group("Colors:Button", C["control"], C["raised"])
    s += group("Colors:Complementary", C["window"], C["raised"])
    s += group("Colors:Header", C["window"], C["raised"])
    s += group("Colors:Header][Inactive", C["window"], C["raised"])
    s += group("Colors:Selection", C["accentFill"], C["accent"], "#FFFFFF", "#E3ECFF", "#FFFFFF", "#F0E8FF")
    s += group("Colors:Tooltip", C["control"], C["raised"])
    s += group("Colors:View", C["view"], C["raised"])
    s += group("Colors:Window", C["window"], C["raised"])
    s += "[General]\nColorScheme=SantauraDark\nName=Sant Aura Dark\nshadeSortColumn=true\n\n[KDE]\ncontrast=4\n" + f"frameContrast={T['frameContrast']['union']}\n\n"
    s += (f"[WM]\nactiveBackground={window}\nactiveBlend={rgb(C['text'])}\nactiveForeground={rgb(C['text'])}\n"
          f"inactiveBackground={window}\ninactiveBlend={rgb(C['textDim'])}\ninactiveForeground={rgb(C['textDim'])}\n")
    return s


# ---------------------------------------------------------------- svg helpers
CLASSES = {"Text": C["text"], "Background": C["window"], "Highlight": C["accentFill"], "ViewBackground": C["view"],
           "ButtonBackground": C["control"], "ButtonFocus": C["accent"], "ButtonHover": C["accent"],
           "NeutralText": C["neutral"], "PositiveText": C["positive"]}


def png(w, h, alpha):
    """Encode a black image with the given alpha rows."""
    raw = b"".join(b"\0" + b"".join(bytes((0, 0, 0, a)) for a in row) for row in alpha)
    chunk = lambda k, d: struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    return base64.b64encode(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")).decode()


class Sheet:
    """Lays out elements on one SVG. All coordinates are absolute so element bounds are exact."""

    def __init__(self):
        self.parts, self.y, self.w = [], 0, 0

    def place(self, w, h):
        y, self.y, self.w = self.y, self.y + math.ceil(h) + 4, max(self.w, w)
        return y

    def group(self, id_, x, y, w, h, body=""):
        # The invisible rectangle pins the element's bounds to whole pixels.
        self.parts.append(f'<g id="{id_}"><rect x="{x:g}" y="{y:g}" width="{w:g}" height="{h:g}" fill="#000" fill-opacity="0"/>{body}</g>')

    def hint(self, id_, w, h):
        self.group(id_, 0, self.place(w, h), w, h)

    def margins(self, prefix, top, right=None, bottom=None, left=None, kind="margin"):
        right, bottom = top if right is None else right, top if bottom is None else bottom
        left = right if left is None else left
        for side, v in (("top", top), ("right", right), ("bottom", bottom), ("left", left)):
            if v:
                self.hint(f"{prefix}hint-{side}-{kind}", *((v, 4) if side in ("left", "right") else (4, v)))

    @staticmethod
    def corner(side, x, y, c, r, i=0):
        """Part of a rounded rectangle (inset by i) that falls inside one corner tile."""
        r = max(r - i, 0)
        return {
            "topleft": f"M{x+i:g} {y+c:g}V{y+i+r:g}A{r:g} {r:g} 0 0 1 {x+i+r:g} {y+i:g}H{x+c:g}V{y+c:g}Z",
            "topright": f"M{x:g} {y+i:g}H{x+c-i-r:g}A{r:g} {r:g} 0 0 1 {x+c-i:g} {y+i+r:g}V{y+c:g}H{x:g}Z",
            "bottomleft": f"M{x+i:g} {y:g}H{x+c:g}V{y+c-i:g}H{x+i+r:g}A{r:g} {r:g} 0 0 1 {x+i:g} {y+c-i-r:g}Z",
            "bottomright": f"M{x:g} {y:g}H{x+c-i:g}V{y+c-i-r:g}A{r:g} {r:g} 0 0 1 {x+c-i-r:g} {y+c-i:g}H{x:g}Z",
        }[side]

    def frame(self, prefix, r, fill=None, op=1.0, line=None, line_op=0.0, line_w=1, c=None, m=12, gap=0, extra=None):
        """Nine-piece frame. gap leaves space around it; extra(side, x, y, w, h) may add decoration to a tile."""
        c = c or max(r, 2)
        assert c >= r + gap, f"{prefix}: a corner tile of {c} cannot hold a radius of {r} plus a gap of {gap}"
        y0, p = self.place(2 * c + m, 2 * c + m), f"{prefix}-" if prefix else ""
        cols, rows = ((0, c), (c, m), (c + m, c)), ((y0, c), (y0 + c, m), (y0 + c + m, c))
        paint = lambda cls, o: f'class="ColorScheme-{cls}" fill="currentColor"' + (f' fill-opacity="{o:g}"' if o < 1 else "")
        for n, side in enumerate(SIDES):
            (x, w), (y, h) = cols[n % 3], rows[n // 3]
            b = ""
            if n in (0, 2, 6, 8):
                if fill:
                    b += f'<path d="{self.corner(side, x, y, c, r + gap, gap)}" {paint(fill, op)}/>'
                if line:
                    b += f'<path fill-rule="evenodd" d="{self.corner(side, x, y, c, r)}{self.corner(side, x, y, c, r, line_w)}" {paint(line, line_op)}/>'
            else:
                if fill:
                    l, u = gap * (side == "left"), gap * (side == "top")
                    ww, hh = w - gap * (side in ("left", "right")), h - gap * (side in ("top", "bottom"))
                    b += f'<rect x="{x + l:g}" y="{y + u:g}" width="{ww:g}" height="{hh:g}" {paint(fill, op)}/>'
                if line and side != "center":
                    e = {"top": (x, y, w, line_w), "bottom": (x, y + h - line_w, w, line_w),
                         "left": (x, y, line_w, h), "right": (x + w - line_w, y, line_w, h)}[side]
                    b += '<rect x="%g" y="%g" width="%g" height="%g" ' % e + paint(line, line_op) + "/>"
            if extra:
                b += extra(side, x, y, w, h) or ""
            self.group(p + side, x, y, w, h, b)

    def shadow(self, r, blur, offset, alpha, m=16, scale=2):
        """Soft shadow, drawn only outside the window shape, as nine image tiles."""
        c, top, bottom, side = r + offset, blur - offset, blur + offset, blur
        size = 2 * c + m
        sigma = blur / 2.6

        def sd(px, py, x0, y0, x1, y1):
            qx = abs(px - (x0 + x1) / 2) - (x1 - x0) / 2 + r
            qy = abs(py - (y0 + y1) / 2) - (y1 - y0) / 2 + r
            return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r

        def a(px, py):
            v = alpha * 0.5 * math.erfc(sd(px, py, 0, offset, size, size + offset) / (sigma * math.sqrt(2)))
            edge = min(px + side, size + side - px, py + top, size + bottom - py)
            v *= min(max(edge / (blur * 0.35), 0), 1)
            outside = min(max(sd(px, py, 0, 0, size, size) + 0.5, 0), 1)
            return round(255 * v * outside)

        cols = ((-side, side + c), (c, m), (c + m, side + c))
        rows = ((-top, top + c), (c, m), (c + m, bottom + c))
        y0 = self.place(size + 2 * side, size + 2 * blur)
        for n, name in enumerate(SIDES):
            (x, w), (y, h) = cols[n % 3], rows[n // 3]
            body = ""
            if name != "center":
                data = [[a(x + (i + .5) / scale, y + (j + .5) / scale) for i in range(w * scale)] for j in range(h * scale)]
                body = (f'<image x="{x+side}" y="{y+top+y0}" width="{w}" height="{h}" '
                        f'xlink:href="data:image/png;base64,{png(w * scale, h * scale, data)}"/>')
            self.group(f"shadow-{name}", x + side, y + top + y0, w, h, body)
        for kind in ("margin", "inset"):
            self.margins("shadow-", top, side, bottom, kind=kind)

    def shape(self, id_, w, h, body):
        y = self.place(w, h)
        self.group(id_, 0, y, w, h, body(y))

    def text(self):
        css = "".join(f".ColorScheme-{k}{{color:{v};stop-color:{v};}}" for k, v in CLASSES.items())
        return (f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{self.w + 4:g}" '
                f'height="{self.y:g}" viewBox="0 0 {self.w + 4:g} {self.y:g}"><defs><style type="text/css" '
                f'id="current-color-scheme">{css}</style></defs>' + "\n".join(self.parts) + "</svg>\n")


def circle(cx, cy, r, attr):
    return f'<circle cx="{cx:g}" cy="{cy:g}" r="{r:g}" {attr}/>'


ACC = 'class="ColorScheme-ButtonFocus" fill="currentColor"'


# ---------------------------------------------------------------- plasma style
def surface(r, op, shadow, margin, thick=None):
    s = Sheet()
    s.frame("", r, "Background", op, "Text", O["border"], m=24)
    s.margins("", margin)
    s.frame("mask", r, "Background", m=24)
    if thick:
        s.group("thick-center", 0, s.place(24, 24), 24, 24)
        s.margins("thick-", thick)
    if shadow:
        s.shadow(r, **shadow)
    return s.text()


def tasks():
    s = Sheet()
    r, t, gap, edge = 11, 2, 3, 4
    # The bar under an app is as wide as the middle tile, so a larger corner makes a shorter mark.
    corner = {"normal": 19, "minimized": 19, "hover": 16}

    def pill(cls, op, pos):
        """Thin rounded bar along the screen edge, inside the c..-c span so it can never overlap."""
        def draw(side, x, y, w, h):
            at = f'class="ColorScheme-{cls}" fill="currentColor" fill-opacity="{op:g}"'
            half = t / 2
            if pos in ("bottom", "top"):
                yy = y + h - t - edge if pos == "bottom" else y + edge
                if side == pos:
                    return f'<rect x="{x}" y="{yy}" width="{w}" height="{t}" {at}/>'
                if side == pos + "left":
                    return f'<path d="M{x+w} {yy}h-{half}a{half} {half} 0 0 0 0 {t}h{half}z" {at}/>'
                if side == pos + "right":
                    return f'<path d="M{x} {yy}h{half}a{half} {half} 0 0 1 0 {t}h-{half}z" {at}/>'
            else:
                xx = x + edge if pos == "left" else x + w - t - edge
                if side == pos:
                    return f'<rect x="{xx}" y="{y}" width="{t}" height="{h}" {at}/>'
                if side == "top" + pos:
                    return f'<path d="M{xx} {y+h}v-{half}a{half} {half} 0 0 1 {t} 0v{half}z" {at}/>'
                if side == "bottom" + pos:
                    return f'<path d="M{xx} {y}v{half}a{half} {half} 0 0 0 {t} 0v-{half}z" {at}/>'
        return draw

    look = {"normal": (None, 0, "Text", .55), "focus": ("Text", .10, "ButtonFocus", 1), "hover": ("Text", .14, "Text", .75),
            "minimized": (None, 0, "Text", .28), "attention": ("NeutralText", .22, "NeutralText", 1),
            "progress": ("PositiveText", .22, "PositiveText", 1)}
    for pre, pos in (("", "bottom"), ("north-", "top"), ("west-", "left"), ("east-", "right")):
        for name, (fill, op, cls, pop) in look.items():
            s.frame(pre + name, r, fill, op, c=corner.get(name, 15), gap=gap, extra=pill(cls, pop, pos))
    # Space around the icon: 6 px on the side of the screen edge, where the bar is, 4 px opposite and 3 px to the next app.
    # Every edge needs its own; without one Plasma takes the size of the corner tiles, which leaves a dot of an icon.
    for pre, space in (("", (4, 3, 6, 3)), ("north-", (6, 3, 4, 3)), ("west-", (3, 4, 3, 6)), ("east-", (3, 6, 3, 4))):
        s.margins(pre + "normal-", *space)
    # For an app with several windows. At the sides there is less room between the line and the icon, so those are flatter.
    arrow = {"top": "M2 9l4-4 4 4", "bottom": "M2 3l4 4 4-4", "left": "M6 2.5L3 6l3 3.5", "right": "M6 2.5l3 3.5-3 3.5"}
    for side, d in arrow.items():
        s.shape(f"group-expander-{side}", 12, 12, lambda y, d=d: f'<g transform="translate(0 {y})"><path d="{d}" fill="none" class="ColorScheme-Text" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></g>')
    return s.text()


def button():
    s, r = Sheet(), R["control"]
    s.frame("normal", r, "ButtonBackground", 1, "Text", .06)
    s.frame("mask-normal", r, "ButtonBackground")
    s.frame("hover", r, "Text", .08)
    s.frame("pressed", r, "Text", .16)
    s.frame("focus", r + 2, None, 1, "ButtonFocus", 1, line_w=2)
    s.frame("shadow", r)
    s.frame("toolbutton-hover", r, "Text", .09)
    s.frame("toolbutton-pressed", r, "Text", .16)
    s.frame("toolbutton-focus", r + 2, None, 1, "ButtonFocus", 1, line_w=2)
    for p in ("normal-", "pressed-"):
        s.margins(p, 6)
        s.hint(p + "hint-compose-over-border", 4, 4)
    s.margins("hover-", 6)
    for p in ("toolbutton-hover-", "toolbutton-pressed-"):
        s.margins(p, 4)
    for p in ("focus-", "toolbutton-focus-"):
        s.margins(p, 2)
    s.margins("shadow-", 3, 2)
    return s.text()


def lineedit():
    s, r = Sheet(), R["control"]
    s.frame("base", r, "Text", .08, "Text", .05)
    # Only the Tab key brings a line. The margin of these three is how far they reach outside the field.
    s.frame("hover", r, "Text", .04)
    s.frame("focus", r, "Text", .04)
    s.frame("focusframe", r + 2, None, 1, "ButtonFocus", 1, line_w=1.5)
    for p, margin in (("base-", 6), ("hover-", .001), ("focus-", .001), ("focusframe-", 2)):
        s.margins(p, margin)
    s.hint("hint-focus-over-base", 2, 2)
    return s.text()


def switch():
    s = Sheet()
    w, h, pad = 42, 24, 3
    for name, cls, op in (("active", "ButtonFocus", 1), ("inactive", "Text", .22)):
        y = s.place(h + 5, h)
        at = f'class="ColorScheme-{cls}" fill="currentColor" fill-opacity="{op:g}"'
        k = h / 2
        s.group(f"{name}-left", 0, y, k, h, f'<path d="M{k} {y}a{k} {k} 0 0 0 0 {h}z" {at}/>')
        s.group(f"{name}-center", k, y, 5, h, f'<rect x="{k}" y="{y}" width="5" height="{h}" {at}/>')
        s.group(f"{name}-right", k + 5, y, k, h, f'<path d="M{k+5} {y}a{k} {k} 0 0 1 0 {h}z" {at}/>')
    s.hint("hint-bar-size", w, h)
    s.hint("hint-stretch-borders", 4, 4)
    knob = h / 2 - pad
    for name, fill in (("handle", "#F4F4F6"), ("handle-hover", "#FFFFFF"), ("handle-pressed", "#DADADF")):
        s.shape(name, h, h, lambda y, f=fill: circle(h / 2, y + h / 2, knob, f'fill="{f}"'))
    s.shape("handle-shadow", h, h, lambda y: "".join(circle(h / 2, y + h / 2 + 1, knob + i * .8, 'fill="#000" fill-opacity=".07"') for i in range(3)))
    s.shape("handle-focus", h + 4, h + 4, lambda y: circle(h / 2 + 2, y + h / 2 + 2, knob + 3, 'fill="none" class="ColorScheme-ButtonFocus" stroke="currentColor" stroke-width="2"'))
    return s.text()


def slider():
    s, d = Sheet(), 20
    s.frame("groove", 3, "Text", .18, m=6)
    s.frame("groove-highlight", 3, "ButtonFocus", 1, m=6)
    s.hint("hint-handle-size", d, d)
    for o in ("horizontal", "vertical"):
        s.shape(f"{o}-slider-handle", d, d, lambda y: circle(d / 2, y + d / 2, 8, 'fill="#F4F4F6"'))
        s.shape(f"{o}-slider-hover", d, d, lambda y: circle(d / 2, y + d / 2, 9, 'fill="#FFFFFF"'))
        s.shape(f"{o}-slider-focus", d + 4, d + 4, lambda y: circle(d / 2 + 2, y + d / 2 + 2, 10.5, 'fill="none" class="ColorScheme-ButtonFocus" stroke="currentColor" stroke-width="2"'))
        s.shape(f"{o}-slider-shadow", d + 6, d + 6, lambda y: "".join(circle(d / 2 + 3, y + d / 2 + 4, 8 + i, 'fill="#000" fill-opacity=".07"') for i in range(3)))
    return s.text()


def scrollbar():
    s = Sheet()
    s.frame("slider", 3, "Text", .16, m=6)
    s.frame("mouseover-slider", 3, "Text", .40, m=6)
    for o in ("background-vertical", "background-horizontal"):
        s.frame(o, 3, m=6)
    for p in ("slider-", "mouseover-slider-", "background-vertical-", "background-horizontal-"):
        s.margins(p, 3, kind="inset")
    s.hint("hint-scrollbar-size", 6, 6)
    return s.text()


def simple(frames, margins=(), hints=()):
    s = Sheet()
    for f in frames:
        s.frame(*f[:4], **(f[4] if len(f) > 4 else {}))
    for m in margins:
        s.margins(*m)
    for h in hints:
        s.hint(*h)
    return s.text()


def tabbar():
    s = Sheet()
    for p in ("north", "south", "east", "west"):
        s.frame(f"{p}-active-tab", R["control"], "Text", .11)
        s.margins(f"{p}-active-tab-", *((10, 6) if p in ("north", "south") else (6, 8)))
    return s.text()


def plasma_style():
    sh, pc = T["shadow"], R["control"]
    files = {}
    for d, k in (("", 1), ("translucent/", .94), ("solid/", None), ("opaque/", None)):
        shade = lambda n: None if d == "opaque/" else sh[n]
        op = lambda n: min(O[n] * k, 1) if k else 1
        files[d + "widgets/panel-background"] = surface(R["panel"], op("panel"), shade("panel"), 4, thick=3)
        files[d + "dialogs/background"] = surface(R["popup"], op("popup"), shade("popup"), 6)
        files[d + "widgets/tooltip"] = surface(R["tooltip"], op("tooltip"), shade("tooltip"), 6)
        if d != "opaque/":
            files[d + "widgets/background"] = surface(R["popup"], op("popup"), shade("popup"), 14)
    files["widgets/translucentbackground"] = surface(R["popup"], .45, sh["tooltip"], 12)
    files["widgets/tasks"] = tasks()
    files["widgets/button"] = button()
    files["widgets/lineedit"] = lineedit()
    files["widgets/switch"] = switch()
    files["widgets/slider"] = slider()
    files["widgets/scrollbar"] = scrollbar()
    files["widgets/tabbar"] = tabbar()
    files["widgets/viewitem"] = simple([("normal", pc, None, 1), ("hover", pc, "Text", .09), ("selected", pc, "Highlight", .60), ("selected+hover", pc, "Highlight", .72)])
    files["widgets/listitem"] = simple([("normal", pc, None, 1), ("hover", pc, "Text", .07), ("pressed", pc, "Highlight", .60), ("section", pc, "Text", .05)],
                                       [("normal-", 6), ("pressed-", 6), ("section-", 6)], [("separator", 40, 1)])
    files["widgets/plasmoidheading"] = simple([("header", 6, None, 1), ("footer", 6, None, 1)], [("", 6)], [("hint-stretch-borders", 5, 5)])
    files["widgets/menubaritem"] = simple([("normal", 8, None, 1), ("hover", 8, "Text", .10), ("pressed", 8, "Highlight", 1)], [(p, 8) for p in ("normal-", "hover-", "pressed-")])
    files["widgets/pager"] = simple([("normal", 4, "Text", .12), ("hover", 4, "Text", .24), ("active", 4, "ButtonFocus", .85)])
    files["widgets/frame"] = simple([("plain", pc, "Text", .05), ("raised", pc, "Text", .08), ("sunken", pc, "Text", .04)], [("plain-", 6), ("raised-", 6), ("sunken-", 6)])
    for o in ("horizontal", "vertical"):
        files[f"widgets/bar_meter_{o}"] = simple([("bar-inactive", 3, "Text", .18, {"m": 6}), ("bar-active", 3, "ButtonFocus", 1, {"m": 6})], (), [("hint-bar-size", 6, 6)])
    return files


# ---------------------------------------------------------------- output
def write(path, text):
    p = OUT / path
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(text)


def meta(id_, name, desc, **extra):
    return json.dumps({"KPlugin": {"Authors": [{"Name": "Sant Aura"}], "Description": desc, "Id": id_, "License": "GPL-3.0-or-later",
                                   "Name": name, "Version": VERSION}, **extra}, indent=2) + "\n"


def fill(text):
    flat = {f"{a}.{b}": v for a, d in T.items() if isinstance(d, dict) for b, v in d.items() if not isinstance(v, dict)}
    for k, v in flat.items():
        text = text.replace(f"@{k}@", str(v))
    return text


def main():
    if OUT.exists():
        shutil.rmtree(OUT)
    scheme = color_scheme()
    write("color-schemes/SantauraDark.colors", scheme)
    base = "plasma/desktoptheme/Santaura-Dark/"
    write(base + "metadata.json", meta("Santaura-Dark", "Sant Aura Dark", "Dark, rounded Plasma style", **{"X-Plasma-API": "5.0"}))
    write(base + "colors", scheme)
    write(base + "plasmarc", "[AdaptiveTransparency]\nenabled=true\n\n[BlurBehindEffect]\nenabled=true\n\n[ContrastEffect]\nenabled=true\ncontrast=1.0\nintensity=1.0\nsaturation=1.4\n")
    for name, svg in plasma_style().items():
        write(base + name + ".svg", svg)
    lnf = "plasma/look-and-feel/org.santaura.dark/"
    write(lnf + "metadata.json", meta("org.santaura.dark", "Sant Aura Dark", "Dark desktop with soft shadows and rounded corners", KPackageStructure="Plasma/LookAndFeel"))
    for f in sorted((ROOT / "src/lookandfeel").rglob("*")):
        if f.is_file():
            path = lnf + "contents/" + str(f.relative_to(ROOT / "src/lookandfeel"))
            if f.suffix in (".png", ".jpg"):
                (OUT / path).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(f, OUT / path)
            else:
                write(path, fill(f.read_text()))
    # The blurred apps have their own copy of the app style, so nothing changes in all the others. System Settings doesn't list it.
    # The desktop gets one too, in which only the menus differ.
    for name, extra in (("santaura-dark", ()), ("santaura-dark-blur", ("blur.css", "blur-menus.css")), ("santaura-dark-menus", ("blur-menus.css",)))[:3 if BLUR else 1]:
        union = f"union/styles/{name}/"
        write(union + "metadata.json", json.dumps({"input-type": "css", "name": "Sant Aura Dark", "description": "Clean, rounded app style", "version": "6.8",
                                                    "license": "GPL-3.0-or-later", "authors": ["Sant Aura"]} | ({"hidden": True} if extra else {}), indent=2) + "\n")
        for f in sorted((ROOT / "src/union").glob("*.css")):
            if not f.name.startswith("blur"):
                added = [(ROOT / "src/union" / e).read_text() for e in extra] if f.name == "santaura.css" else []
                write(union + "contents/css/" + f.name, fill("\n".join([f.read_text(), *added])))
    if BLUR:
        write("santaura-dark/blur/SantauraDark.colors", color_scheme(see_through=True))
    for path, text in gtk_theme.files(T, ROOT, fill).items():
        write(path, text)
    shutil.copytree(ROOT / "src/wallpaper", OUT / "wallpapers/SantauraDark", dirs_exist_ok=True)
    # The lock screen shares its parts with the login screen. In Plasma 6 it belongs to a "shell", so it is a package with nothing else in it.
    lock = "plasma/shells/org.santaura.lock/"
    write(lock + "metadata.json", meta("org.santaura.lock", "Sant Aura Lock Screen", "Only the lock screen; everything else is KDE's own", KPackageStructure="Plasma/Shell", **{"X-Plasma-APIVersion": "2"}))
    shared = [ROOT / "src/login" / f for f in ("Avatar.qml", "EntryField.qml", "Glass.qml", "IconButton.qml", "SoftShadow.qml", *(f"icons/{i}.svg" for i in ("arrow", "hide", "show", "sleep")))]
    for f in [*shared, *sorted(p for p in (ROOT / "src/lockscreen").rglob("*") if p.is_file())]:
        write(lock + "contents/lockscreen/" + str(f.relative_to(ROOT / "src" / f.relative_to(ROOT / "src").parts[0])), fill(f.read_text()))
    frame, S = T["window"], T["shadow"]
    shadow = lambda name: "{%d, %d, %g}" % (S[name]["blur"], S[name]["offset"], S[name]["alpha"])
    # The login screen needs an administrator to install, so it is kept apart from dist/.
    login = ROOT / "build/login/santaura-dark"
    shutil.rmtree(login, ignore_errors=True)
    shutil.copytree(ROOT / "src/login", login)
    for f in login.rglob("*"):
        if f.suffix in (".qml", ".svg", ".desktop"):
            f.write_text(fill(f.read_text()).replace("@version@", VERSION))
    shutil.copyfile(ROOT / "src/wallpaper/contents/images/3840x2400.jpg", login / "background.jpg")
    header = ROOT / "build/tokens.h"
    header.parent.mkdir(exist_ok=True)
    text = ("// Generated by build.py from tokens.json.\n#pragma once\n\nnamespace tokens\n{\nstruct Shadow {\n    int blur;\n    int offset;\n    double alpha;\n};\n"
            f"inline constexpr double windowRadius = {R['window']};\ninline constexpr double titleBar = {frame['titleBar']};\ninline constexpr double menuRadius = {R['menu']};\n"
            f"inline constexpr double button = {frame['button']};\ninline constexpr double outline = {frame['outline']};\n"
            f"inline constexpr double inactiveShadowStrength = {frame['inactiveShadow']};\n"
            f"inline constexpr unsigned negative = 0x{C['negative'][1:]};\ninline constexpr unsigned view = 0x{C['view'][1:]};\n"
            + "".join(f"inline constexpr unsigned blur{name.capitalize()} = 0x{round(255 * alpha):02X}{color[1:]};\n"
                      for name, (color, alpha) in (("window", (C["window"], B["window"])), *((k, B[k]) for k in ("view", "control", "raised"))))
            + f"inline constexpr Shadow windowShadow{shadow('window')};\ninline constexpr Shadow windowEdgeShadow{shadow('windowEdge')};\n}}\n")
    if not header.exists() or header.read_text() != text:  # an unchanged file keeps the compiler from starting over
        header.write_text(text)
    print(f"built {sum(1 for p in OUT.rglob('*') if p.is_file())} files in {OUT}")


if __name__ == "__main__":
    main()

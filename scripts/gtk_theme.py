"""GTK part of the build: a GTK 3 / 4 theme derived from KDE's Breeze, and the colours for GNOME (libadwaita) apps."""
import pathlib, re

BREEZE = pathlib.Path("/usr/share/themes/Breeze-Dark")
GLYPHS = {  # the same drawings as src/frame/button.cpp, around the centre of the button
    "close": '<path d="M-4-4 4 4M4-4-4 4"/>',
    "minimize": '<path d="M-4.5 0h9"/>',
    "maximize": '<rect x="-4.5" y="-4.5" width="9" height="9" rx="2.2"/>',
    "restore": '<rect x="-4.5" y="-2.5" width="7" height="7" rx="1.8"/><path d="M-2-4.5H2.7Q4.5-4.5 4.5-2.7V2"/>',
}


def button_svg(name, state, tokens):
    colour, size = tokens["color"], tokens["window"]["button"]
    disc, glyph = "", colour["text"]
    if state != "normal":
        close = name == "close"
        alpha = {"hover": 1, "active": .8}[state] if close else {"hover": .12, "active": .2}[state]
        disc = f'<circle r="{size / 2:g}" fill="{colour["negative"] if close else glyph}" fill-opacity="{alpha}"/>'
        glyph = colour["window"] if close else glyph
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{size * 2}" height="{size * 2}" viewBox="{-size / 2:g} {-size / 2:g} {size} {size}">{disc}'
            f'<g fill="none" stroke="{glyph}" stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round">{GLYPHS[name]}</g></svg>\n')


def titlebuttons3(size):
    out = []
    for name in GLYPHS:
        window, kind = (".maximized", "maximize") if name == "restore" else ("", name)
        bars = [f"{w}{window} {bar} button.titlebutton.{kind}" for w in ("window", "dialog") for bar in ("headerbar", ".titlebar")]
        for state, pseudo in (("normal", ""), ("hover", ":hover"), ("active", ":active")):
            selector = ", ".join(b + back + pseudo for b in bars for back in ("", ":backdrop"))
            out.append(f'{selector} {{\n  background-color: transparent;\n  background-image: url("../assets/{name}-{state}.svg");\n  background-size: {size}px {size}px; }}')
    return "\n".join(out)


def titlebuttons4():
    out = []
    for name in GLYPHS:
        window, kind = ("window.maximized ", "maximize") if name == "restore" else ("", name)
        for state, pseudo in (("normal", ""), ("hover", ":hover"), ("active", ":active")):
            out.append(f'{window}windowcontrols > button.{kind}{pseudo} > image {{ background-image: url("assets/{name}-{state}.svg"); }}')
    return "\n".join(out)


def tabs(radius):
    """A soft pill for the open tab, nothing around the rest. Breeze styles each side by itself, so this does too."""
    sides = ("top", "bottom", "left", "right")
    every = lambda *states: ", ".join(f"notebook > header.{s} > tabs > tab{x}" for s in sides for x in states)
    movable = [".reorderable-page", ".reorderable-page:backdrop", ".reorderable-page:checked", ".reorderable-page:checked:backdrop"]
    return "\n".join((
        "/* Tabs */",
        every("", ":first-child", ":last-child", ":checked", ":hover", *movable) + f""" {{
  border: none;
  box-shadow: none;
  border-radius: {radius}px;
  margin: 3px 2px;
  padding: 5px 12px;
  background-color: transparent; }}""",
        every(":hover", ".prelight-page", ".reorderable-page:hover") + " { background-color: rgba(255, 255, 255, 0.07); }",
        every(":checked", ":checked:hover", ".reorderable-page:checked", ".reorderable-page:checked:backdrop") + " { background-color: rgba(255, 255, 255, 0.12); }"))


def round_corners(css, radius):
    """Give every element of Breeze our radius. Rules that ask for 0, 50% or a pill stay as they are."""
    control, menu, tooltip, window = (radius[k] for k in ("control", "menu", "tooltip", "window"))

    def pick(selector):
        last = selector.split(",")[-1].strip()
        if re.search(r"\b(progressbar|levelbar|scale|scrollbar|switch|text|label)\b", last):
            return None
        if re.search(r"(^|\s|\.)check$", last):
            return 5
        if re.match(r"(headerbar|decoration|\.csd decoration|window\.unified)$", last):
            return window
        if last in ("menu", ".menu", "popover.background", ".popup decoration"):
            return menu
        return tooltip if last == "tooltip" else control

    def rule(m):
        size = pick(re.sub(r"/\*.*?\*/", "", m[1], flags=re.S))
        if size is None:
            return m[0]
        body = re.sub(r"(border-radius:\s*)([^;}]+)", lambda r: r[1] + re.sub(r"(?<![\d.])(1\.25mm|[345]px)", f"{size}px", r[2]), m[2])
        return m[1] + "{" + body + "}"

    return re.sub(r"([^{}]+)\{([^{}]*)\}", rule, css)


def files(tokens, root, fill):
    """-> {path below the data folder: text}. Without KDE's GTK theme only the GNOME part is made."""
    base, out = "themes/Santaura-Dark/", {}
    for name in GLYPHS:
        for state in ("normal", "hover", "active"):
            out[f"{base}assets/{name}-{state}.svg"] = button_svg(name, state, tokens)
    source = lambda f: fill((root / "src/gtk" / f).read_text())
    out[base + "libadwaita.css"] = source("libadwaita.css").replace("@titlebuttons4@", titlebuttons4())
    if not all((BREEZE / v / "gtk.css").exists() for v in ("gtk-3.0", "gtk-4.0")):
        return out
    extra = {"gtk-3.0": source("gtk-3.css").replace("@titlebuttons@", titlebuttons3(tokens["window"]["button"])).replace("@tabs@", tabs(tokens["radius"]["control"])), "gtk-4.0": ""}
    for version, more in extra.items():
        css = (BREEZE / version / "gtk.css").read_text().replace("../assets/", f"file://{BREEZE}/assets/")
        css = round_corners(css, tokens["radius"])
        out[f"{base}{version}/gtk.css"] = out[f"{base}{version}/gtk-dark.css"] = css + more
    out[base + "index.theme"] = "[Desktop Entry]\nType=X-GNOME-Metatheme\nName=Sant Aura Dark\nComment=Dark and rounded, based on KDE's Breeze\n\n[X-GNOME-Metatheme]\nGtkTheme=Santaura-Dark\n"
    return out

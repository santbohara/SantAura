#!/usr/bin/env bash
# Show the icon of every installed app, drawn by Dolphin itself. EXTRA may hold a copy of local applications and icons.
source "$(dirname "$0")/lib.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"; mkdir -p "$HOME/.local/share" "$HOME/Apps"
[[ -d $1 ]] && cp -r "$1"/. "$HOME/.local/share/"
./install.sh --keep-panel >"$HOME/install.log" 2>&1; equal "install exit code" $? 0
python3 - "$HOME" <<'PY'
import glob, os, re, sys
home, seen, icons = sys.argv[1], set(), set()
for d in (home + "/.local/share/applications", "/usr/share/applications", "/var/lib/flatpak/exports/share/applications"):
    for f in sorted(glob.glob(d + "/**/*.desktop", recursive=True)):
        if os.path.basename(f) in seen: continue
        seen.add(os.path.basename(f)); t = open(f, errors="replace").read().split("[Desktop Entry]")[-1].split("\n[")[0]
        k = dict(re.findall(r"^(\w+)=(.*)$", t, re.M))
        if k.get("NoDisplay", "").lower() == "true" or k.get("Hidden", "").lower() == "true" or not k.get("Icon") or k["Icon"] in icons: continue
        icons.add(k["Icon"]); n = k.get("Name", "?").replace("/", " ")[:16]
        os.makedirs(f"{home}/Apps/{n}", exist_ok=True); open(f"{home}/Apps/{n}/.directory", "w").write(f"[Desktop Entry]\nIcon={k['Icon']}\n")
print(len(icons), "app icons")
PY
kwriteconfig6 --file dolphinrc --group IconsMode --key IconSize 64
dolphin "$HOME/Apps" >"$HOME/dolphin.log" 2>&1 & p=$!; sleep 3
python3 tests/pointer.py 1100 325 double; shot icons 3; check "dolphin alive" kill -0 $p; grep -iE 'svg' "$HOME/dolphin.log" | cut -c1-150 | sort | uniq -c | sort -rn | head -8

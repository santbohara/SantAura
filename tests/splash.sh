#!/usr/bin/env bash
# The splash screen, driven through its steps the way a login does it.
source "$(dirname "$0")/lib.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"; ./install.sh --keep-panel >"$HOME/install.log" 2>&1; equal "install exit code" $? 0
equal "splash theme" "$(XDG_CONFIG_DIRS="$HOME/.config/kdedefaults:/etc/xdg" kreadconfig6 --file ksplashrc --group KSplash --key Theme)" org.santaura.dark
step() { dbus-send --session --print-reply --dest=org.kde.KSplash /KSplash org.kde.KSplash.setStage "string:$1" >/dev/null 2>&1; }
up() { kill -0 "$p" 2>/dev/null; }
splash() { ksplashqml --nofork org.santaura.dark >"$HOME/$1.log" 2>&1 & p=$!; for _ in $(seq 40); do dbus-send --session --print-reply --dest=org.freedesktop.DBus / org.freedesktop.DBus.NameHasOwner string:org.kde.KSplash 2>/dev/null | grep -q true && break; sleep .05; done; }
# Look at the picture itself: is the light blue logo there, and the blue arc of the wallpaper?
sees() { python3 -W ignore - "$SHOTS/$1.png" "$2" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB").resize((192, 120))
near = lambda want: sum(all(abs(a - b) < 45 for a, b in zip(p, want)) for p in im.getdata())
found = {"logo": near((81, 162, 218)) > 15, "wallpaper": near((50, 95, 235)) > 150}
sys.exit(0 if found[sys.argv[2]] else 1)
PY
}
# KDE counts a few steps by itself, so send new ones until it closes.
finish() { for n in $(seq 8); do up || break; step "extra$n"; sleep .3; done; for _ in $(seq 20); do up || break; sleep .1; done; if up; then echo "FAIL $1"; fails=$((fails + 1)); kill "$p"; else wait "$p"; equal "$1" $? 0; fi; }
splash normal; shot first 0; step one; shot late 1.2; check "still open before the last step" up; check "logo is visible" sees late logo; check "wallpaper is visible" sees late wallpaper
finish "closes by itself at the end"; equal "messages" "$(grep -vc '^$' "$HOME/normal.log")" 0; cat "$HOME/normal.log"
# A login must not suffer when a picture is missing or animations are off.
mv "$HOME/.local/share/wallpapers/SantauraDark" "$HOME/gone"; splash plain; shot no-wallpaper 1.2; check "opens without the wallpaper" up; check "logo is visible without the wallpaper" sees no-wallpaper logo; finish "and closes"
mv "$HOME/gone" "$HOME/.local/share/wallpapers/SantauraDark"; kwriteconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor 0
splash still; shot no-animation .8; check "opens with animations off" up; check "logo is visible with animations off" sees no-animation logo; check "wallpaper is visible with animations off" sees no-animation wallpaper; finish "and closes again"
echo "failures: $fails"

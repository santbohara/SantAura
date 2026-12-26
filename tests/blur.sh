#!/usr/bin/env bash
# usage: blur.sh options   what --blur, --normal, an update and uninstalling leave on the disk
#        blur.sh apps      whether the apps are really see-through, readable and quick to start
#        blur.sh menus     the same for the menus of the desktop, the taskbar and Dolphin
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/kwin.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"; source scripts/common.sh
install() { ./install.sh --keep-panel "$@" >"$HOME/install.log" 2>&1; }
# What the login script would set
setting() { (unset QT_PLUGIN_PATH QT_QPA_GENERIC_PLUGINS; source "$SESSION_ENV"; echo "${QT_QPA_GENERIC_PLUGINS:-none}"); }
leftovers() { ls -d "$STATE/blur" "$DATA"/union/styles/santaura-dark-* 2>/dev/null; true; }
on="santaurablur:$STATE/blur"

if [[ $1 == options ]]; then
    install; equal "a new install" "$? $(<"$STATE/look") $(setting) $(leftovers)" "0 normal none "
    files=("$DATA/plasma/desktoptheme/Santaura-Dark/widgets/panel-background.svg" "$DATA/color-schemes/SantauraDark.colors" "$DATA/union/styles/santaura-dark/contents/css/santaura.css")
    normal=$(cat "${files[@]}" | sha256sum)
    install --blur; equal "--blur" "$? $(<"$STATE/look") $(setting)" "0 blur $on"
    equal "the extra app styles are hidden in System Settings" "$(grep -l '"hidden": true' "$DATA"/union/styles/*/metadata.json | wc -l)" 2
    install; equal "an update keeps the blur" "$? $(<"$STATE/look") $(setting)" "0 blur $on"
    echo /usr/lib64/libQt6Core.so.6.0.0 >"$STATE/blur/built-for"; equal "after a Qt update the normal look is used" "$(setting)" none
    install; equal "installing again brings the blur back" "$(setting)" "$on"
    install --normal; equal "--normal" "$? $(<"$STATE/look") $(setting) $(leftovers)" "0 normal none "
    equal "--normal is the same as before the blur" "$(cat "${files[@]}" | sha256sum)" "$normal"
    install; equal "an update keeps --normal" "$(<"$STATE/look")" normal
    cp src/blur/blur.cpp "$HOME/"; echo 'this is not C++' >>src/blur/blur.cpp; rm -rf build/blur
    install --blur; equal "a helper that cannot be built does not stop the install" "$? $(setting)" "0 none"
    check "the message says why" grep -q "could not be built, so apps keep the normal look" "$HOME/install.log"
    cp "$HOME/blur.cpp" src/blur/; install; equal "the next install builds it" "$(setting)" "$on"
    ./uninstall.sh >"$HOME/uninstall.log" 2>&1; equal "uninstall" "$? $(leftovers)" "0 "
    check "login script removed" test ! -e "$SESSION_ENV"
    echo "failures: $fails"; exit
fi

# The usual colour of a part of the picture: red minus blue. Our grey gives about 0; the orange wallpaper shows through as more.
tint() { python3 -W ignore - "$SHOTS/$1.png" "$2" <<'PY'
import sys
from PIL import Image
(r, g, b), = [max(i.getcolors(1 << 24))[1] for i in [Image.open(sys.argv[1]).convert("RGB").crop(tuple(map(int, sys.argv[2].split(","))))]]
print(r - b)
PY
}
clear() { local t; t=$(tint "$1" "$2"); echo "     $1 $2: $t"; ((t >= 8 && t <= 60)); }
solid() { local t; t=$(tint "$1" "$2"); echo "     $1 $2: $t"; ((t > -6 && t < 4)); }
place() { sleep .8; kwin "$(win "$1") w.frameGeometry = {x: 300, y: 200, width: 1200, height: 800};" .3; }
side=320,500,480,980 page=900,400,1480,960
effect() { dbus-send --session --print-reply --dest=org.kde.KWin /Effects "org.kde.kwin.Effects.$1" string:blur >/dev/null; }
# Time until Dolphin answers
started() {
    local from; from=$(date +%s%N); "$@" dolphin "$HOME" >"$HOME/start.log" 2>&1 & app=$!
    for _ in $(seq 160); do dbus-send --session --print-reply --dest=org.kde.dolphin-$app /dolphin/Dolphin_1 org.freedesktop.DBus.Peer.Ping >/dev/null 2>&1 && break; sleep .05; done
    ms=$((($(date +%s%N) - from) / 1000000))
}
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent  # no drives, networks or passwords in here
kwriteconfig6 --file plasma-welcomerc --group General --key LastSeenVersion 99.0.0
kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true; dbus-send --session --type=signal /KWin org.kde.KWin.reloadConfig; effect loadEffect
install --blur; equal "install exit code" $? 0; source "$SESSION_ENV"
python3 -c 'from PIL import Image; Image.new("RGB", (1920, 1200), "#ff9a1e").save("'"$HOME"'/orange.png")'
plasmashell --no-respawn >"$HOME/shell.log" 2>&1 & shell_up; plasma-apply-wallpaperimage "$HOME/orange.png" >/dev/null 2>&1

# Behind the window are stripes: blurred they are one even colour, and sharp they are not.
even() { python3 -W ignore -c 'import sys; from PIL import Image; r = [p[0] for p in Image.open(sys.argv[1]).convert("RGB").crop(tuple(map(int, sys.argv[2].split(",")))).getdata()]; print(max(r) - min(r)); sys.exit(max(r) - min(r) > 6)' "$SHOTS/$1.png" "$2"; }
stripes() {
    python3 -c 'from PIL import Image; i = Image.new("RGB", (1920, 1200), "#2a6fd6"); [i.paste("#ffd23c", (x, 0, x + 40, 1200)) for x in range(0, 1920, 80)]; i.save("'"$HOME"'/stripes.png")'
    plasma-apply-wallpaperimage "$HOME/stripes.png" >/dev/null 2>&1
}
mouse() { python3 tests/pointer.py "$@"; }
light() { python3 -c 'import sys; from PIL import Image; sys.exit(min(max(Image.open(sys.argv[1]).convert("RGB").crop(tuple(map(int, sys.argv[2].split(",")))).getcolors(1 << 24))[1]) < 200)' "$SHOTS/$1.png" "$2"; }

if [[ $1 == menus ]]; then
    desktop=1510,370,1830,510 gap=1520,412,1800,413
    menu() { sleep .3; mouse 1500 300 right; shot "$1" "${2:-.7}"; mouse key escape; }
    sleep 1; menu desktop; check "the desktop's menu is see-through" clear desktop $desktop
    mouse 1500 300 right; mouse 1540 345 glide; shot submenu .8; check "and so is a menu next to it" clear submenu 1240,400,1480,600; mouse key escape; mouse key escape
    mouse 30 1172 right; shot taskbar .7; check "the taskbar's menu is see-through" clear taskbar 50,990,250,1140
    # Inside this settings window menus open on top of its page.
    mouse 162 1022 click; sleep 2.5; kwin "workspace.windowList().forEach(w => { if (w.normalWindow) w.frameGeometry = {x: 300, y: 180, width: 900, height: 700}; });" .5
    mouse 846 354 right; shot inside .6; check "a menu inside a window is solid" solid inside 750,380,920,560; check "and nothing shows through it" even inside 735,436,850,439
    mouse key escape; kwin "workspace.windowList().forEach(w => { if (w.normalWindow) w.closeWindow(); });"
    # Most of this menu is below the window.
    started env; sleep .8; kwin "$(win dolphin) w.frameGeometry = {x: 300, y: 200, width: 1200, height: 500};" .3
    mouse 1100 640 right; shot dolphin .8; check "Dolphin's menu is see-through" clear dolphin 1110,720,1330,960; mouse key escape; kill $app
    stripes; menu stripes 1; check "what is behind the menu is blurred" even stripes $gap; plasma-apply-wallpaperimage "$HOME/orange.png" >/dev/null 2>&1
    mouse 1500 300 right; sleep .5; mouse 1560 422 click; sleep 1.5
    child=; for p in $(pgrep -x konsole); do grep -qz "^HOME=$HOME$" "/proc/$p/environ" && child=$p; done
    check "programs started from the desktop are not changed" bash -c "[[ -n '$child' ]] && ! grep -qz '^UNION_STYLE_NAME=' /proc/$child/environ"; kill ${child:+$child}
    plasma-apply-colorscheme BreezeLight >/dev/null; sleep 1; menu light; check "another colour scheme is followed" light light $desktop
    plasma-apply-colorscheme SantauraDark >/dev/null; sleep 1; menu back; check "and ours comes back" clear back $desktop
    effect unloadEffect; sleep 1; menu no-effect; check "without KDE's Blur effect menus are solid" solid no-effect $desktop
    effect loadEffect; sleep 1; menu effect; check "and see-through again with it" clear effect $desktop
    check "the desktop is still running" pgrep -u "$UID" -x plasmashell; grep -hiE 'No such plugin|segfault|ASSERT failure' "$HOME"/*.log | sort | uniq -c | head -5
    echo "failures: $fails"; exit
fi

started env; blurred=$ms; kill $app; wait $app 2>/dev/null; started env -u QT_QPA_GENERIC_PLUGINS; plain=$ms; kill $app; wait $app 2>/dev/null
echo "     Dolphin starts in $blurred ms with blur, $plain ms without"; check "Dolphin starts as fast" test "$blurred" -lt $((plain + 500))

started env; place dolphin; sleep 1.2; shot dolphin .5
check "Dolphin's places are see-through" clear dolphin $side; check "Dolphin's files are see-through" clear dolphin $page
dbus-send --session --print-reply --dest=org.kde.dolphin-$app /dolphin/Dolphin_1 org.kde.KMainWindow.activateAction string:open_terminal >/dev/null; sleep 1.5
child=; for p in $(pgrep -x konsole); do grep -qz "^HOME=$HOME$" "/proc/$p/environ" && child=$p; done
check "programs started from Dolphin are not changed" bash -c "[[ -n '$child' ]] && ! grep -qz '^UNION_STYLE_NAME=' /proc/$child/environ"; kill ${child:+$child}
plasma-apply-colorscheme BreezeLight >/dev/null; shot light 1.5; check "another colour scheme is followed" light light 1380,880,1420,920
plasma-apply-colorscheme SantauraDark >/dev/null; shot back 1.5; check "and ours comes back" clear back $page
check "Dolphin is still open" kill -0 $app; kill $app

declare -A pid
for a in systemsettings plasma-systemmonitor plasma-discover kcalc; do
    $a $([[ $a != systemsettings ]] || echo kcm_access) >"$HOME/$a.log" 2>&1 & pid[$a]=$!; sleep 3; place ${a#plasma-}; shot $a .8
    if [[ $a == kcalc ]]; then check "$a is not changed" solid $a 320,260,1480,980
    else check "$a is see-through" clear $a $side; check "$a's page is see-through" clear $a $page; fi
    check "$a is still open" kill -0 ${pid[$a]}; kill ${pid[$a]}; wait ${pid[$a]} 2>/dev/null
done
stripes; started env; place dolphin; python3 tests/pointer.py 700 218 drag 760 240 2.6 & drag=$!; shot drag 1.1; check "the picture shows the drag" kill -0 $drag; check "the blur stays while dragging" even drag 1000,800,1400,801
wait $drag; kill $app; plasma-apply-wallpaperimage "$HOME/orange.png" >/dev/null 2>&1
effect unloadEffect; started env; place dolphin; shot no-effect 2.2; check "without KDE's Blur effect apps are solid" solid no-effect $page; kill $app
grep -hiE 'No such plugin|segfault|ASSERT failure' "$HOME"/*.log | sort | uniq -c | head -5
echo "failures: $fails"

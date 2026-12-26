#!/usr/bin/env bash
# The desktop's right-click menu: look, Refresh, and what happens after a Plasma update.
source "$(dirname "$0")/lib.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"; mkdir -p "$HOME"/{Desktop,Documents}; source scripts/common.sh
kwriteconfig6 --file plasma-welcomerc --group General --key LastSeenVersion 99.0.0
./install.sh --keep-panel >"$HOME/install.log" 2>&1; equal "install exit code" $? 0; grep 'Desktop menu' "$HOME/install.log"
plasmashell --no-respawn >"$HOME/shell.log" 2>&1 & check "plasmashell starts" shell_up; sleep 2.5
touch "$HOME/Desktop/a file.txt"; sleep 1.5
equal "a plain click reads nothing" "$(python3 tests/folder_reads.py "$HOME/Desktop" python3 tests/pointer.py 1500 900 click)" 0
python3 tests/pointer.py 700 300 right; sleep .8
equal "Refresh reads the folder again" "$(python3 tests/folder_reads.py "$HOME/Desktop" python3 tests/pointer.py 780 320 click)" 1
python3 tests/pointer.py 700 300 right; sleep .6; python3 tests/pointer.py 820 350 glide; shot menu .5; python3 tests/pointer.py 1700 900 click; sleep .4
python3 tests/pointer.py 40 40 right; sleep .3; shot file-menu .5; python3 tests/pointer.py 1700 900 click; sleep .3
check "plasmashell alive" pgrep -P $$ -x plasmashell
equal "no QML errors in the desktop view" "$(grep -c 'FolderViewLayer.qml' "$HOME/shell.log")" 0
# Plasma updates, tried on a copy of the system files.
export SANTAURA_SYSTEM_DATA=$HOME/system; view=$DATA/plasma/plasmoids/org.kde.desktopcontainment; layer=contents/ui/FolderViewLayer.qml
mkdir -p "$SANTAURA_SYSTEM_DATA/plasma/plasmoids"; cp -r /usr/share/plasma/plasmoids/org.kde.desktopcontainment "$SANTAURA_SYSTEM_DATA/plasma/plasmoids/"; new=$SANTAURA_SYSTEM_DATA/plasma/plasmoids/org.kde.desktopcontainment
menu=$STATE/desktop-menu
equal "nothing to do when nothing changed" "$($menu apply)" "up to date"
echo "// newer" >>"$new/contents/ui/main.qml"; equal "an update makes the copy again" "$($menu apply)" "refresh entry added"
check "the copy has the updated file" cmp "$new/contents/ui/main.qml" "$view/contents/ui/main.qml"
equal "only the patched file differs" "$(diff -rq "$new" "$view" | grep -v 'santaura-dark.txt' | wc -l)" 1
sed -i 's/updateContextualActions/renamedByKde/' "$new/$layer"; echo "different menu: $($menu apply)"; check "a different menu falls back to KDE's own" test ! -e "$view"
mkdir -p "$view"; touch "$view/mine"; echo "own copy: $($menu apply)"; $menu remove; check "someone else's copy is left alone" test -e "$view/mine"
login() { sh -c ". '$SESSION_ENV'; echo \"\$QT_PLUGIN_PATH\""; }
equal "login turns our frame on" "$(login)" "$STATE/frame/plugins"
echo /usr/lib64/libkdecorations3.so.6.9.0 >"$STATE/frame/built-for"; equal "after a Plasma update KDE's frame is used" "$(login)" ""
equal "login script is valid sh" "$(sh -c ". '$SESSION_ENV' && echo ok")" ok
echo "failures: $fails"

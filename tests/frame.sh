#!/usr/bin/env bash
# Our window frame on real apps, in every state. Start with FRAME=1 tests/session.sh ...
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/kwin.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"
kwriteconfig6 --file plasma-welcomerc --group General --key LastSeenVersion 99.0.0
plasmashell --no-respawn >"$HOME/shell.log" 2>&1 & check "plasmashell starts" shell_up; sleep 1
./install.sh >"$HOME/install.log" 2>&1; equal "install exit code" $? 0; sleep 1.5
info() { dbus-send --session --print-reply --dest=org.kde.KWin /KWin org.kde.KWin.supportInformation; }
equal "KWin uses our frame" "$(info | grep -c 'Plugin: org.santaura.frame')" 1
printf 'one\ntwo\n' >"$HOME/notes.txt"
kcalc >"$HOME/kcalc.log" 2>&1 & a=$!; sleep 1.5; kwrite "$HOME/notes.txt" >"$HOME/kwrite.log" 2>&1 & b=$!; sleep 2.5
kwin "$(win kcalc) w.frameGeometry = {x: 200, y: 150, width: 520, height: 560};"
kwin "$(win kwrite) w.frameGeometry = {x: 640, y: 260, width: 900, height: 640}; workspace.activeWindow = w;"
shot normal .6
python3 tests/pointer.py 1517 278 glide; shot hover-close .5
python3 tests/pointer.py 1483 278 glide; shot hover-max .5
python3 tests/pointer.py 1483 278 click; shot maximised .8
python3 tests/pointer.py 1869 18 click; sleep .8; kwin "$(win kwrite) workspace.activeWindow = w; workspace.slotWindowQuickTileLeft();"; shot tiled .8
kwin "$(win kwrite) w.tile = null; w.frameGeometry = {x: 640, y: 260, width: 300, height: 220};"; shot small .6
kwin "$(win kcalc) workspace.activeWindow = w;"; python3 tests/pointer.py 1700 1000; shot other-active .6
python3 tests/pointer.py 697 168 click; sleep 1.2; check "the close button closes the window" bash -c "! kill -0 $a 2>/dev/null"
check "the other window stays open" kill -0 $b
echo "failures: $fails"

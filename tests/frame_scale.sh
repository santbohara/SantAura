#!/usr/bin/env bash
# The window frame, a dialog and the Window Decorations page, at a display scale. usage: frame_scale.sh <scale>, with FRAME=1
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/kwin.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"
kwriteconfig6 --file plasma-welcomerc --group General --key LastSeenVersion 99.0.0
output=$(kscreen-doctor -j | python3 -c 'import json,sys; print(json.load(sys.stdin)["outputs"][0]["name"])')
kscreen-doctor "output.$output.scale.$1" >/dev/null 2>&1; sleep 1
equal "display scale" "$(kscreen-doctor -j | python3 -c 'import json,sys; print(json.load(sys.stdin)["outputs"][0]["scale"])')" "$1"
plasmashell --no-respawn >"$HOME/shell.log" 2>&1 & check "plasmashell starts" shell_up; sleep 1
./install.sh >"$HOME/install.log" 2>&1; equal "install exit code" $? 0; sleep 1.5
systemsettings kcm_kwindecoration >"$HOME/page.log" 2>&1 & p=$!; sleep 5
kwin "$(win systemsettings) w.frameGeometry = {x: 40, y: 40, width: 820, height: 620};"
kdialog --title "Delete file" --warningcontinuecancel "Move notes.txt to the wastebasket?" >/dev/null 2>&1 & d=$!; sleep 2
kwin "$(win kdialog) w.frameGeometry = {x: 780, y: 420, width: 420, height: 170}; workspace.activeWindow = w;"
shot page 1
check "Settings page still open" kill -0 $p; check "dialog still open" kill -0 $d
equal "our frame is in use" "$(dbus-send --session --print-reply --dest=org.kde.KWin /KWin org.kde.KWin.supportInformation | grep -c 'Plugin: org.santaura.frame')" 1
grep -iE 'santaura|cannot load|is not a type' "$HOME/page.log" | head -5
echo "failures: $fails"

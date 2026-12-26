#!/usr/bin/env bash
# GTK 3, GTK 4 and GNOME apps with our theme. Start with FRAME=1 tests/session.sh ...
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/kwin.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"
mkdir -p "$HOME"/{Documents,Pictures,Music,.config/gtk-3.0/assets,.config/gtk-4.0}; echo hi >"$HOME/notes.txt"
kwriteconfig6 --file plasma-welcomerc --group General --key LastSeenVersion 99.0.0
plasmashell --no-respawn >"$HOME/shell.log" 2>&1 & check "plasmashell starts" shell_up
./install.sh >"$HOME/install.log" 2>&1; equal "install exit code" $? 0; cat "$HOME/install.log"; sleep 2
export GTK_A11Y=none NO_AT_BRIDGE=1
# A login starts this service again; it draws the title bar buttons and writes the colours for GTK apps.
kquitapp6 kded6 >/dev/null 2>&1; sleep .5; kded6 >"$HOME/kded.log" 2>&1 & sleep 2
dbus-send --session --print-reply --dest=org.kde.kded6 /kded org.kde.kded6.loadModule string:gtkconfig >/dev/null; sleep 2
equal "GTK theme" "$(gsettings get org.gnome.desktop.interface gtk-theme)" "'Santaura-Dark'"
equal "GTK 3 settings" "$(kreadconfig6 --file "$HOME/.config/gtk-3.0/settings.ini" --group Settings --key gtk-theme-name)" Santaura-Dark
equal "our import is there once" "$(grep -c libadwaita.css "$HOME/.config/gtk-4.0/gtk.css")" 1
check "KDE's saved buttons are out of the way" test ! -e "$HOME/.config/gtk-3.0/window_decorations.css"
equal "KDE passes on our colours and soft lines" "$(sed -nE 's/^@define-color (theme_bg_color|borders)_breeze (#[0-9a-f]+);/\2/p' "$HOME/.config/gtk-3.0/colors.css" | tr '\n' ' ')" "#242426 #1a1a1c "
nautilus --new-window "$HOME" >"$HOME/files.log" 2>&1 & n=$!
# With KDE's add-ons, as some apps have them.
GTK_MODULES=window-decorations-gtk-module:colorreload-gtk-module gtk3-widget-factory >"$HOME/gtk3.log" 2>&1 & g=$!; sleep 4
kwin "$(win autilus) w.frameGeometry = {x: 20, y: 20, width: 880, height: 600};"
kwin "$(win idget) w.frameGeometry = {x: 640, y: 320, width: 1240, height: 780};"
zenity --question --title "Delete file" --text "Move notes.txt to the wastebasket?" >/dev/null 2>&1 & z=$!; sleep 1.5
kwin "$(win enity) w.frameGeometry = {x: 200, y: 700, width: 420, height: 230};"
shot apps 1
kwin "$(win autilus) workspace.activeWindow = w;"; python3 tests/pointer.py 877 42 glide; shot files-close .6
kwin "$(win idget) workspace.activeWindow = w;"; python3 tests/pointer.py 1856 345 glide; shot gtk3-close .6
kwin "$(win idget) w.setMaximize(true, true);"; shot gtk3-max .8
kwin "$(win idget) w.setMaximize(false, false); $(win autilus | sed 's/const w/const f/') f.setMaximize(true, true); workspace.activeWindow = f;"; shot files-max .8
for p in $n $g $z; do kill -0 $p 2>/dev/null || { echo "FAIL an app closed by itself"; fails=$((fails + 1)); }; done
grep -hiE 'css|theme pars|warning.*theme' "$HOME"/{files,gtk3}.log | sort -u | head
echo "failures: $fails"

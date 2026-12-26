#!/usr/bin/env bash
# With KDE's own GTK theme, KDE saves a picture of each title bar button of our frame. None may be empty. Start with FRAME=1 ...
source "$(dirname "$0")/lib.sh"
mkdir -p "$HOME/.config/gtk-3.0/assets" "$HOME/.config/gtk-4.0/assets"; gsettings set org.gnome.desktop.interface gtk-theme Breeze
printf '[Settings]\ngtk-theme-name=Breeze\n' | tee "$HOME/.config/gtk-3.0/settings.ini" >"$HOME/.config/gtk-4.0/settings.ini"
kded6 >"$HOME/kded.log" 2>&1 & sleep 2; dbus-send --session --print-reply --dest=org.kde.kded6 /kded org.kde.kded6.loadModule string:gtkconfig >/dev/null; sleep 2
cd "$HOME/.config/gtk-3.0/assets"
equal "pictures" "$(ls | wc -l)" 24; equal "empty pictures" "$(grep -LE '<(path|polyline|line|circle|ellipse|rect)' ./*.svg | wc -l)" 0
equal "red close buttons" "$(grep -l '#f2616b' close*.svg | wc -l)" 4
echo "failures: $fails"

#!/usr/bin/env bash
# Photograph the calendar, the tray, a tooltip and desktop widgets.
source "$(dirname "$0")/lib.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"
kwriteconfig6 --file plasma-welcomerc --group General --key LastSeenVersion 99.0.0
plasmashell --no-respawn >"$HOME/shell.log" 2>&1 & check "plasmashell starts" shell_up; sleep 1.5
./install.sh >"$HOME/install.log" 2>&1
js 'var d=desktops()[0]; d.addWidget("org.kde.plasma.analogclock",80,80,260,260); d.addWidget("org.kde.plasma.calculator",80,400,300,360);'
sleep 1.5
python3 tests/pointer.py 1834 1170 click; shot calendar 2; python3 tests/pointer.py 1834 1170 click; sleep .6
python3 tests/pointer.py 1787 1170 click; shot tray 2; python3 tests/pointer.py 1787 1170 click; sleep .6
python3 tests/pointer.py 960 1170; shot tooltip 2
check "plasmashell alive" pgrep -P $$ -x plasmashell

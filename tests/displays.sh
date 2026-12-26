#!/usr/bin/env bash
# Two displays, and one of them unplugged while it has a taskbar of its own.   (run with DISPLAYS=2)
source "$(dirname "$0")/lib.sh"; cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"; export PATH="$HOME/.local/bin:$PATH" DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent
OURS=kickoff,pager,icontasks,marginsseparator,systemtray,digitalclock,showdesktop
kwriteconfig6 --file plasma-welcomerc --group General --key LastSeenVersion 99.0.0
plasmashell --no-respawn >"$HOME/shell.log" 2>&1 & shell=$!
check "plasmashell starts" shell_up; sleep 1
equal "two displays" "$(js 'print(screenCount)')" 2
second() { kscreen-doctor "output.Virtual-1.$1" >/dev/null 2>&1; sleep 2; }
works() { local name=$1; shift; "$@" >"$HOME/last.log" 2>&1; equal "$name" "$? $(kill -0 $shell 2>/dev/null && echo running || echo crashed)" "0 running"; }
js 'loadTemplate("org.kde.plasma.desktop.defaultPanel")'; sleep 1; js 'var p=panels();p[p.length-1].screen=1'; sleep .5
works "install" ./install.sh --taskbar=left; equal "both taskbars are ours" "$(order)" "$OURS|$OURS"
equal "both displays have the wallpaper" "$(js 'print(desktops().filter(function(d){d.currentConfigGroup=["Wallpaper","org.kde.image","General"];return String(d.readConfig("Image")).indexOf("SantauraDark")!==-1}).length)')" 2; shot both 1
second disable; equal "one is unplugged" "$(js 'print(screenCount)')" 1
works "moving the apps" santaura-taskbar center; works "and back" santaura-taskbar left; works "reset" santaura-taskbar reset; works "update" ./install.sh; shot unplugged .5
second enable; equal "its taskbar is as it was" "$(order)" "$OURS|$OURS"; works "update with both" ./install.sh; equal "nothing is there twice" "$(order)" "$OURS|$OURS"; shot again .5
# Only the unplugged display has a taskbar.
js 'panels().filter(function(p){return p.screen===0})[0].remove()'; sleep .5; second disable
works "reset without a taskbar in sight" santaura-taskbar reset; equal "makes one here" "$(js 'print(panels().filter(function(p){return p.screen===0}).length)')" 1; shot made 1
kill $shell; echo "failures: $fails"

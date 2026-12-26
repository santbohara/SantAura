#!/usr/bin/env bash
# The taskbar at each edge of the screen: same icons everywhere, and an update leaves it where it is.
source "$(dirname "$0")/lib.sh"; cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"; export PATH="$HOME/.local/bin:$PATH" DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent
kwriteconfig6 --file plasma-welcomerc --group General --key LastSeenVersion 99.0.0
plasmashell --no-respawn >"$HOME/shell.log" 2>&1 &
check "plasmashell starts" shell_up; sleep 1
./install.sh --taskbar=left >"$HOME/install.log" 2>&1; equal "install exit code" $? 0
js 'panels()[0].widgets("org.kde.plasma.icontasks").forEach(function(w){w.currentConfigGroup=["General"];w.writeConfig("launchers",["systemsettings","org.kde.dolphin","org.mozilla.firefox","org.kde.discover"].map(function(n){return "applications:"+n+".desktop"}));w.reloadConfig()})'
dolphin "$HOME" >"$HOME/dolphin.log" 2>&1 & sleep 2.5
edge() { js 'print(panels()[0].location+" "+panels()[0].height+" "+panels().length)'; }
move() { js "panels()[0].location='$1'"; python3 tests/pointer.py 960 600; }
for e in bottom top right left; do
    move $e; shot $e 1.5; read -r size step < <(python3 tests/app_icons.py "$SHOTS/$e.png" $e)
    echo "     $e: icons of $size px, $step px apart"; check "$e: icons are full size" test "$size" -ge 26 -a "$size" -le 30; check "$e: and close together" test "$step" -ge 48 -a "$step" -le 52
done
# It is on the left now.
kde=$(order); ./install.sh >>"$HOME/install.log" 2>&1; equal "an update leaves it at the edge" "$(edge)" "left 44 1"; equal "with everything in it" "$(order)" "$kde"
equal "the apps can go to the middle" "$(santaura-taskbar center)" center; shot middle 1.5; equal "still at the edge" "$(edge)" "left 44 1"
plasma-apply-lookandfeel -a org.kde.breezedark.desktop --resetLayout >/dev/null 2>&1; sleep 2.5; plasma-apply-lookandfeel -a org.santaura.dark --resetLayout >/dev/null 2>&1; sleep 2.5
equal "there again after another theme" "$(edge)" "left 44 1"
plasma-apply-lookandfeel -a org.kde.breezedark.desktop --resetLayout >/dev/null 2>&1; sleep 2.5; js 'panels()[0].location="top"'; sleep .5
santaura-taskbar reset >/dev/null; equal "another theme's bar goes to the bottom" "$(edge)" "bottom 44 1"
# "Fit content" in KDE's settings makes the bar as short as what is in it. Earlier versions had a spacer in it, which kept it wide.
logo() { python3 -W ignore -c 'import sys;from PIL import Image;d=Image.open(sys.argv[1]).convert("RGB").crop((int(sys.argv[2]),1140,int(sys.argv[3]),1200)).getdata();sys.exit(sum(r<110 and 130<g<190 and b>190 for r,g,b in d)<150)' "$SHOTS/$1.png" $2; }
corner() { logo $1 "8 60"; }
ours=kickoff,pager,icontasks,marginsseparator,systemtray,digitalclock,showdesktop
santaura-taskbar left >/dev/null; shot full 1.5; check "full width: the launcher is in the corner" corner full
js 'var p=panels()[0];p.lengthMode="fit";p.height=52'; shot fit 1.5; equal "fit content: it is not" "$(corner fit; echo $?)" 1
js 'var p=panels()[0],s=p.addWidget("org.kde.plasma.panelspacer");p.widgets("org.kde.plasma.icontasks").forEach(function(w){w.currentConfigGroup=["General"];w.writeConfig("fill",false);w.reloadConfig()})'; sleep .5
js 'panels()[0].widgets("org.kde.plasma.panelspacer")[0].index=3'; sleep .5; shot spacer 1; check "a spacer keeps it wide" corner spacer
./install.sh >>"$HOME/install.log" 2>&1; equal "an update removes it" "$(order)" $ours; shot updated 1.5; check "the launcher still has its logo" logo updated "700 770"; equal "and leaves the width alone" "$(corner updated; echo $?) $(js 'print(panels()[0].lengthMode)')" "1 fit"; equal "and the height" "$(edge)" "bottom 52 1"
js 'panels()[0].widgets("org.kde.plasma.icontasks").forEach(function(t){var s=panels()[0].addWidget("org.kde.plasma.panelspacer");s.currentConfigGroup=["General"];s.writeConfig("expanding",false);s.writeConfig("length",30);s.reloadConfig()});panels()[0].addWidget("org.kde.plasma.marginsseparator")'; sleep .5
./install.sh >>"$HOME/install.log" 2>&1; equal "a space the user added stays, and a second one of a kind" "$(order)" $ours,panelspacer,marginsseparator
santaura-taskbar reset >/dev/null; equal "reset puts everything back" "$(edge) $(js 'print(panels()[0].lengthMode)') $(order)" "bottom 44 1 fill $ours,marginsseparator"; shot reset 1.5; check "at full width" corner reset
check "plasmashell alive" pgrep -P $$ -x plasmashell
echo "failures: $fails"

#!/usr/bin/env bash
# usage: switch.sh themes|repair   (run with FRAME=1)
# Switching to another global theme and back must bring our taskbar back, and so must install.sh and "reset".
source "$(dirname "$0")/lib.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"; export PATH="$HOME/.local/bin:$PATH"
OURS=kickoff,pager,icontasks,marginsseparator,systemtray,digitalclock,showdesktop
CENTRE=kickoff,pager,panelspacer,icontasks,panelspacer,marginsseparator,systemtray,digitalclock,showdesktop
PINS=applications:systemsettings.desktop,preferred://browser
read_key() { js "panels()[0].widgets('org.kde.plasma.$1').forEach(function(w){w.currentConfigGroup=['$2'];print(w.readConfig('$3'))})"; }
state() { echo "$(js 'print(panels().length+" "+panels()[0].location+" "+panels()[0].height+" "+panels()[0].floating+" "+panels()[0].lengthMode)') $(read_key kickoff General icon | sed 's|.*/||') $(read_key digitalclock Appearance fontSize) $(read_key showdesktop General icon) $(read_key icontasks General launchers)"; }
theme() { plasma-apply-lookandfeel -a "$@" >>"$HOME/theme.log" 2>&1; sleep 2.5; }
kwriteconfig6 --file plasma-welcomerc --group General --key LastSeenVersion 99.0.0
plasmashell --no-respawn >"$HOME/shell.log" 2>&1 &
check "plasmashell starts" shell_up; sleep 1.5
js "panels()[0].widgets('org.kde.plasma.icontasks').forEach(function(w){w.currentConfigGroup=['General'];w.writeConfig('launchers','$PINS'.split(','))})"
./install.sh --taskbar=left >"$HOME/install.log" 2>&1; equal "install exit code" $? 0
want=$(state); echo "state: $want"; equal "installed" "$(order)" $OURS; equal "pins kept" "${want##* }" "$PINS"; shot installed .8
if [[ $1 == themes ]]; then
    theme org.kde.breezedark.desktop --resetLayout; shot other .3
    theme org.santaura.dark --resetLayout; equal "back with its layout" "$(order)" $OURS; equal "same look and pins" "$(state)" "$want"; shot back .3
    equal "desktop menu still short" "$(kreadconfig6 --file plasma-org.kde.plasma.desktop-appletsrc --group ActionPlugins --group 0 --group "RightButton;NoModifier" --key _logout)" false
    python3 tests/pointer.py 900 500 right; shot menu .8; python3 tests/pointer.py key escape
    santaura-taskbar center >/dev/null; theme org.kde.breeze.desktop --resetLayout; theme org.santaura.dark --resetLayout
    equal "the centre is remembered too" "$(order)" $CENTRE
    theme org.kde.breezedark.desktop --resetLayout; theme org.santaura.dark; equal "without its layout the other bar stays" "$(order | grep -c panelspacer)" 0
    equal "reset" "$(santaura-taskbar reset left)" left; equal "reset brings it back" "$(order)" $OURS
    equal "reset sets the look" "$(state | cut -d' ' -f1-8)" "$(cut -d' ' -f1-8 <<<"$want")"
else
    # What trying another global theme used to leave behind.
    js 'panels()[0].widgets().forEach(function(w){if(["pager","marginsseparator","showdesktop"].indexOf(w.type.replace("org.kde.plasma.",""))!==-1)w.remove()});panels()[0].addWidget("org.kde.plasma.minimizeall");panels()[0].addWidget("org.kde.plasma.panelspacer")'; sleep .5
    equal "broken on purpose" "$(order)" kickoff,icontasks,systemtray,digitalclock,minimizeall,panelspacer
    ./install.sh --keep-panel >>"$HOME/install.log" 2>&1; equal "--keep-panel leaves it" "$(order)" kickoff,icontasks,systemtray,digitalclock,minimizeall,panelspacer
    ./install.sh >>"$HOME/install.log" 2>&1; equal "install repairs it" "$(order)" $OURS; equal "same look and pins after that" "$(state)" "$want"; shot repaired .8
    santaura-taskbar reset >/dev/null; equal "reset twice changes nothing" "$(order) $(state)" "$OURS $want"
    js 'panels()[0].addWidget("org.kde.plasma.calculator")'; sleep .5; santaura-taskbar reset center >/dev/null; equal "a widget the user added stays" "$(order)" $CENTRE,calculator
    js 'var p=panels()[0];p.location="left";p.widgets().forEach(function(w){if(w.type!=="org.kde.plasma.icontasks")w.remove()})'; sleep 1
    santaura-taskbar reset left >/dev/null; equal "from a bar on the left side" "$(order)" $OURS; equal "at the bottom again" "$(state)" "$want"
    js 'panels().forEach(function(p){p.remove()})'; sleep 1; equal "no taskbar at all" "$(order)" ""
    santaura-taskbar reset >/dev/null; equal "a new one is made" "$(order)" $OURS; equal "with our look and pins" "$(state)" "$want"; shot new 1
fi
check "plasmashell alive" pgrep -P $$ -x plasmashell
grep -E 'santaura.*(Error|error)|layout.js.*rror' "$HOME/shell.log" | head -3
echo "failures: $fails"

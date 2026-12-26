#!/usr/bin/env bash
# Install in the sandbox, open real apps and photograph the result. usage: look.sh center|left
source "$(dirname "$0")/lib.sh"
side=$1; cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"; mkdir -p "$HOME"/{Desktop,Documents,Downloads,Music,Pictures,Videos,Projects}
kwriteconfig6 --file plasma-welcomerc --group General --key LastSeenVersion 99.0.0
plasmashell --no-respawn >"$HOME/shell.log" 2>&1 &
check "plasmashell starts" shell_up; sleep 1.5
[[ -d ${2:-} ]] && { mkdir -p "$HOME/.local/share"; cp -r "$2"/. "$HOME/.local/share/"; }
./install.sh --taskbar="$side" >"$HOME/install.log" 2>&1; equal "install exit code" $? 0
js 'panels()[0].widgets("org.kde.plasma.icontasks").forEach(function(w){w.currentConfigGroup=["General"];w.writeConfig("launchers",["systemsettings","org.gnome.Nautilus","org.mozilla.firefox","SanTerm","claude-desktop-unofficial","org.kde.korganizer","com.microsoft.VSCode","sanly","org.kde.dolphin","org.kde.elisa"].map(function(n){return "applications:"+n+".desktop"}));w.reloadConfig()})'
dolphin "$HOME" >"$HOME/dolphin.log" 2>&1 & a=$!; sleep 2; systemsettings kcm_animations >"$HOME/settings.log" 2>&1 & b=$!
sleep 4; shot "$side-desktop" 1
notify-send -a "Sant Aura Dark" -i preferences-desktop-theme-global "Theme installed" "Everything is ready to use." ; shot "$side-notify" 1.5
python3 tests/pointer.py 30 1170 click; shot "$side-launcher" 2
check "bar is $side in the picture" python3 tests/bar_position.py "$SHOTS/$side-desktop.png" "$side"; python3 tests/bar_position.py "$SHOTS/$side-desktop.png" "$side"
check "show desktop icon is ours" python3 tests/desk_icon.py "$SHOTS/$side-desktop.png"; python3 tests/desk_icon.py "$SHOTS/$side-desktop.png"
other=$([[ $side == left ]] && echo center || echo left); python3 tests/pointer.py 960 40 click; santaura=$HOME/.local/bin/santaura-taskbar
$santaura $other >/dev/null; shot "$side-to-$other" 1.5; check "after switching, bar is $other in the picture" python3 tests/bar_position.py "$SHOTS/$side-to-$other.png" "$other"
$santaura $side >/dev/null; shot "$side-back" 1.5; check "and $side again" python3 tests/bar_position.py "$SHOTS/$side-back.png" "$side"
for p in $a $b; do check "app $p alive" kill -0 $p; done; check "plasmashell alive" pgrep -P $$ -x plasmashell
grep -hiE 'warn|error|fail|svg' "$HOME"/{shell,dolphin,settings}.log | grep -viE 'bluez|upower|networkmanager|polkit|powerdevil|akonadi|kactivit' | cut -c1-170 | sort | uniq -c | sort -rn | head -14

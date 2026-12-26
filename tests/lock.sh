#!/usr/bin/env bash
# The lock screen, really locked. Run it with lock_session.sh instead of session.sh.
# usage: lock.sh use | open | quick | wrong | broken | settings | displays   (displays: with DISPLAYS=2)
source "$(dirname "$0")/lib.sh"; cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"; source scripts/common.sh; export PATH="$HOME/.local/bin:$PATH"; from=$(date +%s)
page=$DATA/plasma/shells/org.santaura.lock/contents/lockscreen; log=$HOME/../service.log
point() { python3 tests/pointer.py "$@"; }
locked() { dbus-send --session --print-reply --dest=org.freedesktop.ScreenSaver /ScreenSaver org.freedesktop.ScreenSaver.GetActive 2>/dev/null | awk '/boolean/ {print $2}'; }
lock() { dbus-send --session --print-reply --dest=org.freedesktop.ScreenSaver /ScreenSaver org.freedesktop.ScreenSaver.Lock >/dev/null 2>&1; sleep 2.5; }
wake() { point 700 900; point 720 910; sleep .6; }
answer() { point type "$1"; point key enter; sleep "${2:-1.5}"; }
# Our round blue button next to the password; KDE's own page has nothing blue there.
ours() { python3 -W ignore -c 'import sys;from PIL import Image;d=Image.open(sys.argv[1]).convert("RGB").crop((1072,876,1080,902)).getdata();sys.exit(sum(r<70 and 90<g<130 and b>200 for r,g,b in d)<100)' "$SHOTS/$1.png"; }
theirs() { ! ours "$1"; }
ours_log() { log_since "$from" | cat - "$HOME/../kwin.log" | grep -F "$page/" | sort | uniq -c; }
unlocks() { lock; wake; shot "$1" .4; check "$1: $2" $2 "$1"; answer Secret-1; equal "$1: the right password opens it" "$(locked)" false; }
kwriteconfig6 --file plasma-welcomerc --group General --key LastSeenVersion 99.0.0
plasmashell --no-respawn >"$HOME/shell.log" 2>&1 & shell=$!
check "plasmashell starts" shell_up; sleep 1
[[ $1 != use ]] || unlocks before theirs
./install.sh --taskbar=left >"$HOME/install.log" 2>&1; equal "install exit code" $? 0
case $1 in
use)
    equal "KWin's setting" "$(cat "$STATE/lock.env")" PLASMA_DEFAULT_SHELL=org.santaura.lock; equal "KWin reads it from there" "$(grep -v '^#' "$LOCK_SERVICE" | tr '\n' ' ')" "[Service] EnvironmentFile=-$STATE/lock.env "
    lock; equal "locked" "$(locked)" true; shot idle .3
    point key enter; shot woken .8; check "Enter wakes it" ours woken; point key escape; sleep 1.5; point 700 900; sleep .5; point type " "; sleep .5
    answer wrong; shot wrong .1; equal "a wrong password does not open it" "$(locked)" true; sleep 2.5
    answer "" 1; equal "nor does an empty one" "$(locked)" true; sleep 2.5
    point 1778 1116 click; point 1846 1116 click; sleep .3; equal "sleep and switch user" "$(grep -oE '^(Suspend|SwitchToGreeter)' "$log" | tr '\n' ' ')" "Suspend SwitchToGreeter "
    point key capslock; shot capslock .5; point key capslock
    amber() { python3 -W ignore -c 'import sys;from PIL import Image;d=Image.open(sys.argv[1]).convert("RGB").crop((760,915,1160,980)).getdata();sys.exit(0 if sum(r>200 and 130<g<190 and b<110 for r,g,b in d)>60 else 1)' "$SHOTS/$1.png"; }
    check "Caps Lock hint is shown" amber capslock
    point type abc; point key escape; sleep 1.5; equal "Escape keeps it locked" "$(locked)" true
    wake; shot again .3; answer Secret-1; equal "after Escape the field was empty and the right password opens it" "$(locked)" false; shot desktop 1
    equal "messages about our files" "$(ours_log)" "" ;;
open)
    lock; answer Secret-1; equal "typing at once" "$(locked)" false; lock; point type " "; sleep .5; answer Secret-1; equal "after waking it with the space bar" "$(locked)" false
    lock; point 1087 889; wake; point type Secret-1; point 1087 889 click; sleep 1.5; equal "with the button" "$(locked)" false
    lock; wake; sleep 11; shot resting .3; check "after a while only the clock is left" theirs resting; wake; answer Secret-1; equal "and it still opens" "$(locked)" false
    kill $shell; wait $shell 2>/dev/null; plasmashell --no-respawn >>"$HOME/shell.log" 2>&1 & shell=$!; shell_up; sleep 1; bar=$(order)
    kill $shell; wait $shell 2>/dev/null; PLASMA_DEFAULT_SHELL=org.santaura.lock plasmashell --no-respawn >>"$HOME/shell.log" 2>&1 & shell=$!; shell_up; sleep 1.5; equal "a desktop started with the setting has the same taskbar" "$(order)" "$bar"
    equal "messages about our files" "$(ours_log)" "" ;;
quick|wrong)
    # After a wrong password the system waits 2 seconds. What is typed meanwhile must neither get lost nor block the page.
    opens() { local t=0; while [[ $(locked) == true && $t -lt 50 ]]; do sleep .1; t=$((t + 1)); done; equal "$1" "$(locked)" false; [[ $(locked) == false ]] || { point key escape; sleep 6; wake; answer Secret-1; }; }
    if [[ $1 == quick ]]; then for gap in .1 .6 1.2 1.9 2.1 2.6; do lock; wake; answer wrong $gap; [[ $gap != .6 ]] || shot message .1; answer Secret-1 0; opens "wrong, and right after $gap s"; done; else
    lock; wake; point type wrong; point key enter; point key enter; answer "" 0; sleep 2.6; answer Secret-1 0; opens "Enter pressed three times"
    lock; wake; for _ in 1 2 3; do answer no .3; done; answer Secret-1 0; sleep 2.5; opens "three quick wrong ones"
    lock; wake; answer wrong .2; point key escape; sleep 1.5; wake; answer Secret-1 0; opens "wrong, Escape, right"; fi ;;
broken)
    # Whatever is wrong with ours, KDE's own page must come and open.
    cp -r "$page" "$HOME/good"; fresh() { rm -rf "$page"; cp -r "$HOME/good" "$page"; }
    unlocks whole ours
    sed -i 's/^import QtQuick$/import Not.There/' "$page/SantAura.qml"; unlocks bad-import theirs; fresh
    rm "$page/Avatar.qml"; unlocks missing-part theirs; fresh
    sed -i 's/SessionManagement {/SessionManagementGone {/' "$page/SantAura.qml"; unlocks missing-type theirs; fresh
    : >"$page/SantAura.qml"; unlocks empty-file theirs; fresh
    rm "$page/LockScreen.qml"; unlocks missing-page theirs; fresh
    mv "$DATA/plasma/shells/org.santaura.lock" "$HOME/gone"; unlocks missing-package theirs ;;
settings)
    get() { kreadconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image; }
    equal "our wallpaper" "$(get)" "file://$DATA/wallpapers/SantauraDark/"
    kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image file:///usr/share/wallpapers/Next/
    ./install.sh >>"$HOME/install.log" 2>&1; equal "an update keeps the wallpaper you chose" "$(get)" file:///usr/share/wallpapers/Next/; unlocks update ours
    # The password box lets the picture through, but stays dark enough for its white text.
    grey() { python3 -W ignore -c 'import sys;from PIL import Image;v=Image.open(sys.argv[1]).convert("L").getpixel((1000,889));print("     password box:",v);sys.exit(not int(sys.argv[2])<=v<=int(sys.argv[3]))' "$SHOTS/$1.png" $2 $3; }
    python3 -c 'import sys;from PIL import Image;Image.new("RGB",(1920,1200),"#f4f5f8").save(sys.argv[1])' "$HOME/white.png"
    for picture in "$HOME/white.png 95 125" "$DATA/wallpapers/SantauraDark/ 25 60"; do set -- $picture; kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file://$1"; lock; wake; shot box .8; check "password box on ${1##*/home/}" grey box $2 $3; answer Secret-1; done
    kwriteconfig6 --file kscreenlockerrc --group Greeter --group LnF --group General --key alwaysShowClock false
    white() { python3 -W ignore -c 'import sys;from PIL import Image;d=Image.open(sys.argv[1]).convert("L").crop((840,130,1080,270)).getdata();sys.exit(sum(v>235 for v in d)<800)' "$SHOTS/$1.png"; }
    check "there is a clock" white update; unlocks no-clock ours; check "KDE's setting hides it" bash -c "$(declare -f white); ! white no-clock"
    ./install.sh --lock-screen=kde >>"$HOME/install.log" 2>&1; equal "KDE's lock screen can stay" "$(ls -d "$LOCK_SERVICE" "$LOCK_LINK" "$page" "$STATE/lock.env" 2>/dev/null)" ""; unlocks kde theirs
    ./install.sh >>"$HOME/install.log" 2>&1; unlocks kept theirs; ./install.sh --lock-screen=theme >>"$HOME/install.log" 2>&1; unlocks theme ours
    # A newer Plasma: the login script must not switch ours on.
    sed 's/so\.6\.8\./so.6.7./' "$SESSION_ENV" >"$HOME/newer.sh"; sh "$HOME/newer.sh"; check "not used with an untested Plasma" test ! -e "$STATE/lock.env" ;;
displays)
    # Each display keeps its picture; the blue arc is in both. (The password box looks at it too.)
    arcs() { python3 -W ignore -c 'import sys;from PIL import Image;i=Image.open(sys.argv[1]).convert("RGB");sys.exit(not all(b>120 and b>r+60 for r,g,b in (i.getpixel((x+760,560)) for x in (0,1920))))' "$SHOTS/$1.png"; }
    lock; wake; point type Secret; shot both .4; check "both displays have their picture" arcs both; point 2700 900; point 2720 910; sleep .8; shot other .3; point type -1; point key enter; sleep 1.5; equal "typing goes on at the other display" "$(locked)" false
    lock; wake; kscreen-doctor output.Virtual-1.disable >/dev/null 2>&1; sleep 1.5; equal "unplugged: still locked" "$(locked)" true; shot unplugged .3; wake; answer Secret-1; equal "and it opens" "$(locked)" false
    kscreen-doctor output.Virtual-1.enable >/dev/null 2>&1; sleep 1.5; lock; equal "plugged in again" "$(locked)" true; wake; shot again .3; check "and both have their picture" arcs again; answer Secret-1; equal "it opens too" "$(locked)" false ;;
esac
echo "failures: $fails"

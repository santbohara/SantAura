#!/usr/bin/env bash
# The login screen with a stand-in for SDDM's login service: wrong password, right password, power buttons.
# usage: login.sh [plain]   -> plain: without the settings the "silent" theme left on this computer
source "$(dirname "$0")/lib.sh"; P=$(readlink -f "$(dirname "$0")/.."); theme=$HOME/theme; cp -r "$P/build/login/santaura-dark" "$theme"; sed -i "s/^locale=.*/locale=en_US/" "$theme/theme.conf"; from=$(date +%s)
point() { python3 "$P/tests/pointer.py" "$@"; }
python3 "$P/tests/login_service.py" "$HOME/sock" Secret-1 "$HOME/service.log" & service=$!; sleep .3
# The same surroundings as on this computer, left there by the "silent" theme.
[[ ${1:-} == plain ]] || export QML2_IMPORT_PATH=/usr/share/sddm/themes/silent/components/ QT_IM_MODULE=qtvirtualkeyboard
sddm-greeter-qt6 --socket "$HOME/sock" --theme "$theme" >"$HOME/greeter.log" 2>&1 & greeter=$!
shot start 2.5; equal "it reached the login service" "$(cat "$HOME/service.log")" connected
# A blue line along the top of the password field, which only the Tab key brings
line() { python3 -W ignore -c 'import sys;from PIL import Image;d=Image.open(sys.argv[1]).convert("RGB").crop((850,860,1050,874)).getdata();sys.exit(0 if sum(r<90 and 90<g<150 and b>200 for r,g,b in d)>150 else 1)' "$SHOTS/$1.png"; }
point type wrong; shot typed .4; if line typed; then echo "FAIL no line while typing"; fails=$((fails + 1)); else echo "PASS no line while typing"; fi; point key tab; point key backtab; shot tabbed .4; check "the Tab key brings the line" line tabbed
point key enter; shot failed 1.2; equal "a wrong password is refused" "$(tail -1 "$HOME/service.log")" "login $USER wrong plasma.desktop"
# One account: the switcher is still there, for typing another name and for coming back.
point 960 837 click; shot users .6; point key down; point key down; point key enter; shot someone .5; point type guest; point key enter; point type no; point key enter; sleep .9; equal "someone else can log in" "$(tail -1 "$HOME/service.log")" "login guest wrong plasma.desktop"
point key backtab; point key enter; sleep .5; shot back .1; point key down; point key enter; sleep .3
point type x; point key escape; point key capslock; point type x; shot capslock .5; point key escape; point key capslock; point type x; shot nocaps .4; point key escape
amber() { python3 -W ignore -c 'import sys;from PIL import Image;d=Image.open(sys.argv[1]).convert("RGB").crop((760,905,1160,980)).getdata();sys.exit(0 if sum(r>200 and 130<g<190 and b<110 for r,g,b in d)>60 else 1)' "$SHOTS/$1.png"; }
check "Caps Lock hint is shown" amber capslock; if amber nocaps; then echo "FAIL and goes away"; fails=$((fails + 1)); else echo "PASS and goes away"; fi
# Clicking: the empty background must not take the typing away, and the power buttons do what they say.
point 700 300 click; point type x; point key escape; shot cleared .3
for b in "1708 1116 suspend" "1776 1116 reboot" "1853 1116 poweroff"; do set -- $b; point $1 $2 click; sleep .2; equal "$3 button" "$(tail -1 "$HOME/service.log")" "$3"; done
point type Secret-1; point key enter; shot leaving .9; equal "the right password goes through without clicking the field again" "$(tail -1 "$HOME/service.log")" "login $USER right plasma.desktop"
wait $greeter; equal "it closes normally after that" $? 0
equal "messages about our files" "$(log_since "$from" | grep -F "$theme/" | grep -vE "^(Reading|Loading|Loaded)" | sort | uniq -c)" ""
# On a bright picture of your own the password box lets it through, but stays dark enough for its white text.
grey() { python3 -W ignore -c 'import sys;from PIL import Image;v=Image.open(sys.argv[1]).convert("L").getpixel((1000,889));print("     password box:",v);sys.exit(not int(sys.argv[2])<=v<=int(sys.argv[3]))' "$SHOTS/$1.png" $2 $3; }
python3 -c 'import sys;from PIL import Image;Image.new("RGB",(1920,1200),"#f4f5f8").save(sys.argv[1])' "$HOME/white.png"; check "password box on the theme's picture" grey start 25 60
kill $service; rm "$HOME/sock"; printf '[General]\nbackground=%s\ntype=image\n' "$HOME/white.png" >"$theme/theme.conf.user"; python3 "$P/tests/login_service.py" "$HOME/sock" Secret-1 "$HOME/service.log" & service=$!; sleep .3
sddm-greeter-qt6 --socket "$HOME/sock" --theme "$theme" >>"$HOME/greeter.log" 2>&1 & greeter=$!; shot bright 2.5; check "and on a white one" grey bright 95 125; kill $greeter
kill $service; echo "failures: $fails"

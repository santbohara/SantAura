#!/usr/bin/env bash
# The login screen on a computer with several users and session types, and without Qt's on-screen keyboard. usage: login_many.sh [display scale]
source "$(dirname "$0")/lib.sh"; P=$(readlink -f "$(dirname "$0")/.."); theme=$HOME/theme; cp -r "$P/build/login/santaura-dark" "$theme"; sed -i "s/^locale=.*/locale=en_US/" "$theme/theme.conf"; from=$(date "+%F %T")
point() { python3 "$P/tests/pointer.py" "$@"; }; last() { tail -1 "$HOME/service.log"; }
{ grep -vE '^[^:]*:[^:]*:[1-5][0-9]{3}:' /etc/passwd; echo 'alex:x:1000:1000:Alex Morgan:/nohome/alex:/bin/bash'; echo 'sam:x:1001:1001:Sam:/nohome/sam:/bin/bash'; echo 'long:x:1002:1002:A Very Long Name That Does Not Fit In The Space:/nohome/long:/bin/bash'; } >"$HOME/passwd"
mkdir -p "$HOME/sessions" "$HOME/empty"; for n in alpha beta; do printf '[Desktop Entry]\nName=Session %s\nExec=/usr/bin/true\nType=Application\n' "$n" >"$HOME/sessions/$n.desktop"; done
[[ -z ${1:-} ]] || { kscreen-doctor "output.$(kscreen-doctor -j 2>/dev/null | python3 -c 'import json,sys;print(json.load(sys.stdin)["outputs"][0]["name"])').scale.$1" >/dev/null 2>&1; sleep 1; }
python3 "$P/tests/login_service.py" "$HOME/sock" Secret-1 "$HOME/service.log" & service=$!; sleep .3
bwrap --dev-bind / / --ro-bind "$HOME/passwd" /etc/passwd --ro-bind "$HOME/sessions" /usr/share/wayland-sessions --ro-bind "$HOME/empty" /usr/lib64/qt6/qml/QtQuick/VirtualKeyboard \
    sddm-greeter-qt6 --socket "$HOME/sock" --theme "$theme" >/dev/null 2>&1 & greeter=$!
shot start 2.5
if [[ -z ${1:-} ]]; then
    point key backtab; point key enter; shot users .6; for _ in 1 2 3; do point key down; done; point key enter; sleep .3; shot second .3
    point type no; point key enter; sleep .9; equal "another user can be chosen" "$(last | cut -d' ' -f1-3)" "login sam wrong"
    point key backtab; point key enter; sleep .4; for _ in 1 2 3 4; do point key down; done; point key enter; sleep .3; shot someone .3; point type root; point key enter; point type no; point key enter; sleep .9; equal "a name can be typed" "$(last | cut -d' ' -f1-3)" "login root wrong"
    point 60 1116 click; shot sessions .6; point key down; point key down; point key enter; sleep .3
fi
point type no; point key enter; sleep .9; session=$(last | awk '{print $4}'); check "a session is sent ($session)" grep -qE '^(alpha|beta)\.desktop$' <<<"$session"; [[ -n ${1:-} ]] || equal "the chosen session is sent" "$session" beta.desktop
point type Secret-1; point key enter; wait $greeter; equal "logs in and closes normally" "$? $(last | awk '{print $3}')" "0 right"
equal "messages about our files" "$(journalctl --since "$from" -o cat --no-pager 2>/dev/null | grep -F "$theme/" | grep -vE "^(Reading|Loading|Loaded)|VirtualKeyboard" | sort | uniq -c)" ""
kill $service; echo "failures: $fails"

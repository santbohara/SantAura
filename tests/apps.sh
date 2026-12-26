#!/usr/bin/env bash
# Open common apps in our app style and make sure none of them crashes.
source "$(dirname "$0")/lib.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"
./install.sh --keep-panel >"$HOME/install.log" 2>&1; equal "install exit code" $? 0
declare -A pid
for a in konsole kwrite okular gwenview kcalc ark plasma-systemmonitor kolourpaint filelight kfind elisa kmenuedit krdc haruna dragon partitionmanager kcharselect; do
    [[ $a == partitionmanager ]] && continue   # asks for the administrator password
    command -v $a >/dev/null || continue
    $a >"$HOME/$a.log" 2>&1 & pid[$a]=$!; sleep .4
done
sleep 9
for a in "${!pid[@]}"; do check "$a stays open" kill -0 "${pid[$a]}"; done
shot apps .5
for a in kwrite kcalc; do [[ -n ${pid[$a]:-} ]] && kill "${pid[$a]}"; done
echo "style really used by: $(for a in "${!pid[@]}"; do grep -qi 'union' /proc/${pid[$a]}/maps 2>/dev/null && printf '%s ' $a; done)"
grep -hiE 'union|segfault|assert|css' "$HOME"/*.log | cut -c1-160 | sort | uniq -c | sort -rn | head -8
echo "failures: $fails"

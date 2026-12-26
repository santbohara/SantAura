#!/usr/bin/env bash
# Try to break the window frame: many windows, fast changes, new settings. Start with FRAME=1 tests/session.sh ...
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/kwin.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"
./install.sh --keep-panel >"$HOME/install.log" 2>&1; sleep 1.5
kwin_id() { dbus-send --session --print-reply --dest=org.freedesktop.DBus / org.freedesktop.DBus.GetConnectionUnixProcessID string:org.kde.KWin | awk '/uint32/{print $2}'; }
uses_ours() { dbus-send --session --print-reply --dest=org.kde.KWin /KWin org.kde.KWin.supportInformation | grep -q 'Plugin: org.santaura.frame'; }
memory() { awk '/VmRSS/{print int($2/1024)}' "/proc/$k/status"; }
k=$(kwin_id); check "KWin uses our frame" uses_ours
pids=(); for _ in 1 2 3 4 5 6; do kcalc >/dev/null 2>&1 & pids+=($!); done; sleep 3
all='const all = workspace.windowList().filter(w => w.resourceClass.includes("kcalc"));'
kwin "$all all.forEach((w, i) => { w.frameGeometry = {x: 60 + 240 * i, y: 80 + 60 * i, width: 420, height: 480}; });"
before=$(memory)
for n in $(seq 12); do
    kwin "$all for (let n = 0; n < 20; n++) { all.forEach((w, i) => { const g = Object.assign({}, w.frameGeometry); g.width = 300 + (n * 37 + i * 11) % 500; g.height = 300 + (n * 53) % 400; w.frameGeometry = g; }); } all.forEach(w => { w.setMaximize($((n % 2)) == 1, $((n % 3)) == 1); w.keepAbove = !w.keepAbove; w.minimized = $((n % 4)) == 3; }); workspace.activeWindow = all[$((n % 6))];" .1
done
kwin "$all all.forEach(w => { w.minimized = false; w.setMaximize(false, false); });"
for buttons in "MS HIAX" "XIA M" "MSEF HLIAXB" "M IAX"; do
    read -r left right <<<"$buttons"; kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft "$left"; kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight "$right"
    dbus-send --session --type=signal /KWin org.kde.KWin.reloadConfig; sleep .5; [[ $left == MSEF ]] && shot all-buttons .3
done
for lib in org.kde.breeze org.santaura.frame org.kde.breeze org.santaura.frame; do kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library $lib; dbus-send --session --type=signal /KWin org.kde.KWin.reloadConfig; sleep .7; done
check "ours again after switching frames" uses_ours
shot after 1; echo "KWin memory: $before MB before, $(memory) MB after"
check "KWin memory stays level" test "$(memory)" -lt $((before + 60))
equal "KWin never restarted" "$(kwin_id)" "$k"
for p in "${pids[@]}"; do kill -0 "$p" 2>/dev/null || { echo "FAIL a window died"; fails=$((fails + 1)); }; done
kill "${pids[@]}"; sleep 1; check "KWin alive after closing every window" kill -0 "$k"
echo "failures: $fails"

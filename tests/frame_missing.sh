#!/usr/bin/env bash
# When our window frame cannot be built, the install must still finish and use KDE's own frame.
source "$(dirname "$0")/lib.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"; rm -rf build/frame; echo 'this is not C++' >>src/frame/frame.cpp
key() { kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key "$1"; }
install -D /dev/null "$HOME/.local/share/santaura-dark/frame/plugins/org.kde.kdecoration3/org.santaura.frame.so"  # left by an earlier version
./install.sh --keep-panel >"$HOME/install.log" 2>&1; equal "install exit code" $? 0
check "the message says why" grep -q "could not be built, so KDE's own frame is used" "$HOME/install.log"
equal "frame" "$(key library)" org.kde.breeze; equal "frame theme" "$(key theme)" Breeze
check "nothing of ours is left for KWin to load" test ! -e "$HOME/.local/share/santaura-dark/frame/plugins/org.kde.kdecoration3/org.santaura.frame.so"
kdialog --msgbox hello >/dev/null 2>&1 & d=$!; sleep 1.5; check "windows open" kill -0 $d; kill $d
echo "failures: $fails"

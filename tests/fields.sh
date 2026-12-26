#!/usr/bin/env bash
# Text fields: no blue line under the pointer or while typing, only after the Tab key.
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/kwin.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"
./install.sh --keep-panel >"$HOME/install.log" 2>&1; equal "install exit code" $? 0
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent  # no drives, networks or passwords in here
# How many pixels in a part of the picture have the accent colour
blue() { python3 -W ignore - "$SHOTS/$1.png" "$2" "$(python3 -c 'import json; print(json.load(open("tokens.json"))["color"]["accent"])')" <<'PY'
import sys
from PIL import Image
a = bytes.fromhex(sys.argv[3][1:])
i = Image.open(sys.argv[1]).convert("RGB").crop(tuple(map(int, sys.argv[2].split(","))))
print(sum(n for n, c in i.getcolors(1 << 24) if max(abs(x - y) for x, y in zip(a, c)) < 26))
PY
}
no_line() { local n; n=$(blue "$1" "$2"); echo "     $1: $n"; ((n < 20)); }
line() { local n; n=$(blue "$1" "$2"); echo "     $1: $n"; ((n > 40)); }
mouse() { python3 tests/pointer.py "$@"; }

mkdir -p "$HOME/Pictures"; dolphin "$HOME/Pictures" >"$HOME/dolphin.log" 2>&1 & app=$!; sleep 3
kwin "$(win dolphin) w.frameGeometry = {x: 300, y: 180, width: 900, height: 700};" .5; bar=436,205,1165,260
mouse 700 233; shot bar .6; check "Dolphin's location bar has no line under the pointer" no_line bar $bar
mouse 495 233; shot folder .6; check "nor has a folder in it" no_line folder $bar
mouse 1102 233; shot button .6; check "nor a button next to it" no_line button $bar
mouse 700 233 click; shot typing .6; check "nor the bar while typing" no_line typing $bar; mouse key escape
mouse key tab; mouse key tab; shot tab .6; check "the Tab key brings the line" line tab 300,205,1200,260
check "Dolphin is still open" kill -0 $app; kill $app

/usr/libexec/kscreenlocker_greet --testing >"$HOME/lock.log" 2>&1 & app=$!; sleep 3.5; field=790,650,1070,740
mouse 960 1000; mouse type abc; shot lock 1.2; check "the lock screen's password field has no line" no_line lock $field
mouse key tab; mouse key backtab; shot lock-tab .8; check "the Tab key brings it there too" line lock-tab $field
check "the lock screen is still open" kill -0 $app; kill $app
echo "failures: $fails"

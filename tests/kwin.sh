# Drive windows from a test through KWin's own scripting. usage: kwin '<javascript>'  (after sourcing lib.sh)
kwin() {
    local f id; f=$(mktemp "$HOME/kwin-XXXX.js"); echo "$1" >"$f"
    id=$(dbus-send --session --print-reply --dest=org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "string:$f" "string:$f" | awk '/int32/{print $2}')
    dbus-send --session --print-reply --dest=org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.run >/dev/null; sleep "${2:-.5}"
}
win() { echo "const w = workspace.windowList().find(w => w.resourceClass.includes('$1'));"; }

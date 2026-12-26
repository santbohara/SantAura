# Helpers for scripts that run inside tests/session.sh
fails=0
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then echo "PASS $name"; else echo "FAIL $name"; fails=$((fails + 1)); fi; }
same() { [[ "$1" == "$2" ]] || { echo "     expected [$2], got [$1]"; return 1; }; }
equal() { if [[ "$2" == "$3" ]]; then echo "PASS $1"; else echo "FAIL $1: expected [$3], got [$2]"; fails=$((fails + 1)); fi; }
# The log since a time in seconds. journalctl's own --since can also return older lines.
log_since() { journalctl --since "@$1" -o short-unix --no-pager 2>/dev/null | awk -v from="$1" '$1 >= from' | sed 's/^[^:]*]: //'; }
shell_up() { for _ in $(seq 60); do busctl --user --timeout=2 status org.kde.plasmashell >/dev/null 2>&1 && return 0; dbus-send --session --print-reply --dest=org.freedesktop.DBus / org.freedesktop.DBus.NameHasOwner string:org.kde.plasmashell 2>/dev/null | grep -q true && return 0; sleep .25; done; return 1; }
js() { dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1 | sed -n 's/^ *string "\(.*\)$/\1/p' | tr -d '"'; }
order() { js 'var o=[];panels().forEach(function(p){o.push(p.widgets().slice().sort(function(a,b){return a.index-b.index}).map(function(w){return w.type.replace("org.kde.plasma.","")}).join(","))});print(o.join("|"))'; }

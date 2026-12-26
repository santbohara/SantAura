#!/usr/bin/env bash
# Run a script inside a hidden Plasma session that cannot see the real one.
# FRAME=1 starts it the way a login after installing does: with our window frame already in place.
# DISPLAYS=2 gives it two displays, side by side.
# LOCK=1 is for lock_session.sh: the screen can be locked, and KWin has the setting for our lock screen.
# usage: session.sh <new empty dir> <script> [args]   -> script gets $SHOTS and a "shot <name>" helper
set -euo pipefail
T=$(readlink -f "$1"); inner=$(readlink -f "$2"); shift 2
mkdir -p "$T"/{home,shots}; mkdir -p -m700 "$T/run"
cat >"$T/start.sh" <<IN
#!/usr/bin/env bash
# D-Bus services started in here must use this display, not the real one.
dbus-update-activation-environment WAYLAND_DISPLAY QT_QPA_PLATFORM QT_QPA_PLATFORMTHEME XDG_CURRENT_DESKTOP HOME XDG_RUNTIME_DIR \${QT_PLUGIN_PATH:+QT_PLUGIN_PATH XDG_CONFIG_DIRS} 2>/dev/null
shot() { sleep "\${2:-1}"; timeout 10 spectacle -b -n -f -o "\$SHOTS/\$1.png" >/dev/null 2>&1 || echo "shot \$1 failed"; }
export -f shot
unset PLASMA_DEFAULT_SHELL  # only KWin has it
bash "$inner" $* >"$T/out.log" 2>&1
IN
chmod +x "$T/start.sh"
plugins=
if [[ -n ${FRAME:-} ]]; then
    "$(dirname "$(readlink -f "$0")")/../scripts/build-frame" "$T/frame"; plugins=$T/frame/plugins; mkdir -p "$T/home/.config"
    printf '[org.kde.kdecoration2]\nlibrary=org.santaura.frame\ntheme=Sant Aura Dark\n' >>"$T/home/.config/kwinrc"
    dirs=$T/home/.config/kdedefaults:/etc/xdg  # real logins read the settings of the global theme from there
fi
lock=--no-lockscreen; [[ -z ${LOCK:-} ]] || lock=
env -i PATH="$PATH" LANG="${LANG:-C.UTF-8}" USER="$USER" HOME="$T/home" XDG_RUNTIME_DIR="$T/run" SHOTS="$T/shots" ${plugins:+QT_PLUGIN_PATH="$plugins" XDG_CONFIG_DIRS="$dirs"} \
    ${LOCK:+PLASMA_DEFAULT_SHELL=org.santaura.lock DBUS_SYSTEM_BUS_ADDRESS="$LOCK" XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0 XDG_SESSION_ID=1 XDG_SEAT=seat0} \
    XDG_DATA_DIRS=/var/lib/flatpak/exports/share:/usr/local/share:/usr/share XDG_CURRENT_DESKTOP=KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6 QT_QPA_PLATFORMTHEME=kde KDE_DEBUG=1 XDG_MENU_PREFIX="${XDG_MENU_PREFIX:-plasma-}" \
    KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 UNION_DISABLE_STYLE_CACHE=1 LIBGL_ALWAYS_SOFTWARE="${SOFT:-0}" \
    timeout -k 3 "${LIMIT:-50}" dbus-run-session kwin_wayland --virtual --width 1920 --height 1200 --output-count "${DISPLAYS:-1}" $lock \
    --no-global-shortcuts --socket santaura-test --exit-with-session "$T/start.sh" >"$T/kwin.log" 2>&1 || true
cat "$T/out.log"

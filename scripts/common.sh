# Shared by install.sh and uninstall.sh.
DATA=${XDG_DATA_HOME:-$HOME/.local/share}
CONF=${XDG_CONFIG_HOME:-$HOME/.config}
STATE=$DATA/santaura-dark
BACKUP=$STATE/backup
BIN=$HOME/.local/bin
# Every config file an install can change.
CONFIG_FILES=(kdeglobals kdedefaults plasmarc plasmashellrc plasma-org.kde.plasma.desktop-appletsrc kwinrc kcminputrc ksplashrc kscreenlockerrc
    gtk-3.0/settings.ini gtk-3.0/colors.css gtk-3.0/gtk.css gtk-3.0/window_decorations.css gtk-3.0/assets
    gtk-4.0/settings.ini gtk-4.0/colors.css gtk-4.0/gtk.css gtk-4.0/window_decorations.css gtk-4.0/assets
    xsettingsd/xsettingsd.conf Trolltech.conf)
INSTALLED=(themes/Santaura-Dark color-schemes/SantauraDark.colors plasma/desktoptheme/Santaura-Dark plasma/look-and-feel/org.santaura.dark union/styles/santaura-dark union/styles/santaura-dark-blur union/styles/santaura-dark-menus
    plasma/shells/org.santaura.lock santaura-dark/lock.env santaura-dark/lock-screen wallpapers/SantauraDark applications/org.santaura.taskbar.desktop santaura-dark/panel.js santaura-dark/launcher.svg santaura-dark/desktop-menu santaura-dark/frame santaura-dark/blur santaura-dark/look
    icons/hicolor/scalable/actions/santaura-show-desktop-symbolic.svg)
SESSION_ENV=$CONF/plasma-workspace/env/santaura-dark.sh
# Tells KWin, which starts the lock screen, to use ours. The value is in lock.env, which SESSION_ENV writes at login.
LOCK_SERVICE=$CONF/systemd/user/plasma-kwin_wayland.service.d/santaura-dark.conf
# Programs started by KWin get the value too. If the desktop is restarted from one, this link gives it the same taskbar.
LOCK_LINK=$CONF/plasma-org.santaura.lock-appletsrc
remove_lock_screen() {
    rm -f "$LOCK_SERVICE" "$STATE/lock.env"
    [[ ! -L $LOCK_LINK ]] || rm "$LOCK_LINK"
    rm -rf "${DATA:?}/plasma/shells/org.santaura.lock"
    rmdir "$(dirname "$LOCK_SERVICE")" "$CONF/systemd/user" "$CONF/systemd" "$DATA/plasma/shells" 2>/dev/null || true
    systemctl --user daemon-reload 2>/dev/null || true
}
# Until 2026-12-26 the theme was called "Sann Dark". These are the files it left.
OLD_STATE=$DATA/sann-dark
OLD_FILES=(themes/Sann-Dark color-schemes/SannDark.colors plasma/desktoptheme/Sann-Dark plasma/look-and-feel/org.sann.dark union/styles/sann-dark
    wallpapers/SannDark icons/Sann-Dark applications/org.sann.taskbar.desktop icons/hicolor/scalable/actions/sann-show-desktop-symbolic.svg)
# Take over the saved settings and the desktop menu. The link keeps the window frame that is in use working until the next login.
adopt_old_name() {
    [[ -d $OLD_STATE && ! -L $OLD_STATE ]] || return 0
    [[ ! -e $STATE ]] || die "both $OLD_STATE and $STATE exist, so nothing was changed"
    mv "$OLD_STATE" "$STATE"; ln -s "$STATE" "$OLD_STATE"
    local menu=$DATA/plasma/plasmoids/org.kde.desktopcontainment
    [[ ! -e $menu/sann-dark.txt ]] || mv "$menu/sann-dark.txt" "$menu/santaura-dark.txt"
}
remove_old_name() {
    local f
    for f in "${OLD_FILES[@]}"; do rm -rf "${DATA:?}/$f"; done
    rm -f "$BIN/sann-taskbar" "$CONF/plasma-workspace/env/sann-dark.sh" "$STATE/frame/plugins/org.kde.kdecoration3/org.sann.frame.so"
}
say() { printf '%s\n' "$*"; }
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
managed() { systemctl --user is-active --quiet plasma-plasmashell.service 2>/dev/null; }
stop_shell() {
    if managed; then RESTART=unit; systemctl --user stop plasma-plasmashell.service
    elif pgrep -u "$UID" -x plasmashell >/dev/null && kquitapp6 plasmashell >/dev/null 2>&1; then RESTART=plain; sleep 1
    else RESTART=none; fi
}
start_shell() {
    case $RESTART in
        unit) systemctl --user start plasma-plasmashell.service ;;
        plain) (setsid plasmashell >/dev/null 2>&1 &) ;;
    esac
}

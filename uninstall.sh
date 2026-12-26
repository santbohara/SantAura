#!/usr/bin/env bash
# Put back the settings saved by install.sh and remove Sant Aura Dark.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
source scripts/common.sh
[[ $EUID -ne 0 ]] || die "run this as your normal user, not with sudo"
adopt_old_name
[[ -e $BACKUP/complete ]] || die "no backup found in $BACKUP, so nothing was changed"

# Plasma writes its panel file when it stops, so stop it before restoring.
stop_shell
for f in "${CONFIG_FILES[@]}"; do
    if [[ -e $BACKUP/files/$f ]]; then rm -rf "${CONF:?}/$f"; mkdir -p "$(dirname "$CONF/$f")"; cp -a "$BACKUP/files/$f" "$CONF/$f"
    elif grep -qxF "$f" "$BACKUP/absent"; then rm -rf "${CONF:?}/$f"; fi
done
scripts/desktop-menu remove
rm -f "$SESSION_ENV"
remove_lock_screen
for f in "${INSTALLED[@]}"; do rm -rf "${DATA:?}/$f"; done
remove_old_name; [[ ! -L $OLD_STATE ]] || rm "$OLD_STATE"
rmdir "$DATA/icons/hicolor/scalable/actions" 2>/dev/null || true
rm -f "$BIN/santaura-taskbar"
# Running GTK apps read the theme name from here, and ours is gone now.
gtk=$(kreadconfig6 --file "$CONF/gtk-3.0/settings.ini" --group Settings --key gtk-theme-name)
gsettings set org.gnome.desktop.interface gtk-theme "${gtk:-Breeze}" 2>/dev/null || true
start_shell
dbus-send --session --type=signal /KWin org.kde.KWin.reloadConfig 2>/dev/null || true
mv "$BACKUP" "$STATE/backup-restored-$(date +%Y%m%d-%H%M%S)"
[[ ! -d /usr/share/sddm/themes/santaura-dark ]] || say "The login screen is separate. To remove it too:  sudo ./login-screen remove"
say "Your earlier settings are back. Log out and in once so every open app picks them up."

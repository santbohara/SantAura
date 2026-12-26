#!/usr/bin/env bash
# usage: cycle.sh [home copy to start from]
# Install, switch, reinstall and uninstall; the settings must come back byte for byte.
source "$(dirname "$0")/lib.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"; source scripts/common.sh
[[ -n ${1:-} ]] && cp -r "$1"/. "$HOME/"
mkdir -p "$CONF"; kwriteconfig6 --file plasma-welcomerc --group General --key LastSeenVersion 99.0.0
export PATH="$HOME/.local/bin:$PATH"
snap() { (cd "$CONF" && for f in "${CONFIG_FILES[@]}"; do [[ -e $f ]] && find "$f" -type f -exec sha256sum {} +; done | sort -k2) || true; }
plasmashell --no-respawn >"$HOME/shell.log" 2>&1 &
check "plasmashell starts" shell_up
sleep 2; first=$(order); echo "before: $first"
./install.sh >"$HOME/install.log" 2>&1; equal "install exit code" $? 0
before=$(cd "$BACKUP/files" && for f in "${CONFIG_FILES[@]}"; do [[ -e $f ]] && find "$f" -type f -exec sha256sum {} +; done | sort -k2)
equal "centre by default" "$(santaura-taskbar status)" center; centre=$(order); echo "centre: $centre"; shot after-install 1.5; check "bar is centred in the picture" python3 tests/bar_position.py "$SHOTS/after-install.png" center
equal "left" "$(santaura-taskbar left)" left; left=$(order); echo "left:   $left"
equal "left twice is stable" "$(santaura-taskbar left; order)" "left
$left"
equal "toggle" "$(santaura-taskbar toggle)" center
equal "back to the same centre layout" "$(order)" "$centre"
for _ in 1 2 3; do santaura-taskbar toggle >/dev/null; santaura-taskbar toggle >/dev/null; done
equal "six more switches keep the order" "$(order)" "$centre"
equal "clock stays before show desktop" "$(order | grep -c 'systemtray,digitalclock,showdesktop$')" 1
equal "British spelling" "$(santaura-taskbar centre)" center
check "bad value is refused" bash -c '! santaura-taskbar middle'
equal "launcher icon" "$(js 'panels()[0].widgets("org.kde.plasma.kickoff").forEach(function(w){w.currentConfigGroup=["General"];print(w.readConfig("icon"))})')" "$STATE/launcher.svg"
equal "show desktop icon" "$(js 'panels()[0].widgets("org.kde.plasma.showdesktop").forEach(function(w){w.currentConfigGroup=["General"];print(w.readConfig("icon"))})')" santaura-show-desktop-symbolic
equal "panel height" "$(js 'print(panels()[0].height)')" 44
equal "clock weight" "$(js 'panels()[0].widgets("org.kde.plasma.digitalclock").forEach(function(w){w.currentConfigGroup=["Appearance"];print(w.readConfig("fontWeight"))})')" 500
equal "app style" "$(kreadconfig6 --file kdeglobals --group KDE --key widgetStyle)" Union
equal "icon theme" "$(kreadconfig6 --file kdeglobals --group Icons --key Theme)" "$([[ -e /usr/share/icons/Papirus-Dark/index.theme ]] && echo Papirus-Dark || echo breeze-dark)"
equal "colour scheme" "$(kreadconfig6 --file kdeglobals --group General --key ColorScheme)" SantauraDark
equal "GTK theme" "$(gsettings get org.gnome.desktop.interface gtk-theme)" "'Santaura-Dark'"; equal "GNOME colours loaded once" "$(grep -c Santaura-Dark/libadwaita.css "$CONF/gtk-4.0/gtk.css")" 1
equal "plasma style" "$(kreadconfig6 --file plasmarc --group Theme --key name)" Santaura-Dark
check "lock screen is set up" test -e "$LOCK_SERVICE" -a -L "$LOCK_LINK" -a -e "$STATE/lock.env"
./install.sh --taskbar=left >>"$HOME/install.log" 2>&1; equal "second install" "$(santaura-taskbar status)" left
./install.sh >>"$HOME/install.log" 2>&1; equal "an update keeps the taskbar on the left" "$(santaura-taskbar status)" left; equal "GNOME colours still loaded once" "$(grep -c Santaura-Dark/libadwaita.css "$CONF/gtk-4.0/gtk.css")" 1
equal "backup still holds the first state" "$(cd "$BACKUP/files" && for f in "${CONFIG_FILES[@]}"; do [[ -e $f ]] && find "$f" -type f -exec sha256sum {} +; done | sort -k2)" "$before"
sed -i 's/^start_shell$/snap >"$HOME\/after.txt"; start_shell/' uninstall.sh; declare -f snap >>scripts/common.sh
./uninstall.sh >"$HOME/uninstall.log" 2>&1; equal "uninstall exit code" $? 0
equal "settings restored exactly" "$(cat "$HOME/after.txt")" "$before"
check "desktop menu copy removed" test ! -e "$DATA/plasma/plasmoids/org.kde.desktopcontainment"; check "login script removed" test ! -e "$SESSION_ENV"
check "lock screen setting removed" test ! -e "$LOCK_SERVICE" -a ! -L "$LOCK_LINK" -a ! -e "$CONF/systemd"
for f in "${INSTALLED[@]}"; do check "removed $f" test ! -e "$DATA/$f"; done
check "plasmashell restarts" shell_up; sleep 2; equal "old panel is back" "$(order)" "$first"; shot after-uninstall 1.5
check "GTK apps have an existing theme again" test -d "/usr/share/themes/$(gsettings get org.gnome.desktop.interface gtk-theme | tr -d "'")"
check "second uninstall refuses" bash -c '! ./uninstall.sh'
echo "failures: $fails"

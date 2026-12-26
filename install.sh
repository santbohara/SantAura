#!/usr/bin/env bash
# Install Sant Aura Dark for the current user. Undo with ./uninstall.sh
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
source scripts/common.sh

taskbar= app_style=union panel=yes look= lock=
for a in "$@"; do
    case $a in
        --taskbar=left|--taskbar=center) taskbar=${a#*=} ;;
        --app-style=breeze|--app-style=union) app_style=${a#*=} ;;
        --keep-panel) panel=no ;;
        --normal|--blur) look=${a#--} ;;
        --lock-screen=theme|--lock-screen=kde) lock=${a#*=} ;;
        -h|--help) say "Usage: ./install.sh [--taskbar=left|center] [--normal|--blur] [--lock-screen=theme|kde] [--app-style=union|breeze] [--keep-panel]"; exit 0 ;;
        *) die "unknown option: $a (see --help)" ;;
    esac
done

[[ $EUID -ne 0 ]] || die "run this as your normal user, not with sudo"
command -v plasmashell >/dev/null || die "Plasma is not installed"
version=$(plasmashell --version | awk '{print $2}')
[[ $version == 6.* ]] || die "Plasma 6 is needed, found $version"
[[ $version == 6.8.* ]] || say "Note: tested on Plasma 6.8, you have $version."
if [[ $app_style == union ]] && ! compgen -G "/usr/lib*/qt6/plugins/styles/*nion*.so" >/dev/null || [[ ! -d /usr/share/union/styles/breeze ]]; then
    say "Union is not installed, so apps will use Breeze."; app_style=breeze
fi
[[ ! -d $OLD_STATE || -L $OLD_STATE ]] || panel=yes  # the launcher icon has a new path
adopt_old_name
first=no
# The first backup is the state before Sant Aura Dark; later installs must not overwrite it.
if [[ ! -e $BACKUP/complete ]]; then
    first=yes; rm -rf "$BACKUP"; mkdir -p "$BACKUP/files"; : >"$BACKUP/absent"
fi
# An update may change a file that earlier versions left alone, so that one is saved now.
for f in "${CONFIG_FILES[@]}"; do
    if [[ -e $BACKUP/files/$f ]] || grep -qxF "$f" "$BACKUP/absent"; then continue; fi
    if [[ -e $CONF/$f ]]; then mkdir -p "$BACKUP/files/$(dirname "$f")"; cp -a "$CONF/$f" "$BACKUP/files/$f"
    else say "$f" >>"$BACKUP/absent"; fi
done
if [[ $first == yes ]]; then touch "$BACKUP/complete"; say "Saved your current settings in $BACKUP"; fi

# Updating keeps the taskbar where it is unless told otherwise.
if [[ -z $taskbar && $first == no && -r $STATE/panel.js ]]; then taskbar=$(scripts/santaura-taskbar status 2>/dev/null) || taskbar=; fi
taskbar=${taskbar:-center}
# The same for the blur.
if [[ -z $look && -r $STATE/look ]]; then look=$(<"$STATE/look"); fi
[[ $look == blur ]] || look=normal
# And for the lock screen.
lock_before=; [[ ! -r $STATE/lock-screen ]] || lock_before=$(<"$STATE/lock-screen")
lock=${lock:-${lock_before:-theme}}
if [[ $look == blur && $app_style == breeze ]]; then say "Apps are blurred only with the Union app style; the taskbar and popups are."; fi
blur_args=(); [[ $look == normal ]] || blur_args=(--blur)
python3 build.py "${blur_args[@]}"

# The window frame is in use, so build-frame swaps it in one step instead. The launcher's logo stays too:
# if it is gone when the icons change, the taskbar shows an empty space.
for f in "${INSTALLED[@]}"; do [[ $f == santaura-dark/frame || $f == santaura-dark/launcher.svg ]] || rm -rf "${DATA:?}/$f"; done
mkdir -p "$DATA/plasma" "$BIN" "$DATA/applications"
if [[ $lock == theme ]]; then  # moved in as a whole, because the screen could lock at any moment
    mkdir -p "$DATA/plasma/shells"; rm -rf "$DATA/plasma/shells/.santaura-new"
    cp -r dist/plasma/shells/org.santaura.lock "$DATA/plasma/shells/.santaura-new"
    mv "$DATA/plasma/shells/.santaura-new" "$DATA/plasma/shells/org.santaura.lock"
fi
(cd dist; for f in *; do [[ $f == plasma ]] || cp -r "$f" "$DATA/"; done; cp -r plasma/desktoptheme plasma/look-and-feel "$DATA/plasma/")
install -Dm644 scripts/panel.js "$STATE/panel.js"
install -Dm644 src/santaura-show-desktop-symbolic.svg "$DATA/icons/hicolor/scalable/actions/santaura-show-desktop-symbolic.svg"
touch "$DATA/icons/hicolor"  # an older icon cache in there is trusted until the folder changes
install -m755 scripts/santaura-taskbar "$BIN/santaura-taskbar"
sed "s|^Exec=santaura-taskbar|Exec=$BIN/santaura-taskbar|" scripts/org.santaura.taskbar.desktop >"$DATA/applications/org.santaura.taskbar.desktop"

token() { python3 -c 'import json,sys;v=json.load(open("tokens.json"))
for k in sys.argv[1].split("."): v=v[k]
print(v)' "$1"; }
# The window frame comes first, because the next step makes KWin look for it. KDE's own is used when ours cannot be built.
frame=(org.kde.breeze Breeze)
if scripts/build-frame "$STATE/frame"; then frame=(org.santaura.frame "Sant Aura Dark"); else rm -rf "${STATE:?}/frame"; fi
echo "$look" >"$STATE/look"
if [[ $look == blur ]] && ! scripts/build-blur "$STATE/blur"; then rm -rf "${STATE:?}/blur"; fi
plasma-apply-lookandfeel -a org.santaura.dark >/dev/null
icons=Papirus-Dark
if [[ ! -e /usr/share/icons/$icons/index.theme && ! -e $DATA/icons/$icons/index.theme ]]; then
    icons=breeze-dark
    say "Papirus icons are not installed, so KDE's own icons are used. To add them, run:"
    say "  sudo dnf install papirus-icon-theme-dark    and then ./install.sh again"
fi
/usr/libexec/plasma-changeicons $icons >/dev/null 2>&1 || kwriteconfig6 --notify --file kdeglobals --group Icons --key Theme $icons
plasma-apply-colorscheme SantauraDark >/dev/null
plasma-apply-desktoptheme Santaura-Dark >/dev/null
[[ $first == no ]] || plasma-apply-wallpaperimage "$DATA/wallpapers/SantauraDark" >/dev/null || say "The wallpaper was not set; choose Sant Aura Dark in the wallpaper settings."
install -Dm755 scripts/desktop-menu "$STATE/desktop-menu"
"$STATE/desktop-menu" apply | sed 's/^/Desktop menu: /'
# Lock and log out are in the launcher already. The first key must exist, or the desktop has no menu at all.
menu=(--file plasma-org.kde.plasma.desktop-appletsrc --group ActionPlugins --group 0)
[[ -n $(kreadconfig6 "${menu[@]}" --key 'RightButton;NoModifier') ]] || kwriteconfig6 "${menu[@]}" --key 'RightButton;NoModifier' org.kde.contextmenu
for entry in _lock_screen _logout; do kwriteconfig6 "${menu[@]}" --group 'RightButton;NoModifier' --key $entry false; done
mkdir -p "$(dirname "$SESSION_ENV")"
sed "s|@STATE@|$STATE|" scripts/session-env.sh >"$SESSION_ENV"

# The lock screen. KDE has no setting for it, but its locker loads what this variable names, and falls back to KDE's own.
echo "$lock" >"$STATE/lock-screen"
if [[ $lock == theme ]]; then
    mkdir -p "$(dirname "$LOCK_SERVICE")"
    printf '# Installed by Sant Aura Dark, for the lock screen. The file is written at login and may be missing.\n[Service]\nEnvironmentFile=-%s\n' "${STATE//%/%%}/lock.env" >"$LOCK_SERVICE"
    [[ -e $LOCK_LINK || -L $LOCK_LINK ]] || ln -s plasma-org.kde.plasma.desktop-appletsrc "$LOCK_LINK"
    systemctl --user daemon-reload 2>/dev/null || true
    sh -c '. "$1"' sh "$SESSION_ENV"
    [[ -e $STATE/lock.env ]] || say "The lock screen was not made for this version of Plasma, so KDE's own is used."
    if [[ $lock_before != theme ]]; then  # only once, so you can choose another picture
        wall=(--file kscreenlockerrc --group Greeter)
        kwriteconfig6 "${wall[@]}" --key WallpaperPlugin org.kde.image
        for key in Image PreviewImage; do kwriteconfig6 "${wall[@]}" --group Wallpaper --group org.kde.image --group General --key $key "file://$DATA/wallpapers/SantauraDark/"; done
    fi
else
    remove_lock_screen
fi

kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library "${frame[0]}"
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme "${frame[1]}"
# Windows grow and shrink a little less than KDE's 0.8, which feels calmer. The minimise animation stays as you chose it.
kwriteconfig6 --file kwinrc --group Effect-scale --key InScale "$(token window.openScale)"
kwriteconfig6 --file kwinrc --group Effect-scale --key OutScale "$(token window.closeScale)"
dbus-send --session --type=method_call --dest=org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect string:scale 2>/dev/null || true
dbus-send --session --type=signal /KWin org.kde.KWin.reloadConfig 2>/dev/null || true
# The colour scheme carries the value for Union; Breeze draws thinner frames and needs a little more.
kwriteconfig6 --file kdeglobals --group KDE --key frameContrast "$(token frameContrast.$app_style)"
if [[ $app_style == union ]]; then
    kwriteconfig6 --file kdeglobals --group KDE --key unionStyle santaura-dark
    kwriteconfig6 --notify --file kdeglobals --group KDE --key widgetStyle Union
else
    kwriteconfig6 --file kdeglobals --group KDE --key unionStyle --delete
    kwriteconfig6 --notify --file kdeglobals --group KDE --key widgetStyle Breeze
fi

# GTK apps. KDE passes its colours on to them; the theme adds the shapes and its own title bar buttons,
# so KDE's saved pictures of the buttons (window_decorations.css) are not used. GNOME apps only read gtk-4.0/gtk.css.
mkdir -p "$CONF/gtk-3.0" "$CONF/gtk-4.0"
line="@import url(\"file://$DATA/themes/Santaura-Dark/libadwaita.css\");"
touch "$CONF/gtk-4.0/gtk.css"
sed -i '\|/themes/Sann-Dark/libadwaita.css|d' "$CONF/gtk-4.0/gtk.css"
grep -qF "$line" "$CONF/gtk-4.0/gtk.css" || printf '%s\n%s\n' "$line" "$(cat "$CONF/gtk-4.0/gtk.css")" >"$CONF/gtk-4.0/gtk.css.new"
[[ ! -e $CONF/gtk-4.0/gtk.css.new ]] || mv "$CONF/gtk-4.0/gtk.css.new" "$CONF/gtk-4.0/gtk.css"
if [[ -e $DATA/themes/Santaura-Dark/gtk-3.0/gtk.css ]]; then
    dbus-send --session --print-reply --dest=org.kde.kded6 /GtkConfig org.kde.GtkConfig.setGtkTheme string:Santaura-Dark >/dev/null 2>&1 \
        && rm -f "$CONF/gtk-3.0/window_decorations.css" \
        || say "Older GTK apps were not changed; choose Santaura-Dark under Application Style > GNOME/GTK."
else
    say "KDE's GTK theme (breeze-gtk) is not installed, so older GTK apps keep their look."
fi

icon=$(token panel.launcherIcon)
logo=/usr/share/icons/hicolor/scalable/places/start-here.svg
if [[ -r $logo ]] && python3 scripts/launcher_icon.py "$logo" "$STATE/launcher.svg" 2>/dev/null; then icon=$STATE/launcher.svg; fi
action=reset; [[ $panel == yes ]] || action=remember
keep=(); [[ $first == yes ]] || keep=(--set keep=1)
"$BIN/santaura-taskbar" $action "$taskbar" --set icon="$icon" "${keep[@]}" --set clock="$(python3 scripts/clock_size.py "$(token panel.clockPixels)")" >/dev/null \
    || say "The panel was left as it was."
remove_old_name
say "Sant Aura Dark is installed. Log out and in once to see all of it."
if [[ $look == blur ]]; then
    effect() { [[ $(dbus-send --session --print-reply --dest=org.kde.KWin /Effects org.kde.kwin.Effects.isEffectLoaded "string:$1" 2>/dev/null) == *"$2"* ]]; }
    if effect blur false; then say "KDE's Blur effect is off, so apps stay solid. Turn it on in System Settings > Desktop Effects."; fi
    if effect wobblywindows true; then say "KDE's Wobbly Windows effect is on, so the blur is missing while you drag a window. You can turn it off in System Settings > Desktop Effects."; fi
fi
say "Taskbar: santaura-taskbar left | center | reset     Undo everything: ./uninstall.sh"

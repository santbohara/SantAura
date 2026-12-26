# Installed by Sant Aura Dark. Plasma reads this file at login, before the desktop starts.
santaura_dark="@STATE@"
# The theme had another name before; this link was only needed until now.
[ -L "${santaura_dark%/*}/sann-dark" ] && rm -f "${santaura_dark%/*}/sann-dark"
# After a Plasma update, make the desktop menu again or fall back to KDE's own.
[ -x "$santaura_dark/desktop-menu" ] && "$santaura_dark/desktop-menu" apply >/dev/null 2>&1
# Use the window frame only with the KDE library it was built and tested with; otherwise KWin uses its own frame.
if [ -r "$santaura_dark/frame/built-for" ] && [ "$(cat "$santaura_dark/frame/built-for")" = "$(readlink -f /usr/lib64/libkdecorations3.so.6)" ]; then
    export QT_PLUGIN_PATH="$santaura_dark/frame/plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
fi
# The same for the blur, which is only there after "./install.sh --blur": without it, apps have their normal solid look.
if [ -r "$santaura_dark/blur/built-for" ] && [ "$(cat "$santaura_dark/blur/built-for")" = "$(readlink -f /usr/lib64/libQt6Core.so.6)" ]; then
    export QT_PLUGIN_PATH="$santaura_dark/blur/plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
    export QT_QPA_GENERIC_PLUGINS="santaurablur:$santaura_dark/blur${QT_QPA_GENERIC_PLUGINS:+,$QT_QPA_GENERIC_PLUGINS}"
fi
# Use our lock screen only with the Plasma series it was tested with; otherwise KDE's own is used.
rm -f "$santaura_dark/lock.env"
if [ -r "${santaura_dark%/*}/plasma/shells/org.santaura.lock/contents/lockscreen/LockScreen.qml" ]; then
    case "$(readlink -f /usr/lib64/libKScreenLocker.so.6)" in
        */libKScreenLocker.so.6.8.*) echo "PLASMA_DEFAULT_SHELL=org.santaura.lock" >"$santaura_dark/lock.env" ;;
    esac
fi
unset santaura_dark

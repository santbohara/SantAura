#!/usr/bin/env bash
# usage: gtk_firefox.sh [other GTK theme to compare with]
# Firefox with a new empty profile and no network, to see its title bar with our theme. Start with FRAME=1 tests/session.sh ...
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/kwin.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"; mkdir -p "$HOME/profile" "$HOME"/.config/gtk-3.0/assets
./install.sh --keep-panel >"$HOME/install.log" 2>&1; equal "install exit code" $? 0; sleep 1
[[ -z ${1:-} ]] || dbus-send --session --print-reply --dest=org.kde.kded6 /GtkConfig org.kde.GtkConfig.setGtkTheme "string:$1" >/dev/null
echo 'user_pref("browser.aboutwelcome.enabled", false); user_pref("browser.shell.checkDefaultBrowser", false); user_pref("datareporting.policy.dataSubmissionEnabled", false);' >"$HOME/profile/user.js"
unshare -Urn firefox --no-remote --profile "$HOME/profile" about:blank >"$HOME/firefox.log" 2>&1 & f=$!; sleep 9
kwin "$(win irefox) w.frameGeometry = {x: 200, y: 120, width: 1200, height: 760}; workspace.activeWindow = w;"
shot firefox 1.5; python3 tests/pointer.py 1375 142 glide; shot firefox-close .8
check "Firefox still open" kill -0 $f; kill $f; echo "failures: $fails"

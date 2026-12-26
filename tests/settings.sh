#!/usr/bin/env bash
# Photograph real System Settings pages with our theme. usage: settings.sh breeze|union
source "$(dirname "$0")/lib.sh"
cp -r "$(dirname "$0")/.." "$HOME/src"; cd "$HOME/src"
./install.sh --keep-panel --app-style="$1" >"$HOME/install.log" 2>&1; echo "install exit $?"
[[ -n ${2:-} ]] && kwriteconfig6 --file kdeglobals --group KDE --key contrast "$2"
for page in kcm_animations kcm_filetypes kcm_notifications kcm_landingpage; do
    systemsettings $page >"$HOME/$page.log" 2>&1 & pid=$!
    sleep 3.5; shot "$1-$page" .2
    check "$1 $page stays open" kill -0 $pid; kill $pid; wait $pid 2>/dev/null
done

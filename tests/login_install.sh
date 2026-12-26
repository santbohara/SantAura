#!/usr/bin/env bash
# Install and remove the login screen in a pretend system folder; needs no hidden session and no administrator.
source "$(dirname "$0")/lib.sh"; cd "$(dirname "$0")/.."; R=$(mktemp -d); trap 'rm -r "${R:?}"' EXIT; export SANTAURA_ROOT=$R LANG=en_US.UTF-8 LC_TIME= LC_ALL=
mkdir -p "$R"/{etc/sddm.conf.d,usr/lib/sddm/sddm.conf.d,usr/share/sddm/themes/silent}; T=$R/usr/share/sddm/themes/santaura-dark; K=$R/etc/sddm.conf.d/kde_settings.conf
cp /etc/sddm.conf "$R/etc/" 2>/dev/null; cp /etc/sddm.conf.d/* "$R/etc/sddm.conf.d/" 2>/dev/null; printf '[Autologin]\nUser=\n\n[Theme]\nCurrent=silent\nCursorTheme=breeze_cursors\n\n[Users]\nMaximumUid=60000\n' >"$K"
state() { (cd "$R/etc" && find . -type f -exec sha256sum {} + | sort -k2); }
was=$(state); ./login-screen install >/dev/null; equal "install" "$? $(sed -n 's/^Current=//p' "$K")" "0 santaura-dark"
equal "only one line changed" "$(diff <(printf '[Autologin]\nUser=\n\n[Theme]\nCurrent=silent\nCursorTheme=breeze_cursors\n\n[Users]\nMaximumUid=60000\n') "$K" | grep -c '^[<>]')" 2
equal "date language filled in" "$(sed -n 's/^locale=//p' "$T/theme.conf")" en_US; equal "everyone can read it" "$(find "$T" -type f ! -perm 644 -o -type d ! -perm 755 | wc -l)" 0
equal "same files as built" "$(diff -rq build/login/santaura-dark "$T" | grep -vE 'theme.conf|previous-theme' | wc -l)" 0
./login-screen install >/dev/null; equal "an update remembers the earlier theme" "$(cat "$T/previous-theme")" silent
./login-screen remove >/dev/null; equal "remove puts everything back" "$(state)" "$was"; check "theme folder removed" test ! -e "$T"
check "removing twice refuses" bash -c '! ./login-screen remove'; ./login-screen install >/dev/null; sed -i 's/^Current=.*/Current=other/' "$K"; ./login-screen remove >/dev/null; equal "a theme chosen later is kept" "$(sed -n 's/^Current=//p' "$K")" other
sed -i 's/^Current=.*/Current=silent/' "$K"; ./login-screen install >/dev/null; rmdir "$R/usr/share/sddm/themes/silent"; ./login-screen remove >/dev/null; equal "earlier theme deleted: SDDM's own" "$(sed -n 's/^Current=//p' "$K")" ""
printf '[Theme]\nCurrent=main\n' >"$R/etc/sddm.conf"; ./login-screen install >/dev/null; equal "the file that decides is the one changed" "$(sed -n 's/^Current=//p' "$R/etc/sddm.conf")" santaura-dark; ./login-screen remove >/dev/null
rm "$R/etc/sddm.conf" "$K"; ./login-screen install >/dev/null; equal "no settings file yet" "$(cat "$K")" $'[Theme]\nCurrent=santaura-dark'
unset SANTAURA_ROOT; [[ $EUID -eq 0 ]] || check "refuses without an administrator" bash -c '! ./login-screen install'
echo "failures: $fails"

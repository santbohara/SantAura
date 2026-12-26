#!/usr/bin/env bash
# Like session.sh, but the screen can be locked. The password check and the system service are stand-ins that exist only in there:
# the password is Secret-1, a wrong one takes 2 seconds as on Fedora, and "sleep" or "switch user" only writes a line to <dir>/service.log.
# usage: lock_session.sh <new empty dir> <script> [args]   (needs bwrap from the package bubblewrap)
set -euo pipefail
here=$(dirname "$(readlink -f "$0")"); mkdir -p "$1/pam"; T=$(readlink -f "$1"); : >"$T/service.log"
printf '#!/bin/bash\nIFS= read -r -d "" p; [[ $p == Secret-1 ]]\n' >"$T/password"; chmod +x "$T/password"
printf 'auth required pam_faildelay.so delay=2000000\nauth required pam_exec.so quiet expose_authtok %s\naccount required pam_permit.so\n' "$T/password" >"$T/pam/kde"
for f in kde-fingerprint kde-smartcard other; do printf 'auth required pam_deny.so\naccount required pam_deny.so\n' >"$T/pam/$f"; done
exec 3< <(exec dbus-daemon --session --nofork --print-address=1 --nopidfile 2>/dev/null); bus=$!
read -r address <&3; address=${address%%,guid*}
python3 "$here/lock_service.py" "$address" "$T/service.log" & service=$!
trap 'kill $service $bus 2>/dev/null' EXIT
sleep .4
LOCK=$address bwrap --dev-bind / / --ro-bind "$T/pam" /etc/pam.d "$here/session.sh" "$@"

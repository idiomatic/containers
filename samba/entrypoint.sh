#!/bin/sh
# Samba's passdb keeps no UIDs, so the users file (USER:UID) recreates its users' accounts.
set -euf
users=/var/lib/samba/users
smbaccounts <"$users"
cut -d: -f1 "$users" | sort -u >/tmp/listed
pdbedit -L | cut -d: -f1 | sort | comm -23 - /tmp/listed | while read -r user; do
    echo "samba: $user has a Samba password but no line in $users, so can't log in" >&2
done
exec /usr/sbin/smbd --foreground --debug-stdout --debuglevel=1 --no-process-group -F

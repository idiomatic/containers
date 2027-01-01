#!/bin/sh
# znfsd stores nothing, so /etc/znfsd holds its accounts (users: USER:UID), for the names
# writers= and readers= give, and its exports (exports: one rule per line, # for comments).
set -euf
while IFS=: read -r user uid; do
    id "$user" >/dev/null 2>&1 ||
        adduser -D -H -u "$uid" -s /bin/false "$user" ||
        echo "znfsd: can't add $user:$uid" >&2
done </etc/znfsd/users
set --
while IFS= read -r rule; do
    case $rule in '' | '#'*) continue ;; esac
    set -- "$@" "$rule"
done </etc/znfsd/exports
exec znfsd serve --no-portmap --run-as znfsd "$@"

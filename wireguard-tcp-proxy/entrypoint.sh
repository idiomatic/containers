#!/bin/sh
# Relay one TCP port into a WireGuard network: LISTEN here, TARGET (host:port) there.
# BIND, if set, is the only address listened on.
set -eu

: "${LISTEN:?}" "${TARGET:?}"
exec socat "TCP-LISTEN:$LISTEN,fork,reuseaddr${BIND:+,bind=$BIND}" "TCP:$TARGET"

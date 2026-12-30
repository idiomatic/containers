#!/bin/sh
# Relay one TCP port into a WireGuard network: LISTEN here, TARGET (host:port) there.
set -eu

: "${LISTEN:?}" "${TARGET:?}"
exec socat "TCP-LISTEN:$LISTEN,fork,reuseaddr" "TCP:$TARGET"

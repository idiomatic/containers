#!/bin/sh
# Connect one podman network over WireGuard, in the mode its NETWORK.env sets:
#   site tunnel (REMOTE): join it to the same network at a peer site;
#   VPN connection (ADDRESS): send all its traffic out through a provider,
#   with no other way out.
# Environment: PEER_KEY; PEER_ENDPOINT to dial; REMOTE and PORT, or ADDRESS.
# The private key is the podman secret at /run/secrets/wg-key.
set -eu

: "${PEER_KEY:?}"
KEY=/run/secrets/wg-key
MARK=51820
[ -r "$KEY" ] || { echo "no private key at $KEY" >&2; exit 1; }
ip link show net0 >/dev/null || { echo "no net0: attach the network with interface_name=net0" >&2; exit 1; }
if [ -n "${ADDRESS:-}" ]; then
	: "${PEER_ENDPOINT:?a VPN connection dials its provider}"
elif [ -z "${REMOTE:-}" ]; then
	echo "set REMOTE (a site tunnel) or ADDRESS (a VPN connection)" >&2
	exit 1
fi

set -- private-key "$KEY"
[ -n "${PORT:-}" ] && set -- "$@" listen-port "$PORT"
if [ -n "${ADDRESS:-}" ]; then
	set -- "$@" fwmark $MARK peer "$PEER_KEY" allowed-ips 0.0.0.0/0
else
	set -- "$@" peer "$PEER_KEY" allowed-ips "$REMOTE"
fi
[ -n "${PEER_ENDPOINT:-}" ] && set -- "$@" endpoint "$PEER_ENDPOINT" persistent-keepalive 25
ip link add wg0 type wireguard
wg set wg0 "$@"
ip link set wg0 mtu 1420 up

if [ -z "${ADDRESS:-}" ]; then
	# Site tunnel: route the peer's /24, and forward only between the network
	# and the tunnel, never to the underlay.
	ip route add "$REMOTE" dev wg0
	nft -f - <<-EOF
	table inet wireguard {
		chain forward {
			type filter hook forward priority 0; policy drop;
			iifname "net0" oifname "wg0" accept
			iifname "wg0" oifname "net0" accept
		}
	}
	EOF
else
	# VPN connection: policy routing, as wg-quick does it, sends the tunnel's
	# own (marked) packets by the underlay and everything else by wg0. The
	# network goes out only through wg0, translated to the provider's address,
	# with only replies back and TCP segments clamped to the tunnel's MTU.
	ip addr add "$ADDRESS" dev wg0
	ip route add default dev wg0 table $MARK
	ip rule add not fwmark $MARK table $MARK
	ip rule add table main suppress_prefixlength 0
	nft -f - <<-EOF
	table inet wireguard {
		chain forward {
			type filter hook forward priority 0; policy drop;
			oifname "wg0" tcp flags syn / syn,rst tcp option maxseg size set rt mtu
			iifname "net0" oifname "wg0" accept
			iifname "wg0" oifname "net0" ct state established,related accept
		}
		chain postrouting {
			type nat hook postrouting priority 100;
			oifname "wg0" masquerade
		}
	}
	EOF
fi

wg show wg0
exec sleep infinity

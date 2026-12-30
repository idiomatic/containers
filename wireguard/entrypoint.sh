#!/bin/sh
# Connect one container network over WireGuard, in the mode its NETWORK.env sets:
#   site tunnel (PEER_SUBNET): join it to the same network at a peer site;
#   VPN connection (ADDRESS): send all its traffic out through a provider,
#   with no other way out.
# Environment: PEER_KEY; PEER_ENDPOINT to dial; PEER_SUBNET and PORT, or ADDRESS and DNS.
# The private key is the container secret at /run/secrets/wg-key.
set -eu

: "${PEER_KEY:?}"
KEY=/run/secrets/wg-key
MARK=51820
[ -r "$KEY" ] || { echo "no private key at $KEY" >&2; exit 1; }
ip link show net0 >/dev/null || { echo "no net0: attach the network with interface_name=net0" >&2; exit 1; }
if [ -n "${ADDRESS:-}" ]; then
	: "${PEER_ENDPOINT:?a VPN connection dials its provider}" "${DNS:?a VPN connection resolves through its provider}"
elif [ -z "${PEER_SUBNET:-}" ]; then
	echo "set PEER_SUBNET (a site tunnel) or ADDRESS (a VPN connection)" >&2
	exit 1
fi

set -- private-key "$KEY"
[ -n "${PORT:-}" ] && set -- "$@" listen-port "$PORT"
if [ -n "${ADDRESS:-}" ]; then
	set -- "$@" fwmark $MARK peer "$PEER_KEY" allowed-ips 0.0.0.0/0
else
	set -- "$@" peer "$PEER_KEY" allowed-ips "$PEER_SUBNET"
fi
[ -n "${PEER_ENDPOINT:-}" ] && set -- "$@" endpoint "$PEER_ENDPOINT" persistent-keepalive 25
ip link add wg0 type wireguard
wg set wg0 "$@"
ip link set wg0 mtu 1420 up

if [ -z "${ADDRESS:-}" ]; then
	# Site tunnel: route the peer's /24, and forward only between the network
	# and the tunnel, never to the underlay.
	ip route add "$PEER_SUBNET" dev wg0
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
	# with only replies back and TCP segments clamped to the tunnel's MTU; DNS
	# queries, to whatever server, go to the provider's.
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
		chain prerouting {
			type nat hook prerouting priority -100;
			iifname "net0" meta l4proto { udp, tcp } th dport 53 dnat ip to $DNS
		}
		chain postrouting {
			type nat hook postrouting priority 100;
			oifname "wg0" masquerade
		}
	}
	EOF
fi

wg show wg0

# Dialing a site: when handshakes stop for 5 minutes, take a new source port.
# The listener's host may hold a conntrack entry from before its port mapping
# existed (after a reboot), which the old port's retries keep alive.
if [ -n "${PEER_ENDPOINT:-}" ] && [ -z "${ADDRESS:-}" ]; then
	while sleep 60; do
		last=$(wg show wg0 latest-handshakes | cut -f2)
		[ $(($(date +%s) - last)) -lt 300 ] || wg set wg0 listen-port 0
	done
fi
exec sleep infinity

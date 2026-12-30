# wireguard

Connects one isolated podman network over WireGuard, as a site tunnel or a VPN connection. Apps attach only to the network; [wireguard-tcp-proxy](../wireguard-tcp-proxy/README.md) relays their ports to the outside.

* **Site tunnel:** joins the network to the same network at a peer site, so containers on either side reach each other across the Internet.
* **VPN connection:** sends the network's traffic out through a provider (Mullvad), with no other way out.

![Three sites: vivendi joins sites 1 and 2, spaceward sites 2 and 3; sites 2 and 3 each have a VPN network](sites.svg)

## Usage

With `NETWORK` the network's name, on each host:

* **Site number:** `just site 2` gives this host its site number, the third octet of its addresses in every network.
* **Site tunnel, at both sites:**
  1. Copy [example.env](example.env) to `NETWORK.env`: the network's `RANGE` (`10.250`), the peer's `PEER_SITE`, and, at one site only, the peer's host as `PEER_ENDPOINT`.
  2. `just build key NETWORK` makes the private key as podman secret `wireguard-NETWORK` and prints the public key; put each site's in the other's `PEER_KEY`.
  3. `just mknet NETWORK run NETWORK`; `just status NETWORK` shows the tunnel.
* **VPN connection:**
  1. `just build import mullvad se-sto-wg-011.conf` puts the provider's private key in the secret and its address, DNS, and peer in `mullvad.env`; set its `RANGE` (`10.252`).
  2. `just mknet mullvad run mullvad`; `just test mullvad` prints the provider's address, not this host's.
* **Apps:** attach at a fixed host part of this site's subnet, as [tinyproxy](../tinyproxy/justfile) (`.10`) and [transmission](../transmission/justfile) (`.11`) do on `mullvad`.
* **Outside access:** one [wireguard-tcp-proxy](../wireguard-tcp-proxy/README.md) relay per app port, for example `NETWORKS=mullvad`, `LISTEN=8888`, `TARGET=10.252.2.10:8888` for tinyproxy at site 2.
* **Shared by several sites:** an app on a site network joins each network that needs it, at the same host part on each (samba `10.250.2.10` and `10.251.2.10`); an app on a VPN network stays there, since a site network would give it podman's DNS outside the tunnel, and one relay serves it to every network, for example `NETWORKS="mullvad vivendi spaceward"`. Either way the networks stay apart: neither forwards between them.

## Design

* **One tunnel per container:** each instance serves one network and one peer; a host runs as many as it has networks.
* **Mode:** `ADDRESS` (the provider's address for this end, set by `import`) makes it a VPN connection; otherwise `PEER_SITE` makes it a site tunnel.
* **Addressing:** each network has a `RANGE` 10.N/16 (`vivendi` 10.250, `spaceward` 10.251, `mullvad` 10.252); each site takes 10.N.SITE.0/24 of it, and its tunnel `.2`, since `.1` is the host's bridge. So a site's addresses share a third octet in every network, and only `RANGE`, `SITE`, and `PEER_SITE` are set by hand; [env.sh](env.sh) checks them and derives the rest.
* **Port:** a site tunnel listens on UDP 51570 + N (51820 for 10.250), so a host's tunnels never collide; `PEER_ENDPOINT` without a port gets it.
* **Network:** `--internal` (no default route, no NAT), `isolate=strict` (no traffic to other podman networks), and MTU 1420 (WireGuard's overhead).
* **Site tunnel:** the network routes the peer's /24 through the tunnel, which forwards only between the network (`net0`) and `wg0`, never to its underlay; addresses cross unchanged, and `allowed-ips` is the peer's /24 alone, so WireGuard drops other sources. The side with an empty `PEER_ENDPOINT` publishes its port; the other dials it with a 25 s keepalive, so it can sit behind NAT.
* **VPN connection:** `wg0` carries `ADDRESS` with `allowed-ips 0.0.0.0/0`; policy routing, as wg-quick does it, sends the tunnel's own (marked) packets by the underlay and everything else by `wg0`. The network goes out only through `wg0`, translated to `ADDRESS`, with only replies back and TCP segments clamped to the MTU, so apps have no other route out (a kill switch).
* **VPN network:** its default route through the tunnel has metric 200, so a relay's own default route (its default network's) stays ahead and its replies to the LAN don't enter the tunnel; podman's DNS is off (`--disable-dns`), since it would forward from the host, outside the tunnel, so apps use the provider's `DNS` and reach each other by address.
* **Keys:** a podman secret, made by `key` or imported by `import`, mounted at `/run/secrets/wg-key` with mode 0400; never in a file here, argv, or the environment.
* **Prior art:** it replaces a `jordanpotter/wireguard` container whose apps shared its network namespace and whose ports it published.

## Limits

* **Limit:** the host has an address on every network's bridge (`.1`), so a host service listening on every interface is reachable from it; acceptable while the host is trusted.
* **Limit:** on a site tunnel, names resolve only at the local site (podman's DNS); reach the peer's containers by address, or `--add-host`.
* **Limit:** one peer per network; more sites need a tunnel per pair.
* **Limit:** up to 254 sites and 254 networks, numbered by hand; podman refuses a network whose subnet overlaps another's on the host.
* **Limit:** IPv4 only; `import` drops the provider's IPv6 address and DNS.
* **Limit:** no inbound ports through the provider (Mullvad offers none), so transmission's peer port stays closed.
* **Needs:** WireGuard in the host kernel, netavark 1.8+ (`isolate=strict`), and podman 4.7+ (`--route`).
* **Unknown:** whether podman accepts a default `--route` on an `--internal` network, whether `--dns` reaches containers with `--disable-dns`, and whether BusyBox's `sleep` takes `infinity`.
* **Untested:** written but not yet run.

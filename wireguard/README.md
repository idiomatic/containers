# wireguard

Connects one isolated container network over WireGuard, as a site tunnel or a VPN connection. Apps attach only to the network; [socat](../socat/README.md) relays their ports to the outside.

* **Site tunnel:** joins the network to the same network at other sites, so containers at any of them reach each other across the Internet.
* **VPN connection:** sends the network's traffic out through a provider (Mullvad), with no other way out.

![Three sites: vivendi joins sites 1 and 2, spaceward sites 2 and 3, each with site 2 as its hub; sites 2 and 3 each have a VPN network](sites.svg)

## Usage

Each command names its config `FILE`, `siteN-NETWORK.env` by convention: `just config=site1-vivendi.env RECIPE…`. Its peers file has the same name ending in `.peers`. On each host:

* **Site tunnel, at every site:** one site, the hub, listens; the others dial it.
  1. Write the config, as [example.env](example.env) does for `vivendi` at site 2, the hub: the network's name `NETWORK`, this site's `SUBNET` and `TUNNEL_IP`, the whole network's `NETWORK_SUBNET`, and, at the hub only, `PORT`.
  2. `just config=FILE build key` makes the private key as podman secret `wireguard-NETWORK` and prints the public key.
  3. Write the peers file: at the hub, a `[Peer]` for each other site, with its key and subnet, as [example.peers](example.peers) does; at another site, one for the hub, with its key, `NETWORK_SUBNET` as `AllowedIPs`, its host and port as `Endpoint`, and `PersistentKeepalive = 25`.
  4. `just config=FILE mknet run`; `just config=FILE status` shows the tunnel. Adding a site changes only the hub's peers file, then `just config=FILE run` there, which replaces the running tunnel.
* **VPN connection:**
  1. `just config=site2-mullvad.env build import mullvad se-sto-wg-011.conf 10.252.2.0/24 10.252.2.2` puts the provider's private key in the secret, and writes `site2-mullvad.env` anew, with the network's name and this site's `SUBNET` and `TUNNEL_IP` as given and the provider's address and DNS, and `site2-mullvad.peers`, with the provider as the one peer.
  2. `just config=site2-mullvad.env mknet run`; `just config=site2-mullvad.env test` prints the provider's address, not this host's.
* **Apps:** attach at their last octet in [Addresses](#addresses) on this site's subnet.
* **Outside access:** one [socat](../socat/README.md) relay per app port, for example `NETWORKS="mullvad:ip=10.252.2.10"`, `LISTEN=8080`, `PUBLISH=8080`, `TARGET=10.252.2.20:8080` for tinyproxy at site 2.
* **Shared by several sites:** an app on a site network joins each network that needs it, at the same host part on each (samba `10.250.2.22` and `10.251.2.22`); an app on a VPN network stays there, since a site network would give it the container network's DNS outside the tunnel, and one relay serves it to every network, for example `NETWORKS="mullvad:ip=10.252.2.11 vivendi:ip=10.250.2.11 spaceward:ip=10.251.2.11"`. Either way the networks stay apart: neither forwards between them.

## Config

The config holds these, which `just` loads as its `.env` file and passes to the runtime and the tunnel as written; a VPN connection's comes from `import`. The peers file holds the peers in WireGuard's own `[Peer]` format (`PublicKey`, `AllowedIPs`, `Endpoint`, `PersistentKeepalive`), which the tunnel loads with `wg addconf`.

| Variable | Mode | Example (site 2) | Meaning |
|---|---|---|---|
| `NETWORK` | both | `vivendi` | The container network's name, which also names the tunnel's container and its key's secret (`wireguard-NETWORK`) |
| `SUBNET` | both | `10.250.2.0/24` | This site's subnet of the network |
| `TUNNEL_IP` | both | `10.250.2.2` | The tunnel's address on `SUBNET`; `.1` is the host's bridge |
| `NETWORK_SUBNET` | site tunnel | `10.250.0.0/16` | Every site's subnet together, routed through the tunnel |
| `PORT` | site tunnel | `51820`; empty at sites 1 and 3 | UDP port the hub listens on and publishes; one per network on a host; empty at a site that only dials |
| `ADDRESS` | VPN | `10.75.30.54/32` | The provider's address for this end; its presence makes a VPN connection |
| `DNS` | VPN | `10.64.0.1` | The provider's DNS server, to which every query is redirected |

## Addresses

Each container takes the same last octet in every network it joins; these are conventions, which nothing checks:

| Last octet | Who | Networks | Set in |
|---|---|---|---|
| `.1` | the host's bridge | every network | podman |
| `.2` | the wireguard tunnel | every wireguard network | `TUNNEL_IP` |
| `.3`–`.9` | reserved for more tunnels | | |
| `.10` | tinyproxy relay | the networks each joins | [socat](../socat/README.md)'s `NETWORKS`[^user-relay-10] |
| `.11` | transmission relay | the networks each joins | [socat](../socat/README.md)'s `NETWORKS` |
| `.12` | samba relay | the networks each joins | [socat](../socat/README.md)'s `NETWORKS` |
| `.13` | caddy-http relay | the networks each joins | [socat](../socat/README.md)'s `NETWORKS` |
| `.14` | caddy-https relay | the networks each joins | [socat](../socat/README.md)'s `NETWORKS` |
| `.15` | nas relay | the networks each joins | [socat](../socat/README.md)'s `NETWORKS` |
| `.20` | tinyproxy | VPN networks (`mullvad`, `nordvpn`) | `NETWORKS` in its config, as [example.env](../tinyproxy/example.env) shows |
| `.21` | transmission | `mullvad` | `NETWORKS` in its config, as [example.env](../transmission/example.env) shows |
| `.22` | samba | site networks (`vivendi`, `spaceward`) | `NETWORKS` in its config, as [example.env](../samba/example.env) shows |
| `.23` | caddy | site networks | `NETWORKS` in its config, as [example.env](../caddy/example.env) shows |

Apps take distinct octets, so one never shadows another when they share a network,[^agent-app-octets] and each app's last digit is its relay's: tinyproxy `.20` behind relay `.10`, through caddy `.23` behind `.13` (its second relay, `.14`, and the NAS's, `.15`, which relays a LAN device, have no app to match).[^user-octet-sync] On the default network (podman's `10.88.0.0/16`), a relay's `BIND` is `10.88.255.N`, N its octet above: podman assigns addresses there from the bottom, so the top /24 is the least likely to collide.[^agent-bind-255]

## Design

* **One tunnel per container:** each instance serves one network; a host runs as many as it has networks.
* **Mode:** `ADDRESS` (the provider's address for this end, set by `import`) makes it a VPN connection; otherwise `NETWORK_SUBNET` makes it a site tunnel.
* **Config:** the config and peers files spell out every value, which the justfile passes to the runtime and WireGuard as is, unchecked and underived; the peers file holds only public keys.
* **Config files:** every site's sit beside the justfile that reads them, named for the site and what they configure (`site1-vivendi.env`, `site3.env` for an app), and Git ignores all but `example.env` and `example.peers`; `just` loads only the one named by `config=`, as its `.env` file, so one checkout holds every site's, and a host uses its own by name.[^user-config-locality] Without `config=`, recipes that need none, such as `build`, still run; the others stop on the first unset variable.[^user-config-var]
* **Limit:** the config's values replace any the shell already has (`set dotenv-override`), but a variable the config leaves out, such as a site tunnel's `ADDRESS`, still comes from the shell, so a host shouldn't export these names.[^agent]
* **Addressing:** by convention, each network has a 10.N/16 (`vivendi` 10.250, `spaceward` 10.251, `mullvad` 10.252), each site a 10.N.M.0/24 of it with M the site's number in every network (site 2 is `10.250.2.0/24` and `10.251.2.0/24`), and the tunnel `.2`, since `.1` is the host's bridge.
* **Port:** by convention, a site tunnel listens on UDP 51570 + N (51820 for 10.250), so a host's tunnels never collide.
* **Network:** `--internal` (no default route, no NAT), `isolate=strict` (no traffic to other container networks), and MTU 1420 (WireGuard's overhead).
* **Hub:** one site per network listens and publishes `PORT`; every other site dials it with a 25 s keepalive, so it can sit behind NAT, and reaches the rest through it. Only the hub needs a public address, and only dialers re-dial, so no tunnel both listens and changes its port.
* **Site tunnel:** the network routes `NETWORK_SUBNET` through the tunnel, which forwards between the network (`net0`) and `wg0`, and from `wg0` back to `wg0` at the hub, never to its underlay; addresses cross unchanged. Each peer's `AllowedIPs` picks where a packet goes and which sources WireGuard accepts: each site's subnet at the hub, and `NETWORK_SUBNET` for the hub elsewhere.
* **Re-dial:** a dialing tunnel whose hub has had no handshake for 5 minutes takes a new source port. A listening host that rebooted, or whose tunnel was recreated, while the peer was dialing holds a conntrack entry from before its port mapping, which bypasses it and which the peer's retries keep alive; a new port is a new entry, which the mapping catches. Tested: a tunnel recreated while its peer dialed stayed down for 4 minutes without it, and came back in 4.5 minutes with it; a clean reboot reconnected in 14 s without needing it.
* **VPN connection:** `wg0` carries `ADDRESS`, and its one peer, the provider, `AllowedIPs = 0.0.0.0/0`; policy routing, as wg-quick does it, sends the tunnel's own (marked) packets by the underlay and everything else by `wg0`. The network goes out only through `wg0`, translated to `ADDRESS`, with only replies back and TCP segments clamped to the MTU, so apps have no other route out (a kill switch).
* **VPN network:** its default route through the tunnel has metric 200, so a relay's own default route (its default network's) stays ahead and its replies to the LAN don't enter the tunnel; the container network's DNS is off (`--disable-dns`), since it would forward from the host, outside the tunnel, so apps reach each other by address. Apps keep the host's resolvers in `resolv.conf`, and the tunnel redirects every DNS query (port 53) to the provider's `DNS`, so no app needs a setting and none leaks.
* **Keys:** a container secret, made by `key` or imported by `import`, mounted at `/run/secrets/wg-key` with mode 0400; never in a file here, argv, or the environment.
* **Prior art:** it replaces a `jordanpotter/wireguard` container whose apps shared its network namespace and whose ports it published.

## Limits

* **Limit:** the host has an address on every network's bridge (`.1`), so a host service listening on every interface is reachable from it; acceptable while the host is trusted.
* **Limit:** on a site tunnel, names resolve only at the local site (the container network's DNS); reach other sites' containers by address, or `--add-host`.
* **Limit:** traffic between two sites that dial goes through the hub, and a network is down at every site while its hub is.
* **Limit:** every site on a network reaches every other's containers on it; keeping two sites apart takes separate networks.
* **Limit:** subnets are chosen by hand; the runtime refuses a network whose subnet overlaps another's on the host.
* **Limit:** IPv4 only; `import` drops the provider's IPv6 address and DNS.
* **Limit:** no inbound ports through the provider (Mullvad offers none), so transmission's peer port stays closed.
* **Needs:** WireGuard in the host kernel, netavark 1.8+ (`isolate=strict`), and podman 4.7+ (`--route`).
* **Tested:** in Alpine 3.25.1 VMs (podman 6.2.1, netavark 2.1.0, just 1.59.0): three sites through a hub, the two dialing sites reaching each other through it, and back 233 s after the hub's tunnel was recreated; relays from the LAN and between sites; samba through a relay; and a VPN connection to a stand-in provider with DNS redirection and its kill switch (provider or tunnel down). Earlier, in Alpine 3.24 (podman 5.8): re-dial past a stale conntrack entry. Not against Mullvad itself.

[^user-relay-10]: The user's choice, 2026-12-30: relays from `.10`, leaving `.3`–`.9` for more tunnels, each relayed port at the same octet at every site.
[^agent-app-octets]: Suggested by an agent, 2026-12-30, when samba and caddy moved from `.10` and `.11`, which tinyproxy and transmission hold, to `.12` and `.13`.
[^agent-bind-255]: Suggested by an agent, 2026-12-30, with no source.
[^user-octet-sync]: The user's choice, 2026-12-30: relays in the apps' order, with matching last digits; the agent moved the apps from `.10`–`.13` to `.13`–`.16` to allow it, and to `.20`–`.23` when relays moved to `.10`.
[^user-config-locality]: The user's choice, 2026-12-30: each site's config beside the code it configures, with no `local/` directory and no site setting in the justfiles.
[^user-config-var]: The user's proposal, 2026-12-30: `just config=FILE` in place of a `CONFIG` parameter on each recipe, so `just` itself loads the file.
[^agent]: Suggested by an agent, with no source.

# wireguard

Connects one isolated container network over WireGuard; [socat](../socat/README.md) relays its apps' ports out.

* **Site tunnel:** joins the network across sites.
* **VPN connection:** sends its traffic out only through a provider (Mullvad).

![Three sites: walkabout joins sites 1 and 2, spaceward sites 2 and 3, each with site 2 as its hub; sites 2 and 3 each have a VPN network; each site reaches the Internet through a NAT router, and only site 2's forwards ports](sites.svg)

## Usage

Each command names its config, `siteN-NETWORK.env` by convention: `just config=FILE RECIPE…`; its peers file ends in `.peers`.

* **Site tunnel:** one site, the hub, listens; the others dial it.
  * **NAT routers:** every site reaches the Internet through one; only the hub's forwards a port, its `PORT` over UDP, to the hub's host (site 2: 51820 and 51821). [DEVELOPMENT.md](DEVELOPMENT.md) plans doing without it.
  1. Write the config, as [example.env](example.env) does for `walkabout`'s hub.
  2. `just config=FILE build key` makes the private key and prints the public key.
  3. Write the peers file: at the hub, a `[Peer]` per site with its key and subnet, as [example.peers](example.peers) does; elsewhere, the hub's key, `AllowedIPs` = `NETWORK_SUBNET`, `Endpoint`, and `PersistentKeepalive = 25`.
  4. `just config=FILE mknet run`, then `status`. A new site changes only the hub's peers file; rerun `run` there.
* **VPN connection:**
  1. `just config=site2-mullvad.env build import mullvad se-sto-wg-011.conf 10.252.2.0/24 10.252.2.2` stores the provider's key and writes the config and peers file.
  2. `just config=site2-mullvad.env mknet run`; `test` prints the provider's address.
* **Apps:** join their site's pod, which joins the networks, at the octet in [Addresses](#addresses).
* **Outside access:** one socat relay per app port, in the same pod.
* **Shared by several sites:** the site pod joins each site network; an app on a VPN network stays in its VPN pod, on that network alone, since a site network's DNS resolves outside the tunnel and podman's default network leads to the LAN, and the site pod's relays reach it. Nothing forwards between networks.

## Config

`just` loads the config as its `.env`, passed on as written; the peers file is WireGuard's `[Peer]` format.

| Variable | Mode | Example (site 2) | Meaning |
|---|---|---|---|
| `NETWORK` | both | `walkabout` | The container network; also names the tunnel's container and secret (`wireguard-NETWORK`) |
| `SUBNET` | both | `10.250.2.0/24` | This site's subnet |
| `TUNNEL_IP` | both | `10.250.2.2` | The tunnel's address on `SUBNET` |
| `NETWORK_SUBNET` | site tunnel | `10.250.0.0/16` | Every site's subnet, routed through the tunnel |
| `PORT` | site tunnel | `51820`; empty at sites 1 and 3 | UDP port the hub listens on and publishes, one per network on a host; empty to dial |
| `ADDRESS` | VPN | `10.75.30.54/32` | The provider's address for this end; makes it a VPN connection |
| `DNS` | VPN | `10.64.0.1` | The provider's DNS server, which every query goes to |

## Addresses

Each site's apps and relays share one [pod](../pod/README.md), so one address, with the same last octet in every network and on the LAN's host:[^user-pod-octets]

| Last octet | Who | Networks | Set in |
|---|---|---|---|
| `.1` | the host's bridge | every network | podman |
| `.2` | the wireguard tunnel | every wireguard network | `TUNNEL_IP` |
| `.8` | site 2's pod | `walkabout`, `spaceward`, `mullvad`, and podman's default (`10.88.255.8`) | [pod](../pod/README.md)'s `NETWORKS` |
| `.9` | a VPN site's VPN pod: tinyproxy, and transmission at site 2 | its VPN network alone (`mullvad`, `nordvpn`) | [pod](../pod/README.md)'s `NETWORKS` |
| `.33` | site 1's pod | `walkabout` and podman's default | [pod](../pod/README.md)'s `NETWORKS` |
| `.44` | site 3's pod | `spaceward`, `nordvpn`, and podman's default | [pod](../pod/README.md)'s `NETWORKS` |

Each octet matches the site's container host on its LAN (172.16.0.8 at site 2). A pod's containers share its ports, so no two listen on one: zsmbd and its relays use 4450 beside samba's 445, and the NAS relays 1445.[^user-pod-octets]

## Design

* **One tunnel per container:** each serves one network.
* **Mode:** `ADDRESS`, set by `import`, makes a VPN connection; otherwise `NETWORK_SUBNET` makes a site tunnel.
* **Config:** every value spelled out, unchecked; the peers file holds only public keys.
* **Config files:** every site's, beside the justfile, named for site and purpose (`site1-walkabout.env`, `site3.env`), ignored by Git but for the examples; one checkout holds them all.[^user-config-locality] Without `config=`, only recipes needing none, such as `build`, run.[^user-config-var]
* **Limit:** a variable the config omits, such as a site tunnel's `ADDRESS`, comes from the shell (`dotenv-override` covers only those it sets), so hosts shouldn't export these names.[^agent]
* **Addressing:** a network is 10.N/16 (`walkabout` 10.250), a site 10.N.M.0/24 with M its number.
* **Port:** UDP 51570 + N (51820 for 10.250), so a host's tunnels never collide.
* **Network:** `--internal` (no default route, no NAT), `isolate=strict` (no traffic to other container networks), MTU 1420 (WireGuard's overhead).
* **Hub:** one site per network listens; the others dial it with a 25 s keepalive, from behind NAT if need be, and reach each other through it. Only the hub needs a public address.
* **Site tunnel:** the network routes `NETWORK_SUBNET` to the tunnel, which forwards between `net0` and `wg0` (and `wg0` to `wg0` at the hub), never to the underlay, with addresses unchanged; `AllowedIPs` routes and filters.
* **Re-dial:** after 5 minutes without a handshake, a dialer takes a new source port, escaping a stale conntrack entry on the hub's host from before its port mapping (after a reboot or recreated tunnel). Tested: a recreated hub stayed down 4 minutes without it, and returned in 4.5 with it; a clean reboot reconnected in 14 s.
* **VPN connection:** the provider is the one peer, `AllowedIPs = 0.0.0.0/0`; wg-quick's policy routing sends the tunnel's own packets by the underlay. The network leaves only through `wg0`, masqueraded, with only replies back and MSS clamped: a kill switch.
* **VPN network:** its default route has metric 200, so a relay's own wins and LAN replies skip the tunnel. Container DNS is off (`--disable-dns`), since it resolves outside the tunnel, so apps reach each other by address; every DNS query goes to the provider's `DNS`.
* **Keys:** podman secret `wireguard-NETWORK`, mounted mode 0400; never in a file here, argv, or the environment.
* **Prior art:** replaces a `jordanpotter/wireguard` container whose apps shared its network namespace.

## Diagram

* **Grid:** in [sites.svg](sites.svg), every line and every box's center, but not the site backgrounds, sits on a grid of columns 110 px apart (x = 120 + 110n) and rows 65 px apart (y = 50 + 65n), for a consistent layout.[^user-diagram-grid]
  * **Rows:** network lines on every other row (VPN 245, walkabout 375, spaceward 505, LAN 635, Internet 830); boxes hanging between networks on the rows between; VPN providers on the top row, 50, a row clear of the sites; NAT routers on 765, the site backgrounds' bottom edge.[^agent]
  * **Columns:** each vertical line gets its own, unless two meet no network in common.[^agent]

## Limits

* **Limit:** the host is `.1` on every network, so its services on every interface are reachable; acceptable on a trusted host.
* **Limit:** names resolve only at the local site; reach other sites' containers by address or `--add-host`.
* **Limit:** dialing sites talk through the hub, and a network is down everywhere while its hub is.
* **Limit:** sites on a network reach all of each other's containers on it; separate networks keep sites apart.
* **Limit:** subnets are chosen by hand; podman refuses one that overlaps another on the host.
* **Limit:** IPv4 only; `import` drops the provider's IPv6.
* **Limit:** no inbound ports through the provider (Mullvad offers none), so transmission's peer port stays closed.
* **Needs:** WireGuard in the host kernel, netavark 1.8+ (`isolate=strict`), podman 4.7+ (`--route`).
* **Tested:** in Alpine 3.25.1 VMs (podman 6.2.1, netavark 2.1.0, just 1.59.0): three sites through a hub, recovery 233 s after recreating the hub's tunnel, relays, samba through a relay, and a stand-in VPN provider with DNS redirection and the kill switch (provider or tunnel down); re-dial in Alpine 3.24 (podman 5.8). Not against Mullvad.

[^user-pod-octets]: The user's choice, 2027-01-01: apps whose ports don't clash share one address per site, the container host's LAN octet (.33, .8, .44), and a VPN pod takes a free single digit, `.9`; replaces an octet per app and relay (`.10`–`.25`).
[^user-config-locality]: The user's choice, 2026-12-30: each site's config beside the code it configures, with no `local/` directory and no site setting in the justfiles.
[^user-config-var]: The user's proposal, 2026-12-30: `just config=FILE` in place of a `CONFIG` parameter on each recipe, so `just` itself loads the file.
[^user-diagram-grid]: The user's request, 2027-01-01: a coarse rectangular grid for lines and box centers.
[^agent]: Suggested by an agent, with no source.

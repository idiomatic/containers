# socat

Relays one TCP port into a container network whose containers can't publish ports, such as an internal one made by [wireguard](../wireguard/README.md). It listens on the host and on the other networks it joins, so one relay serves this site's LAN and every peer site.

## Usage

1. **Config:** write a config, named `siteN-RELAY.env` by convention (`site2-transmission.env`), as [example.env](example.env) does for site 2's transmission relay: the networks to join, each with the relay's address on it (`NETWORKS`, as `vivendi:ip=10.250.2.11`), the port (`LISTEN`), the host port for this site's LAN (`PUBLISH`), the address to listen on if only the LAN connects (`BIND`), and the address to reach (`TARGET`, here or at a peer site).
2. **Run:** `just config=site2-transmission.env build run` starts it as `socat-site2-transmission`, named for its config.

## Config

The config holds these, which `just` loads as its `.env` file and passes to the runtime and socat as written.

| Variable | Example (site 2's transmission relay) | Meaning |
|---|---|---|
| `NETWORKS` | `mullvad:ip=10.252.2.11 vivendi:ip=10.250.2.11` | The container networks to join, each with the relay's address on it: the one `TARGET` is on, and any whose peer sites reach `TARGET` through this relay |
| `LISTEN` | `9091` | TCP port listened on in every network |
| `PUBLISH` | `9091` | Host port published to `LISTEN`, for this site's LAN, unique on the host; empty if only peer sites connect |
| `BIND` | empty; `10.88.255.11` at site 1 | Empty to listen on every network; else the relay's fixed address on the default network, the only one listened on, so only this site's LAN connects; unique on the host |
| `TARGET` | `10.252.2.21:9091` | Address and port to relay to: a container here or at a peer site, or a device on this site's LAN |

## Design

* **One port per container:** each instance relays one `LISTEN` to one `TARGET` with `socat`, listening on every interface, or only on `BIND`.
* **Networks:** it joins the default network (to reach LAN targets, and to publish `PUBLISH` on the host) and each of `NETWORKS`. On each it takes the address `NETWORKS` gives it, passed to the runtime as is, so peer sites dial a fixed address; for example, one relay on `mullvad`, `vivendi`, and `spaceward` serves transmission to this LAN and to both peer sites.
* **No routing:** it relays at the application layer with IP forwarding off, so it opens no path between its networks beyond that port, and `isolate=strict` still holds between them.
* **LAN targets:** `TARGET` may be on this site's LAN, reached through the default network, so a peer site reaches a device that isn't a container, such as a turnkey NAS.
* **Publish:** only this site's LAN needs a host port, since peer sites come in by their tunnel; each relay listens on `LISTEN` in its own namespace, so relays share a `LISTEN` freely, and only `PUBLISH` must be unique on the host (site 2's NAS relay publishes 1445 to its 445, beside samba's 445).
* **LAN only:** with `BIND`, the relay joins the default network at that address and listens only there; the host port leads to it, so the LAN connects, and a peer site dialing the relay's address on a site network is refused. Filtering by client address (socat's `range=`) would need each site's LAN subnet, since LAN clients arrive with their own addresses.
* **Limit:** podman assigns default-network addresses to other containers too, so a fixed `BIND` can collide with one already running, and the relay then fails to start (`IPAM error: requested ip address … is already allocated`); addresses from the top of the range (`10.88.255.x`) make that unlikely.
* **Limit:** other containers on the default network can still connect to a `BIND` relay at its address there; acceptable while the host is trusted.
* **Limit:** a relay without `BIND` listens on every network it joins, `TARGET`'s included, so site 2's tinyproxy and transmission relays accept connections on `mullvad`, where only their targets live; harmless, so [sites.svg](../wireguard/sites.svg)'s diode on that wire shows the way relayed connections go, not a refusal.
* **Limit:** `BIND` with an empty `PUBLISH` reaches nothing.
* **Replies:** each reply leaves by the route to its client: a peer site's through its network's tunnel, a LAN client's by the default network, whose default route outranks a VPN network's (metric 200).
* **TCP only:** UDP, when needed, would be socat's `UDP-LISTEN` and `UDP` addresses and a `/udp` publish, from the same config.
* **Tested:** with [wireguard](../wireguard/README.md)'s VM tests: one relay on three networks served the LAN and a peer site. `BIND`, in Alpine 3.24 VMs (podman 5.8) with a second VM as the LAN client: the LAN reached a `BIND` relay through its host port, and a container dialing its wireguard address was refused, while a relay without `BIND` served both; again in Alpine 3.25.1 (podman 6.2.1), the LAN reaching a `BIND` relay through its host port.

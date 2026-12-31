# socat

Relays one TCP port into a container network whose containers can't publish ports, such as a [wireguard](../wireguard/README.md) one. One relay serves this site's LAN, through a host port, and every peer site, through its tunnel.

## Usage

1. **Config:** write `siteN-RELAY.env`, as [example.env](example.env) does for site 2's transmission relay.
2. **Run:** `just config=site2-transmission.env build run` starts `socat-site2-transmission`.

## Config

`just` loads the config as its `.env`, passed on as written.

| Variable | Example (site 2's transmission relay) | Meaning |
|---|---|---|
| `NETWORKS` | `mullvad:ip=10.252.2.11 walkabout:ip=10.250.2.11` | Networks to join, each with the relay's address: `TARGET`'s, and any whose peer sites reach `TARGET` through it |
| `LISTEN` | `9091` | TCP port listened on in every network |
| `PUBLISH` | `9091` | Host port for this site's LAN, unique on the host; empty if only peer sites connect |
| `BIND` | empty; `10.88.255.11` at site 1 | Empty to listen everywhere; else the relay's address on the default network, the only one listened on, so only the LAN connects; unique on the host |
| `TARGET` | `10.252.2.21:9091` | Address and port to relay to: a container here or at a peer site, or a LAN device |

## Design

* **One port per container:** one `LISTEN` to one `TARGET`.
* **Networks:** the default network, for LAN targets and `PUBLISH`, and each of `NETWORKS` at its fixed address, so peer sites dial a known address.
* **No routing:** it relays with IP forwarding off, so `isolate=strict` still holds between its networks.
* **LAN targets:** `TARGET` may be a LAN device, such as a turnkey NAS, reached through the default network.
* **Publish:** each relay listens in its own namespace, so relays share a `LISTEN`; only `PUBLISH` must be unique (site 2's NAS relay publishes 1445 to 445, beside samba's 445).
* **LAN only:** with `BIND`, the relay listens only on its default-network address, where the host port leads, so a peer site is refused. Filtering by client address (socat's `range=`) would need each LAN's subnet.
* **Limit:** podman may assign a `BIND` address to another container, and the relay then fails to start (`IPAM error: requested ip address … is already allocated`); addresses at the top (`10.88.255.x`) make that unlikely.
* **Limit:** other containers on the default network can reach a `BIND` relay; acceptable on a trusted host.
* **Limit:** a relay without `BIND` also listens on `TARGET`'s network, such as `mullvad`, where only its target lives; harmless, so [sites.svg](../wireguard/sites.svg)'s diode shows the relayed direction, not a refusal.
* **Limit:** `BIND` with an empty `PUBLISH` reaches nothing.
* **Replies:** leave by the route to the client: a peer site's through its tunnel, a LAN client's by the default network, whose default route outranks a VPN network's (metric 200).
* **TCP only:** UDP would be socat's `UDP-LISTEN` and `UDP` and a `/udp` publish, from the same config.
* **Tested:** with [wireguard](../wireguard/README.md)'s VM tests, one relay on three networks served the LAN and a peer site. `BIND`, in Alpine 3.24 (podman 5.8) with a VM as the LAN client: the LAN reached it, a peer site's dial was refused, and a relay without `BIND` served both; in Alpine 3.25.1 (podman 6.2.1), the LAN reached it again.

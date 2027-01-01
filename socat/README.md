# socat

Relays one TCP port into a container network whose containers can't publish ports, such as a [wireguard](../wireguard/README.md) one. It runs in its site's [pod](../pod/README.md), so one relay serves this site's LAN, through the pod's host port, and every peer site, through its tunnel.

## Usage

1. **Config:** write `siteN-RELAY.env`, as [example.env](example.env) does for site 2's transmission relay, and add `LISTEN` to the pod's `PUBLISH` if the LAN connects.
2. **Run:** `just config=site2-transmission.env build run` starts `socat-site2-transmission` in the pod.

## Config

`just` loads the config as its `.env`, passed on as written.

| Variable | Example (site 2's transmission relay) | Meaning |
|---|---|---|
| `POD` | `site2` | The [pod](../pod/README.md) to run in, whose networks and host ports it shares |
| `LISTEN` | `9091` | TCP port listened on, unique in the pod; the LAN's host port too, where the pod publishes it |
| `BIND` | empty; `10.88.255.33` at site 1 | Empty to listen on every network; else the pod's address on podman's default network, the only one listened on, so only the LAN connects |
| `TARGET` | `10.252.2.9:9091` | Address and port to relay to: a container here or at a peer site, or a LAN device |

## Design

* **One port per container:** one `LISTEN` to one `TARGET`.
* **Networks:** the pod's: podman's default network, for LAN targets and host ports, and each network at the pod's fixed address, so peer sites dial a known address.
* **No routing:** it relays with IP forwarding off, so `isolate=strict` still holds between its networks.
* **LAN targets:** `TARGET` may be a LAN device, such as a turnkey NAS, reached through the default network.
* **Ports:** a pod is one namespace, so each `LISTEN` is unique in it, apps' ports included: site 2's NAS relay listens on 1445, beside samba's 445, and so does site 3's, which site 2's targets.
* **LAN only:** with `BIND`, the relay listens only on the pod's default-network address, where the host ports lead, so a peer site is refused. Filtering by client address (socat's `range=`) would need each LAN's subnet.
* **Limit:** other containers on the default network, and the pod's own, can reach a `BIND` relay; acceptable on a trusted host.
* **Limit:** a relay without `BIND` also listens on every network of the pod, such as `mullvad`, where only its target lives; harmless, so [sites.svg](../wireguard/sites.svg)'s diode shows the relayed direction, not a refusal.
* **Limit:** `BIND` on a port the pod doesn't publish reaches nothing.
* **Replies:** leave by the route to the client: a peer site's through its tunnel, a LAN client's by the default network, whose default route outranks a VPN network's (metric 200).
* **TCP only:** UDP would be socat's `UDP-LISTEN` and `UDP` and a `/udp` publish on the pod, from the same config.
* **Tested:** with [wireguard](../wireguard/README.md)'s VM tests, one relay on three networks served the LAN and a peer site. `BIND`, in Alpine 3.24 (podman 5.8) with a VM as the LAN client: the LAN reached it, a peer site's dial was refused, and a relay without `BIND` served both; in Alpine 3.25.1 (podman 6.2.1), the LAN reached it again.

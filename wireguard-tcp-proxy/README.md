# wireguard-tcp-proxy

Relays one TCP port into a network made by [wireguard](../wireguard/README.md), whose containers can't publish ports since the network is internal. It listens on the host and on other wireguard networks, so one relay serves this site's LAN and every peer site.

## Usage

1. **Config:** copy [example.env](example.env) to `RELAY.env`: the networks to join (`NETWORKS`), the relay's host part on them (`HOST`), the port (`LISTEN`), and the address to reach (`TARGET`, here or at a peer site).
2. **Run:** `just build run RELAY`.

## Design

* **One port per container:** each instance relays one `LISTEN` to one `TARGET` with `socat`, listening on every interface.
* **Networks:** it joins the default network (to publish `LISTEN` on the host) and each of `NETWORKS`. On each it takes `HOST` in this site's subnet, read from podman, so peer sites dial a fixed address; for example, one relay on `mullvad`, `vivendi`, and `spaceward` serves transmission to this LAN and to both peer sites.
* **No routing:** it relays at the application layer with IP forwarding off, so it opens no path between its networks beyond that port, and `isolate=strict` still holds between them.
* **LAN targets:** `TARGET` may be on this site's LAN, reached through the default network, so a peer site reaches a device that isn't a container, such as a turnkey NAS.
* **Ports:** `LISTEN` is also published on the host, so two relays on one host need different ports, even when only one is meant for the LAN (a NAS relay on 1445 beside a samba relay on 445).
* **Replies:** each reply leaves by the route to its client: a peer site's through its network's tunnel, a LAN client's by the default network, whose default route outranks a VPN network's (metric 200).
* **TCP only:** a `wireguard-udp-proxy`, when needed, would be this with socat's `UDP-LISTEN` and `UDP` addresses and a `/udp` publish, taking the same `RELAY.env`.
* **Untested:** written but not yet run.

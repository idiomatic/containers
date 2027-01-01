# pod

A podman pod holding a site's apps and [relays](../socat/README.md): one network namespace, so one address in each network and one set of host ports for all of them.[^user-pod-octets]

## Usage

1. **Config:** write `siteN.env`, as [example.env](example.env) does for site 2's pod, or `siteN-vpn.env` for a VPN pod.
2. **Run:** `just config=site2.env run` creates pod `site2`, replacing it and removing its containers; then each app's and relay's `run`, with `POD=site2` in its config, starts it in the pod.
3. **Check:** `ps` lists the pod's containers; `stop` removes the pod and its containers.

## Config

`just` loads the config as its `.env`, passed on as written; the file's stem names the pod.

| Variable | Example (site 2) | Meaning |
|---|---|---|
| `NETWORKS` | `podman:ip=10.88.255.8 walkabout:ip=10.250.2.8 …` | Networks to join, each with the pod's address |
| `PUBLISH` | `445:445 4450:4450 …` | Host ports for this site's LAN, `HOST:POD[/udp]`; empty for a VPN pod |

## Design

* **Site pod:** one per site, holding every app and relay on the site's networks, on podman's default network too, for the LAN: `site1`, `site2`, and `site3`, at `.33`, `.8`, and `.44`, the octets of the sites' container hosts.[^user-pod-octets]
* **VPN pod:** `site2-vpn` and `site3-vpn`, at `.9` on the VPN network alone, holding tinyproxy and transmission; with no default network, their traffic has no way to the LAN, so it leaves only through the VPN. The site pod's relays reach them.[^user-pod-octets]
* **Default network:** the site pod's address there is `10.88.255.N`, N its octet, far from podman's assignments from the bottom, so a relay's `BIND` names it.[^agent-bind-255]
* **Ports:** the pod's containers share its ports, so none may listen on another's: zsmbd listens on 4450 beside samba's 445, and so do the zsmbd relays at sites 1 and 3; the NAS relays listen on 1445.
* **Host ports:** only the pod publishes them, so a new one means recreating the pod and rerunning its containers.
* **Hostname:** the pod's name; its containers share it.
* **Limit:** podman may assign the pod's default-network address to another container first, and the pod then fails to start (`IPAM error: requested ip address … is already allocated`); addresses at the top make that unlikely.
* **Limit:** recreating a pod removes its containers, so a site's apps and relays restart together.
* **Tested:** in an Alpine 3.25.1 VM (podman 6.2.1, just 1.59.0), with stand-ins for `walkabout` and `mullvad`: site 2's pod held samba, caddy, zsmbd on 4450, and two relays, and the VPN pod tinyproxy. The LAN reached every published port; a peer on `walkabout` reached 445, 4450, 80, and 8080 at `.8`, and was refused the `BIND` relay's 1445; tinyproxy answered through the relay, with no route but its VPN network's. Not tested: restarts after a reboot.

[^user-pod-octets]: The user's choice, 2027-01-01: apps whose ports don't clash share one address per site, the container host's LAN octet (.33, .8, .44), and a VPN pod takes a free single digit, `.9`.
[^agent-bind-255]: Suggested by an agent, 2026-12-30, with no source.

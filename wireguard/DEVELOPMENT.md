# wireguard: plans

## NAT hole punching with zole

Unbuilt, saved 2027-01-01. All three sites sit behind NAT routers; this carries each WireGuard network through a [zole](../zole/) hole punch, so no router forwards a port.[^user-zole]

* **First:** if site 2's router can forward UDP 51820 and 51821, zole isn't needed, since sites 1 and 3 only dial out.
* **Pairs:** one zole pair per network; raw UDP, whose one flow is the one WireGuard peer, adding no header, so MTU 1420 stays.
  * **Hub (site 2):** `zole server`, `FORWARD=127.0.0.1:51820` (51821 for spaceward), the hub's published port.
  * **Dialers (sites 1 and 3):** `zole client`, `FORWARD=10.88.0.1:51830`, the podman gateway, since a container can't reach the host's loopback; the peers file's `Endpoint` becomes that address.
  * **zole's own port (`LOCAL`):** 51830 for walkabout, 51831 for spaceward, on every host, clear of the hub's 51820 and 51821.
  * **Network:** the host's, so the NAT sees the host's port, as `zole run` does.
* **Staying up:** WireGuard's `PersistentKeepalive` (25 s) keeps the mappings and tunnel busy, since raw UDP has no keep-alive of its own; `--timeout=90`, and `--restart unless-stopped` punches again after zole exits.
* **Config:** `zole/siteN-NETWORK.env` read by a detached `run`, as the relays' are; site 1's walkabout:

  ```
  MODE=client
  LOCAL=LAN-ADDRESS:51830
  REMOTE=SITE2-PUBLIC-IP:51830
  FORWARD=10.88.0.1:51830
  TTL=2
  ```

* **NATs:** the plain punch needs both routers to keep the local port as the public one; else `--birthday=hard` on the router that randomizes and `easy` on the other; two random ones aren't supported.
* **Start order:** zole wants the `--ttl` side first, lest a Linux NAT move its port; independent restarts don't guarantee it (unknown for consumer routers).
* **Limits to record:** public IPs written into configs (dynamic DNS later); anything reaching `10.88.0.1:51830` can take the flow (acceptable on a trusted host); an outage costs up to `--timeout` plus a new punch.
* **Steps:**
  1. **VM test** in zole's `test/nat` topology: two wgtest sites behind MASQUERADE, with a ping, a dark-link recovery, and a restart.
  2. **Probe the routers,** with approval: `zole punch` between sites 1 and 2, and 2 and 3, on 51830 and 51831, only between the sites' own addresses, to learn plain or birthday.
  3. **Build** the configs and `run` in [zole/justfile](../zole/justfile); update [README.md](README.md)'s dialer endpoints and router forward, and [sites.svg](sites.svg).
  4. **Deploy** once the site-to-host mapping and keys are settled.
* **Unresolved:** whether site 2's router can forward ports; the routers' NAT behavior.

[^user-zole]: The user's request, 2027-01-01, to propose proxying WireGuard through zole, saved for later.

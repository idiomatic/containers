# Containers

Podman containers for home servers at three sites, one per directory, each driven by its justfile. [wireguard](wireguard/README.md) joins container networks across sites and through VPNs, each site's apps share a [pod](pod/README.md) on them, and [socat](socat/README.md) relays their ports out.

## Usage

* **Commands:** run in the container's directory as `just config=FILE RECIPE…`; `just` alone lists the recipes.
* **Configs:** pods, tunnels, and the apps that join container networks (caddy, samba, tinyproxy, transmission, zsmbd, znfsd, and every relay) read a config such as `site2.env` beside the justfile; an app's names its pod as `POD`, as [example.env](samba/example.env) does, and the [pod](pod/README.md)'s names the networks and addresses. Site configs are ignored by Git.
* **No config:** caddy, samba, zsmbd, and znfsd run in no pod, on podman's default network alone, reachable from the LAN but not from peer sites; tinyproxy and transmission refuse to run, so their traffic never bypasses the VPN.

## Common recipes

* **`all`:** `build`, then `setup` where the app has it, then `run`; wireguard runs `mknet` in place of `setup`.
* **`build`:** builds the image from the directory's Dockerfile; caddy, emby, and jellyfin pull theirs instead.
* **`setup`:** creates the app's volumes and copies in its config; safe to rerun.
  * **On ZFS:** where the pool `tank` exists, each volume binds a directory under `/tank`: the app's own in dataset `tank/APP`, shared ones in `tank/shared`, `tank/downloads`, and the like. `pool=NAME` picks another pool.
  * **Elsewhere:** podman's own volumes, of the same names.
* **`run`:** creates any missing volume as `setup` does, without copying in the config, so podman never makes one of its own unbound; then starts the container, replacing a running one; it restarts on boot unless stopped. `start` is the same.
* **`upgrade`:** `build`, then `run`.
* **`stop`:** removes the container; its data stays.
* **`rmimage`:** removes the image.
* **`destroy`:** `stop` and `rmimage`, then deletes the app's own data: its volumes, and on ZFS its dataset. It doesn't ask first, and leaves shared data alone. wireguard's removes its network.
* **Reruns:** `destroy` and `rmshared` skip what's already gone.
* **`rmshared`:** deletes the data the app shares with other apps, with their datasets on ZFS, and removes any container still using it, after asking; `just --yes rmshared` doesn't ask.
* **Limit:** `just -n` doesn't evaluate the ZFS check, so on ZFS its dry run omits the `zfs` commands and the volumes' binds.
* **Limit:** podman gives an empty volume its mount point's owner, and the image's files there, when a container first mounts it, so an empty shared directory becomes the first app's (zsmbd and znfsd make theirs their run-as user's); directories with files keep their owner (tested on bind volumes).

## Containers

* **avahi:** advertises the host's samba over mDNS (Bonjour), from [samba.service](avahi/samba.service), so Macs list it in Finder's sidebar and offer it as a Time Machine disk. Runs on the host's network.
* **caddy:** a web server that shows `/tank/shared` as browsable directory listings on ports 80 and 443, hiding macOS and Synology metadata files. Its [Caddyfile](caddy/Caddyfile) is copied into `caddy-config`; `reload` applies changes without a restart. Peer sites reach it through socat relays.
* **emby:** the Emby media server, on ports 8096 (HTTP) and 8920 (HTTPS), with `/tank/shared` and `/tank/downloads` as its media.
* **jellyfin:** the Jellyfin media server, on host port 8196 with discovery on UDP 7359, running as the user who starts it, with `/tank/shared` and `/tank/downloads` mounted read-only.
* **pod:** a site's apps and relays in one network namespace, with one address per network; see [pod/README.md](pod/README.md).
* **samba:** an SMB file server, tuned for macOS clients, with home directories, a Time Machine share, and Shared, Downloads, and Review shares, on ports 139 and 445. Its users and their UIDs are listed in `/tank/samba/var/users` (`USER:UID`), which `adduser`, `deluser`, and `addpdb` maintain, and from which the container recreates their accounts each time it starts, logging lines it can't add and Samba users the file lacks. `adduser` also creates the user's home; `listpdb` lists Samba passwords.
* **socat:** relays one TCP port from a container network to the LAN and peer sites; see [socat/README.md](socat/README.md).
* **tinyproxy:** an HTTP proxy on port 8080 inside a VPN network, so a browser's traffic leaves through the provider; reached through a socat relay. `test PROXY` fetches the public address it exits from.
* **transmission:** a BitTorrent client inside a VPN network, downloading into `/tank/downloads` (`incomplete`, then `complete`) and watching `transmission-watch` for torrent files. Its web UI, on port 9091, is reached through a socat relay.
* **wireguard:** joins a container network across sites, or sends it out through a VPN provider; see [wireguard/README.md](wireguard/README.md).
* **zole:** [zole](https://github.com/idiomatic/zole), which punches through the NATs between two peers and tunnels a local service through the hole, built from its `main` (`just build`, or `podman build --build-arg REF=COMMIT .` for another) with Alpine's Zig. `just run ARGS…` runs it in the foreground on the host's network, so the NAT sees the host's own ports. Limit: Apple's `container` (macOS) has no host network, and its NAT changes the ports, so zole in it doesn't get through; a `--birthday=hard` punch from it reached the peer, which then carried no data.
* **znfsd:** [znfsd](https://github.com/idiomatic/znfsd), an NFS v3 server, built from its `main` (`--build-arg REF=COMMIT` for another) with Alpine's Zig. It serves the rules in `/tank/znfsd/exports` (one per line; `addexport RULE`, `delexport PATH`, `exports`) from `/tank/shared`, `downloads`, and `review`, as user `znfsd` (`uid` and `gid`, default 1000), on ports 2049 and 20048 without a portmapper, so clients name them (`mount -o vers=3,nolock,port=2049,mountport=20048`). Peer sites reach it through two relays, whose unreserved source ports need `insecure` in their rule, with the relays' pod's address as its client (`/tank/shared:insecure,writers=art:10.250.1.33`); Limit: a site's clients all come from its relays, so one rule covers them all. Its accounts, the names rules' `writers=` and `readers=` may give, are in `/tank/znfsd/users` (`USER:UID`; `adduser USER UID`, `deluser`, `users`). Edits apply at the next `just run`; a rule naming a missing user keeps it from starting.
* **zsmbd:** [zsmbd](https://github.com/idiomatic/zsmbd), an SMB 3.1.1 server, built the same way with `-Dcpu=native`, so signing and encryption use the building host's hardware AES, and the image runs only on CPUs like it. It shares `/tank/shared`, `downloads`, and `review` as Shared, Downloads, and Review, as user `zsmbd` (`uid` and `gid`, default 1000), on port `PORT` from its config ([example.env](zsmbd/example.env); default 445; 4450 beside samba, in one pod or on one host). Its users, shares, and settings are in `/tank/zsmbd/zsmbd.conf`: `adduser USER` (prompts for the password, or reads it from stdin), `deluser`, `users`, and `cli ARGS…` for any other zsmbd command; a running server applies changes at once.

## Todo

* drey (buddyshare)
* configurator

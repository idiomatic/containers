FROM docker.io/library/alpine:latest

RUN apk add --no-cache transmission-daemon transmission-remote transmission-extra

ENTRYPOINT ["/usr/bin/transmission-daemon", "--foreground", "--config-dir", "/config"]

EXPOSE 9091

VOLUME /config
VOLUME /downloads
VOLUME /watch

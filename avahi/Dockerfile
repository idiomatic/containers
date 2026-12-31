FROM docker.io/library/alpine:latest

RUN apk add --no-cache avahi

RUN sed -i.bak -e 's/^#*enable-dbus=.*/enable-dbus=no/' \
    -e 's/^#enable-reflector=.*/enable-reflector=yes/' \
    -e 's/^#allow-interfaces=.*/allow-interfaces=/' \
    /etc/avahi/avahi-daemon.conf

ENTRYPOINT ["avahi-daemon", "--no-rlimits"]

VOLUME /etc/avahi/services

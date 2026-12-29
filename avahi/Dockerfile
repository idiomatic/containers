FROM docker.io/library/alpine:latest

RUN set -eux && \
    apk --update --no-cache add avahi

RUN sed -i.bak -e 's/^#*enable-dbus=.*/enable-dbus=no/' \
    -e 's/^#enable-reflector=.*/enable-reflector=yes/' \
    -e 's/^#allow-interfaces=.*/allow-interfaces=eth0,eth1,eth2/' \
    /etc/avahi/avahi-daemon.conf

#COPY samba.service /etc/avahi/services/

ENTRYPOINT ["avahi-daemon", "--no-rlimits"]

VOLUME /etc/avahi/services

FROM docker.io/library/alpine:latest

ENV GID=1000

RUN set -eux && \
    apk add --no-cache samba && \
    addgroup -S -g $GID samba && \
    mkdir -m 1775 -p /usr/share/samba && \
    chgrp samba /usr/share/samba

EXPOSE 137/udp
EXPOSE 138/udp
EXPOSE 139
EXPOSE 445

# HEALTHCHECK ...

COPY entrypoint.sh smbaccounts smbaddusers smbdelusers /usr/bin/

ENTRYPOINT ["entrypoint.sh"]

VOLUME /etc/samba
VOLUME /var/lib/samba

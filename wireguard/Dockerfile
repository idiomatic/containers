FROM docker.io/library/alpine:latest

RUN set -eux && \
    apk --update --no-cache add wireguard-tools-wg nftables iproute2

COPY entrypoint.sh /usr/local/bin/

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

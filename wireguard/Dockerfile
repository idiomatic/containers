FROM docker.io/library/alpine:latest

RUN apk add --no-cache wireguard-tools-wg nftables iproute2

COPY entrypoint.sh /usr/local/bin/

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

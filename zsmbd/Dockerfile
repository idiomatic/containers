FROM docker.io/library/alpine:latest AS builder

RUN apk add --no-cache git zig

ARG REF=main
RUN git clone https://github.com/idiomatic/zsmbd.git /src && git -C /src checkout "$REF"
WORKDIR /src
# -Dcpu=native: this host's hardware AES, without which signing and encryption run many times slower.
RUN zig build -Doptimize=ReleaseSafe -Dcpu=native --prefix /usr/local

FROM docker.io/library/alpine:latest

# The user serve runs as once its ports are bound, which owns what it writes.
ARG UID=1000
ARG GID=1000
RUN addgroup -g "$GID" zsmbd && adduser -D -H -u "$UID" -G zsmbd -s /bin/false zsmbd
# podman gives an empty volume its mount point's owner on first use, so these start as zsmbd's.
RUN mkdir -p /etc/zsmbd /tank/shared /tank/downloads /tank/review && chown zsmbd:zsmbd /etc/zsmbd /tank/shared /tank/downloads /tank/review

COPY --from=builder /usr/local/bin/zsmbd /usr/local/bin/zsmbd

ENTRYPOINT ["zsmbd"]

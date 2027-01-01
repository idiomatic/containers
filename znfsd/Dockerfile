FROM docker.io/library/alpine:latest AS builder

RUN apk add --no-cache git zig

ARG REF=main
RUN git clone https://github.com/idiomatic/znfsd.git /src && git -C /src checkout "$REF"
WORKDIR /src
RUN zig build -Doptimize=ReleaseSafe --prefix /usr/local

FROM docker.io/library/alpine:latest

# The user serve runs as once its ports are bound, which owns what it writes.
ARG UID=1000
ARG GID=1000
RUN addgroup -g "$GID" znfsd && adduser -D -H -u "$UID" -G znfsd -s /bin/false znfsd
# podman gives an empty volume its mount point's owner on first use, so these start as znfsd's.
RUN mkdir -p /tank/shared /tank/downloads /tank/review && chown znfsd:znfsd /tank/shared /tank/downloads /tank/review

COPY --from=builder /usr/local/bin/znfsd /usr/local/bin/znfsd
COPY entrypoint.sh /usr/local/bin/

ENTRYPOINT ["entrypoint.sh"]

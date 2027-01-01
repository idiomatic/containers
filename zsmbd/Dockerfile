FROM docker.io/library/alpine:latest AS builder

RUN apk add --no-cache git zig

ARG REF=main
RUN git clone https://github.com/idiomatic/zsmbd.git /src && git -C /src checkout "$REF"
WORKDIR /src
RUN zig build -Doptimize=ReleaseSafe -Dcpu=native --prefix /usr/local

FROM docker.io/library/alpine:latest

ARG UID=1000
ARG GID=1000
RUN addgroup -g "$GID" zsmbd && adduser -D -H -u "$UID" -G zsmbd -s /bin/false zsmbd
RUN mkdir -p /etc/zsmbd /tank/shared /tank/downloads /tank/review && chown zsmbd:zsmbd /etc/zsmbd /tank/shared /tank/downloads /tank/review

COPY --from=builder /usr/local/bin/zsmbd /usr/local/bin/zsmbd

ENTRYPOINT ["zsmbd"]

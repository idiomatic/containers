FROM docker.io/library/alpine:latest AS builder

RUN apk add --no-cache git zig

ARG REF=main
RUN git clone https://github.com/idiomatic/zsmbd.git /src && git -C /src checkout "$REF"
WORKDIR /src
# -Dcpu=native: this host's hardware AES, without which signing and encryption run many times slower.
RUN zig build -Doptimize=ReleaseSafe -Dcpu=native --prefix /usr/local

FROM docker.io/library/alpine:latest

COPY --from=builder /usr/local/bin/zsmbd /usr/local/bin/zsmbd

ENTRYPOINT ["zsmbd"]

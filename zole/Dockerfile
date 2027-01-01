FROM docker.io/library/alpine:latest AS builder

RUN apk add --no-cache git zig

ARG REF=main
RUN git clone https://github.com/idiomatic/zole.git /src && git -C /src checkout "$REF"
WORKDIR /src
RUN zig build -Doptimize=ReleaseSafe --prefix /usr/local

FROM docker.io/library/alpine:latest

COPY --from=builder /usr/local/bin/zole /usr/local/bin/zole

ENTRYPOINT ["zole"]

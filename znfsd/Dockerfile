FROM docker.io/library/alpine:latest AS builder

RUN apk add --no-cache git zig

ARG REF=main
RUN git clone https://github.com/idiomatic/znfsd.git /src && git -C /src checkout "$REF"
WORKDIR /src
RUN zig build -Doptimize=ReleaseSafe --prefix /usr/local

FROM docker.io/library/alpine:latest

COPY --from=builder /usr/local/bin/znfsd /usr/local/bin/znfsd

ENTRYPOINT ["znfsd"]

FROM docker.io/library/alpine:latest

RUN set -eux && \
    apk --update --no-cache add socat

ENTRYPOINT ["socat"]

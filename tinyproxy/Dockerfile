FROM docker.io/library/alpine:latest

RUN apk add --no-cache tinyproxy

COPY tinyproxy.conf /etc/tinyproxy/tinyproxy.conf

CMD ["tinyproxy", "-d"]

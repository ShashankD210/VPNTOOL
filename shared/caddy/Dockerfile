# Rebuild the official Caddy v2.11.9 source with patched Go stdlib/modules.
# Fetch the signed release tag so Go build metadata retains the v2.11.9 version.
ARG GO_BASE=golang:1.27.5-alpine
ARG CADDY_BASE=caddy:2.11.9-alpine

FROM ${GO_BASE} AS build
RUN apk upgrade --no-cache && apk add --no-cache git
WORKDIR /src/caddy
RUN git init \
    && git remote add origin https://github.com/caddyserver/caddy.git \
    && git fetch --depth 1 origin refs/tags/v2.11.9:refs/tags/v2.11.9 \
    && git checkout --detach refs/tags/v2.11.9 \
    && test "$(git rev-parse HEAD)" = 0d98caea58f794f88e709b1bef2880996a471bca \
    && git describe --exact-match --tags HEAD
RUN go get github.com/klauspost/compress@v1.20.2 golang.org/x/net@v0.64.0 \
    && go mod tidy \
    && go version \
    && go build -trimpath -ldflags="-s -w" -o /out/caddy ./cmd/caddy \
    && go version -m /out/caddy

FROM ${CADDY_BASE}
RUN apk upgrade --no-cache \
    && addgroup -S -g 1000 caddy \
    && adduser -S -D -H -u 1000 -G caddy caddy \
    && mkdir -p /data/caddy /config/caddy \
    && chmod 1777 /data/caddy /config/caddy
COPY --from=build /out/caddy /usr/bin/caddy
RUN chmod 0755 /usr/bin/caddy && /usr/bin/caddy version
USER 1000:1000
LABEL org.opencontainers.image.title="Caddy hardened rebuild"
LABEL org.opencontainers.image.version="2.11.9-hardened"

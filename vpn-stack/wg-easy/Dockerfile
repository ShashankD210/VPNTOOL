# Rebuild the WireGuard Go helper with a patched Go toolchain and refresh
# Alpine runtime packages on top of the reviewed upstream wg-easy release.
ARG WG_EASY_BASE=ghcr.io/wg-easy/wg-easy:15.5.0

FROM node:krypton-alpine@sha256:06d7adf3e0ef61a13f1d28682726366f97a15aa1888c934d3ecec86c33918b53 AS awg-builder

RUN apk upgrade --no-cache \
    && apk add --no-cache build-base go git

WORKDIR /src/amneziawg-go
RUN git init \
    && git remote add origin https://github.com/amnezia-vpn/amneziawg-go.git \
    && git fetch --depth 1 origin b5928efb6ca19f0153958460c3d141f04abc5c2e \
    && git checkout --detach FETCH_HEAD \
    && git tag v3.1.20260828 \
    && go version \
    && make

FROM ${WG_EASY_BASE}

USER root
RUN apk upgrade --no-cache

COPY --from=awg-builder /src/amneziawg-go/amneziawg-go /usr/bin/amneziawg-go

LABEL org.opencontainers.image.title="wg-easy hardened build"
LABEL org.opencontainers.image.version="15.5.0-hardened"

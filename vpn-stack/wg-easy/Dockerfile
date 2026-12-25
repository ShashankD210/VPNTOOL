# Rebuild wg-easy v15.5.0 from its signed, immutable source commit.
# OS packages and embedded third-party components are upgraded to patched versions.
ARG NODE_BASE=node:krypton-alpine@sha256:06d7adf3e0ef61a13f1d28682726366f97a15aa1888c934d3ecec86c33918b53
ARG WG_EASY_BASE=ghcr.io/wg-easy/wg-easy:15.5.0

FROM ${NODE_BASE} AS build

RUN apk upgrade --no-cache \
    && apk add --no-cache linux-headers build-base go git

WORKDIR /src
RUN git init wg-easy \
    && cd wg-easy \
    && git remote add origin https://github.com/wg-easy/wg-easy.git \
    && git fetch --depth 1 origin 99970aaa0ae21c298e7cf922cebfc23d89618c14 \
    && git checkout --detach FETCH_HEAD

WORKDIR /src/wg-easy/src
RUN npm install --global corepack@0.37.0 \
    && corepack enable pnpm

# Apply exact security fixes for vulnerable transitive frontend packages.
# pnpm v12 reads dependency overrides from the workspace configuration.
RUN printf '%s\n' \
    "overrides:" \
    "  '@intlify/core': 11.4.19" \
    "  '@intlify/core-base': 11.4.19" \
    "  '@intlify/shared': 11.4.19" \
    "  brace-expansion: 5.0.11" \
    "  http-cache-semantics: 4.3.0" \
    "  tar: 8.0.2" \
    "  undici: 6.29.1" \
    "  ws: 8.23.0" \
    >> pnpm-workspace.yaml
RUN pnpm install --no-frozen-lockfile
RUN pnpm build

# Build the AmneziaWG userspace helper from an immutable upstream commit
# using the patched Go toolchain installed above.
WORKDIR /src/amneziawg-go
RUN git init \
    && git remote add origin https://github.com/amnezia-vpn/amneziawg-go.git \
    && git fetch --depth 1 origin b5928efb6ca19f0153958460c3d141f04abc5c2e \
    && git checkout --detach FETCH_HEAD \
    && git tag v3.1.20260828 \
    && go get golang.org/x/crypto@v0.60.0 golang.org/x/net@v0.64.0 \
    && go mod tidy \
    && go version \
    && make

# Build the matching AmneziaWG kernel tools.
WORKDIR /src/amneziawg-tools
RUN git init \
    && git remote add origin https://github.com/amnezia-vpn/amneziawg-tools.git \
    && git fetch --depth 1 origin ee0f0a9aa34ff0a0da4b3433b9512781cfe02843 \
    && git checkout --detach FETCH_HEAD \
    && git tag v3.1.20260812
WORKDIR /src/amneziawg-tools/src
RUN make \
    && sed -i 's|\[\[ $proto == -4 \]\] && cmd sysctl -q net\.ipv4\.conf\.all\.src_valid_mark=1|[[ $proto == -4 ]] \&\& [[ $(sysctl -n net.ipv4.conf.all.src_valid_mark) != 1 ]] \&\& cmd sysctl -q net\.ipv4\.conf\.all\.src_valid_mark=1|' ./wg-quick/linux.bash

FROM ${NODE_BASE} AS build-libsql
WORKDIR /app
RUN npm install --no-save --omit=dev libsql@0.5.29

FROM ${WG_EASY_BASE}

# wg-easy requires root to configure WireGuard interfaces, routes and firewall rules.
# This is an intentional, narrowly scoped exception; Compose grants only the
# network capabilities required by the service and enables no-new-privileges.
#trivy:ignore:AVD-DS-0002
USER root
RUN apk upgrade --no-cache \
    && rm -rf /app \
    && mkdir -p /app \
    && rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack \
    && rm -f /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack

COPY --from=build /src/wg-easy/src/.output /app
COPY --from=build /src/wg-easy/src/server/database/migrations /app/server/database/migrations
COPY --from=build-libsql /app/node_modules /app/server/node_modules

COPY --from=build /src/wg-easy/src/cli/cli.sh /usr/local/bin/cli
RUN chmod +x /usr/local/bin/cli

COPY --from=build /src/amneziawg-go/amneziawg-go /usr/bin/amneziawg-go
COPY --from=build /src/amneziawg-tools/src/wg /usr/bin/awg
COPY --from=build /src/amneziawg-tools/src/wg-quick/linux.bash /usr/bin/awg-quick
RUN chmod +x /usr/bin/amneziawg-go /usr/bin/awg /usr/bin/awg-quick

LABEL org.opencontainers.image.title="wg-easy hardened build"
LABEL org.opencontainers.image.version="15.5.0-hardened"

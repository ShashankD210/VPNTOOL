# Rebuild the upstream Prometheus release with current patched Go and x/net.
ARG PROMETHEUS_VERSION=3.17.0

FROM golang:1.27.5-alpine AS build
ARG PROMETHEUS_VERSION
# SHA-256 published for the matching official Prometheus v3.17.0 UI release asset.
ARG PROMETHEUS_WEB_UI_SHA256=7ccce00ce1179e1b9efb28c82b63b6bed11b6503be9a371cb364f6be9cb84d01
RUN apk add --no-cache bash ca-certificates curl git make
WORKDIR /src
RUN git clone --depth 1 --branch "v${PROMETHEUS_VERSION}" https://github.com/prometheus/prometheus.git .
# Prometheus' builtinassets build tag requires the generated embed.go file.
# Use the official prebuilt UI archive to avoid Node/npm and verify it against
# the pinned SHA-256 before extracting or embedding any release assets.
RUN curl -fsSL -o "/tmp/prometheus-web-ui-${PROMETHEUS_VERSION}.tar.gz" \
      "https://github.com/prometheus/prometheus/releases/download/v${PROMETHEUS_VERSION}/prometheus-web-ui-${PROMETHEUS_VERSION}.tar.gz" \
    && echo "${PROMETHEUS_WEB_UI_SHA256}  /tmp/prometheus-web-ui-${PROMETHEUS_VERSION}.tar.gz" | sha256sum -c - \
    && tar -xzf "/tmp/prometheus-web-ui-${PROMETHEUS_VERSION}.tar.gz" -C web/ui \
    && PREBUILT_ASSETS_STATIC_DIR=web/ui/static make assets-compress \
    && rm -f "/tmp/prometheus-web-ui-${PROMETHEUS_VERSION}.tar.gz"
RUN go get golang.org/x/net@v0.64.0 \
    && go mod tidy \
    && PROMETHEUS_REVISION="$(git rev-parse HEAD)" \
    && CGO_ENABLED=0 GOTOOLCHAIN=local go build -buildvcs=false -trimpath \
      -tags netgo,builtinassets \
      -ldflags="-s -w -X github.com/prometheus/common/version.Version=${PROMETHEUS_VERSION} -X github.com/prometheus/common/version.Revision=${PROMETHEUS_REVISION}" \
      -o /out/prometheus ./cmd/prometheus \
    && CGO_ENABLED=0 GOTOOLCHAIN=local go build -buildvcs=false -trimpath \
      -tags netgo,builtinassets \
      -ldflags="-s -w -X github.com/prometheus/common/version.Version=${PROMETHEUS_VERSION} -X github.com/prometheus/common/version.Revision=${PROMETHEUS_REVISION}" \
      -o /out/promtool ./cmd/promtool

FROM prom/prometheus:v${PROMETHEUS_VERSION}
COPY --from=build --chown=65534:65534 /out/prometheus /bin/prometheus
COPY --from=build --chown=65534:65534 /out/promtool /bin/promtool
USER 65534:65534
LABEL org.opencontainers.image.title="Prometheus hardened rebuild" \
      org.opencontainers.image.version="${PROMETHEUS_VERSION}-hardened" \
      org.opencontainers.image.source="https://github.com/prometheus/prometheus"

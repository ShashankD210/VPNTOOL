# Rebuild the upstream Prometheus release with current patched Go and x/net.
ARG PROMETHEUS_VERSION=3.17.0

FROM golang:1.27.5-alpine AS build
ARG PROMETHEUS_VERSION
RUN apk add --no-cache ca-certificates git make wget
WORKDIR /src
RUN git clone --depth 1 --branch "v${PROMETHEUS_VERSION}" https://github.com/prometheus/prometheus.git .
# Prometheus' builtinassets build tag requires the generated embed.go file.
# Use the upstream release's prebuilt UI archive to avoid pulling Node/npm into
# this hardened Go builder, and verify it against the release checksum manifest.
RUN wget -qO "/tmp/prometheus-web-ui-${PROMETHEUS_VERSION}.tar.gz" \
      "https://github.com/prometheus/prometheus/releases/download/v${PROMETHEUS_VERSION}/prometheus-web-ui-${PROMETHEUS_VERSION}.tar.gz" \
    && wget -qO /tmp/prometheus-sha256sums.txt \
      "https://github.com/prometheus/prometheus/releases/download/v${PROMETHEUS_VERSION}/sha256sums.txt" \
    && grep -E "^[[:xdigit:]]{64}  prometheus-web-ui-${PROMETHEUS_VERSION}\\.tar\\.gz$" /tmp/prometheus-sha256sums.txt \
      > /tmp/prometheus-web-ui.sha256 \
    && test -s /tmp/prometheus-web-ui.sha256 \
    && (cd /tmp && sha256sum -c prometheus-web-ui.sha256) \
    && tar -xzf "/tmp/prometheus-web-ui-${PROMETHEUS_VERSION}.tar.gz" -C web/ui \
    && PREBUILT_ASSETS_STATIC_DIR=web/ui/static make assets-compress \
    && rm -f /tmp/prometheus-web-ui-${PROMETHEUS_VERSION}.tar.gz /tmp/prometheus-sha256sums.txt /tmp/prometheus-web-ui.sha256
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

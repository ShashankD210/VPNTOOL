# Rebuild the upstream Node Exporter release with patched Go and x/net.
ARG NODE_EXPORTER_VERSION=1.13.1

FROM golang:1.27.5-alpine AS build
ARG NODE_EXPORTER_VERSION
RUN apk add --no-cache ca-certificates git
WORKDIR /src
RUN git clone --depth 1 --branch "v${NODE_EXPORTER_VERSION}" https://github.com/prometheus/node_exporter.git .
# The upstream v1.13.1 release was built with Go 1.27.4 and x/net v0.62.0.
# Upgrade both components so the resulting binary contains the fixed versions.
RUN go get golang.org/x/net@v0.64.0 \
    && go mod tidy \
    && go mod verify \
    && CGO_ENABLED=0 GOTOOLCHAIN=local go build -buildvcs=false -trimpath \
      -ldflags="-s -w -X github.com/prometheus/common/version.Version=${NODE_EXPORTER_VERSION}" \
      -o /out/node_exporter . \
    && go version -m /out/node_exporter | grep -F 'golang.org/x/net v0.64.0'

FROM prom/node-exporter:v${NODE_EXPORTER_VERSION}
COPY --from=build --chown=65534:65534 /out/node_exporter /bin/node_exporter
USER 65534:65534
LABEL org.opencontainers.image.title="Node Exporter hardened rebuild" \
      org.opencontainers.image.version="${NODE_EXPORTER_VERSION}-hardened" \
      org.opencontainers.image.source="https://github.com/prometheus/node_exporter"

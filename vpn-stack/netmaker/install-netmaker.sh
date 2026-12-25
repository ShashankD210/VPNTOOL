#!/usr/bin/env bash
# Secure wrapper for the official Netmaker installer.
# Keeps Netmaker state under /opt/netmaker and pins installer/config assets to
# an immutable upstream commit rather than downloading from the moving master branch.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NETMAKER_VERSION="v1.8.5"
NETMAKER_COMMIT="33388992fa752bb52addff9eaeb6b9b846c191a9"
NETMAKER_INSTALL_DIR="/opt/netmaker"
INSTALLER_URL="https://raw.githubusercontent.com/gravitl/netmaker/$NETMAKER_COMMIT/scripts/nm-quick.sh"

if [[ "$EUID" -ne 0 ]]; then
  exec sudo -- bash "$0" "$@"
fi

if ! command -v curl >/dev/null 2>&1; then
  echo "curl is required to download the pinned upstream installer." >&2
  exit 1
fi

install -d -m 700 "$NETMAKER_INSTALL_DIR"
TMP_SCRIPT="$(mktemp "$NETMAKER_INSTALL_DIR/.nm-quick.XXXXXX")"
trap 'rm -f "$TMP_SCRIPT"' EXIT

echo "Downloading Netmaker $NETMAKER_VERSION installer from immutable commit $NETMAKER_COMMIT..."
curl --fail --silent --show-error --location --proto '=https' --tlsv1.2 \
  --output "$TMP_SCRIPT" "$INSTALLER_URL"

if ! grep -q "^LATEST=$NETMAKER_VERSION$" "$TMP_SCRIPT"; then
  echo "Downloaded installer does not identify the expected release $NETMAKER_VERSION." >&2
  exit 1
fi

# The upstream release script otherwise downloads Compose/Caddy/config assets
# from the moving master branch. Pin those secondary downloads to the same commit.
if ! grep -q '^BRANCH=master$' "$TMP_SCRIPT"; then
  echo "Unexpected upstream installer layout; refusing to patch an unrecognized script." >&2
  exit 1
fi
sed -i "s/^BRANCH=master$/BRANCH=$NETMAKER_COMMIT/" "$TMP_SCRIPT"
bash -n "$TMP_SCRIPT"
install -m 700 "$TMP_SCRIPT" "$NETMAKER_INSTALL_DIR/nm-quick.sh"
rm -f "$TMP_SCRIPT"
trap - EXIT

echo "Netmaker's persistent installation directory is $NETMAKER_INSTALL_DIR."
echo "Starting the official installer. Pass -c, -p, -m, or -s as required."
for arg in "$@"; do
  if [[ "$arg" == -*m* ]]; then
    echo "WARNING: Pro monitoring downloads dashboards/config from unversioned downloads.netmaker.io URLs; review those assets before production use." >&2
  fi
done
"$NETMAKER_INSTALL_DIR/nm-quick.sh" "$@"

ENV_FILE="$NETMAKER_INSTALL_DIR/netmaker.env"
if [[ ! -f "$ENV_FILE" ]]; then
  echo "Netmaker installer did not create $ENV_FILE; review installer output." >&2
  exit 1
fi

set_env_value() {
  local key="$1" value="$2"
  if grep -q "^$key=" "$ENV_FILE"; then
    sed -i "s|^$key=.*|$key=$value|" "$ENV_FILE"
  else
    printf '%s=%s\n' "$key" "$value" >> "$ENV_FILE"
  fi
}

DOMAIN="$(sed -n 's/^NM_DOMAIN=//p' "$ENV_FILE" | head -n1 | sed -E "s/^['\"]|['\"]$//g" | tr -d '[:space:]')"
if [[ "$DOMAIN" =~ ^[A-Za-z0-9.-]+$ ]]; then
  CURRENT_CORS="$(sed -n 's/^CORS_ALLOWED_ORIGIN=//p' "$ENV_FILE" | head -n1 | tr -d '[:space:]')"
  if [[ -z "$CURRENT_CORS" || "$CURRENT_CORS" == "*" ]]; then
    set_env_value "CORS_ALLOWED_ORIGIN" "https://dashboard.$DOMAIN"
  fi
else
  echo "WARNING: NM_DOMAIN is missing or invalid; set CORS_ALLOWED_ORIGIN to the exact dashboard origin in netmaker.env." >&2
fi

# Avoid permanently displaying enrollment/client keys in the dashboard.
set_env_value "DISPLAY_KEYS" "off"

# Fail closed for SSO self-registration until an administrator sets the
# organization's exact email domain(s) in netmaker.env.
CURRENT_ALLOWED_DOMAINS="$(sed -n 's/^ALLOWED_EMAIL_DOMAINS=//p' "$ENV_FILE" | head -n1 | tr -d '[:space:]')"
if [[ -z "$CURRENT_ALLOWED_DOMAINS" || "$CURRENT_ALLOWED_DOMAINS" == "*" ]]; then
  set_env_value "ALLOWED_EMAIL_DOMAINS" "REPLACE_WITH_YOUR_ORG_DOMAIN"
  echo "ACTION REQUIRED: replace ALLOWED_EMAIL_DOMAINS in netmaker.env before enabling OAuth/SSO."
fi

# The pinned upstream Pro compose file still uses floating monitoring tags
# and an older Mosquitto patch. Keep those images on reviewed release tags.
COMPOSE_FILE="$NETMAKER_INSTALL_DIR/docker-compose.yml"
if [[ -f "$COMPOSE_FILE" ]]; then
  sed -i 's|eclipse-mosquitto:2.0.15-openssl|eclipse-mosquitto:2.0.23-openssl|g' "$COMPOSE_FILE"
fi
OVERRIDE_FILE="$NETMAKER_INSTALL_DIR/docker-compose.override.yml"
if [[ -f "$OVERRIDE_FILE" ]]; then
  sed -i 's|prom/prometheus:latest|prom/prometheus:v3.17.0|g' "$OVERRIDE_FILE"
  sed -i 's|grafana/grafana:latest|grafana/grafana:13.4.1|g' "$OVERRIDE_FILE"
fi

# Replace Netmaker's Caddy image with the same locally built, patched runtime
# used by the primary VPN and intake stacks. Build it before pulling other images.
CADDY_BUILD_DIR="$(cd "$SCRIPT_DIR/../../shared/caddy" && pwd)"
docker build -t vpntool/caddy:2.11.9-hardened -f "$CADDY_BUILD_DIR/Dockerfile" "$CADDY_BUILD_DIR"
if grep -Eq 'image:[[:space:]]*caddy:' "$COMPOSE_FILE"; then
  sed -i -E 's|image:[[:space:]]*caddy:[^[:space:]]+|image: vpntool/caddy:2.11.9-hardened|' "$COMPOSE_FILE"
fi
cat >> "$OVERRIDE_FILE" <<'EOF'

services:
  caddy:
    user: "1000:1000"
    cap_add:
      - NET_BIND_SERVICE
EOF

cd "$NETMAKER_INSTALL_DIR"
docker compose config --quiet
mapfile -t PULL_SERVICES < <(docker compose config --services | grep -vx 'caddy' || true)
if [[ ${#PULL_SERVICES[@]} -gt 0 ]]; then
  docker compose pull "${PULL_SERVICES[@]}"
fi
docker compose up -d --force-recreate

cat <<EOF

Netmaker $NETMAKER_VERSION installation completed under $NETMAKER_INSTALL_DIR.

Production follow-up:
1. Review netmaker.env; set ALLOWED_EMAIL_DOMAINS to your exact organization domain(s).
2. Enable Netmaker MFA for all administrator accounts.
3. Configure least-privilege network ACLs before enrolling untrusted devices.
4. Run the repository backup script (vpn-stack/netmaker/backup-netmaker.sh) and complete the restore drill in SECURITY.md.
5. Restrict inbound ports at the host/cloud firewall to the documented services actually used.
EOF

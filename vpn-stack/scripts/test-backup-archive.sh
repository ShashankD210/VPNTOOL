#!/usr/bin/env bash
# Synthetic, isolated archive/restore rehearsal for the VPN backup format.
# This intentionally uses dummy data only; it does not claim to test a live VPN.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
STACK="$TMP/vpn-stack"
BACKUPS="$TMP/backups"
RESTORE="$TMP/restore"
mkdir -p "$STACK/scripts" "$STACK/monitoring" \
  "$STACK/data/wg-easy-v15" "$STACK/data/caddy_data" \
  "$STACK/data/caddy_config" "$STACK/data/prometheus" \
  "$STACK/data/grafana" "$RESTORE"
cp "$ROOT/vpn-stack/scripts/backup-vpn.sh" "$ROOT/vpn-stack/scripts/verify-backup.sh" "$STACK/scripts/"
printf 'services: {}\n' > "$STACK/docker-compose.yml"
printf 'localhost {}\n' > "$STACK/Caddyfile"
printf 'global: {}\n' > "$STACK/monitoring/prometheus.yml"
printf 'synthetic-vpn-config-not-a-real-key\n' > "$STACK/data/wg-easy-v15/wg0.json"
printf 'synthetic-caddy-certificate-state\n' > "$STACK/data/caddy_data/cert-state.txt"
printf 'synthetic-caddy-runtime-config\n' > "$STACK/data/caddy_config/config-state.txt"
printf 'synthetic-prometheus-tsdb-state\n' > "$STACK/data/prometheus/tsdb-state.txt"
printf 'synthetic-grafana-database-state\n' > "$STACK/data/grafana/grafana-state.txt"

BACKUP_DIR="$BACKUPS" bash "$STACK/scripts/backup-vpn.sh"
ARCHIVE="$BACKUPS/vpn-backup-$(date -u +%F).tar.gz"
bash "$STACK/scripts/verify-backup.sh" "$ARCHIVE"
tar -xzf "$ARCHIVE" -C "$RESTORE"

assert_restored() {
  local relative_path="$1"
  local expected="$2"
  local restored
  restored="$(find "$RESTORE" -path "*/vpn-stack/$relative_path" -type f -print -quit)"
  test -n "$restored"
  grep -qx "$expected" "$restored"
}
assert_restored "data/wg-easy-v15/wg0.json" "synthetic-vpn-config-not-a-real-key"
assert_restored "data/caddy_data/cert-state.txt" "synthetic-caddy-certificate-state"
assert_restored "data/caddy_config/config-state.txt" "synthetic-caddy-runtime-config"
assert_restored "data/prometheus/tsdb-state.txt" "synthetic-prometheus-tsdb-state"
assert_restored "data/grafana/grafana-state.txt" "synthetic-grafana-database-state"

# A missing WireGuard state directory must fail closed and publish no archive.
mv "$STACK/data/wg-easy-v15" "$STACK/data/wg-easy-v15.disabled"
if BACKUP_DIR="$TMP/no-wg-backups" bash "$STACK/scripts/backup-vpn.sh"; then
  echo "Backup unexpectedly succeeded without WireGuard state." >&2
  exit 1
fi
if compgen -G "$TMP/no-wg-backups/vpn-backup-*.tar.gz" >/dev/null; then
  echo "An incomplete backup archive was published." >&2
  exit 1
fi

cp "$ARCHIVE" "$BACKUPS/tampered.tar.gz"
sha256sum "$ARCHIVE" | awk '{print $1 "  tampered.tar.gz"}' > "$BACKUPS/tampered.tar.gz.sha256"
printf 'tamper' >> "$BACKUPS/tampered.tar.gz"
if bash "$STACK/scripts/verify-backup.sh" "$BACKUPS/tampered.tar.gz"; then
  echo "Tampered archive unexpectedly passed verification." >&2
  exit 1
fi
echo "Synthetic VPN backup, full-state restore, fail-closed, and tamper-detection tests passed."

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
mkdir -p "$STACK/scripts" "$STACK/monitoring" "$STACK/data/wg-easy-v15" "$RESTORE"
cp "$ROOT/vpn-stack/scripts/backup-vpn.sh" "$ROOT/vpn-stack/scripts/verify-backup.sh" "$STACK/scripts/"
printf 'services: {}\n' > "$STACK/docker-compose.yml"
printf 'localhost {}\n' > "$STACK/Caddyfile"
printf 'global: {}\n' > "$STACK/monitoring/prometheus.yml"
printf 'synthetic-vpn-config-not-a-real-key\n' > "$STACK/data/wg-easy-v15/wg0.json"

BACKUP_DIR="$BACKUPS" bash "$STACK/scripts/backup-vpn.sh"
ARCHIVE="$BACKUPS/vpn-backup-$(date -u +%F).tar.gz"
bash "$STACK/scripts/verify-backup.sh" "$ARCHIVE"
tar -xzf "$ARCHIVE" -C "$RESTORE"
RESTORED="$(find "$RESTORE" -path '*/vpn-stack/data/wg-easy-v15/wg0.json' -print -quit)"
test -n "$RESTORED"
grep -qx 'synthetic-vpn-config-not-a-real-key' "$RESTORED"

cp "$ARCHIVE" "$BACKUPS/tampered.tar.gz"
sha256sum "$ARCHIVE" | awk '{print $1 "  tampered.tar.gz"}' > "$BACKUPS/tampered.tar.gz.sha256"
printf 'tamper' >> "$BACKUPS/tampered.tar.gz"
if bash "$STACK/scripts/verify-backup.sh" "$BACKUPS/tampered.tar.gz"; then
  echo "Tampered archive unexpectedly passed verification." >&2
  exit 1
fi
echo "Synthetic VPN backup, verification, extraction, and tamper-detection test passed."

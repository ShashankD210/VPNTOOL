#!/usr/bin/env bash
#
# Backs up both legacy v14 and current v15 wg-easy data plus stack config.
# Schedule nightly via cron. Keep backups encrypted and off-host.
set -euo pipefail
umask 077

STACK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKUP_DIR="${BACKUP_DIR:-/backups}"
DATE="$(date +%F)"
ARCHIVE="$BACKUP_DIR/vpn-backup-$DATE.tar.gz"
NETMAKER_DATA="${NETMAKER_DATA:-/root/netmaker-data}"

mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"

TARGETS=(
  "$STACK_DIR/docker-compose.yml"
  "$STACK_DIR/Caddyfile"
  "$STACK_DIR/monitoring/prometheus.yml"
)
found_wg_data=false
for data_dir in "$STACK_DIR/data/wg-easy" "$STACK_DIR/data/wg-easy-v15"; do
  if [[ -d "$data_dir" ]]; then
    TARGETS+=("$data_dir")
    found_wg_data=true
  fi
done
if [[ -d "$NETMAKER_DATA" ]]; then TARGETS+=("$NETMAKER_DATA"); fi

if [[ "$found_wg_data" != true ]]; then
  echo "No wg-easy data directory found; refusing to create an incomplete VPN backup." >&2
  exit 1
fi

tar -czf "$ARCHIVE" "${TARGETS[@]}"
chmod 600 "$ARCHIVE"
sha256sum "$ARCHIVE" > "$ARCHIVE.sha256"
chmod 600 "$ARCHIVE.sha256"

echo "$(date -Is): Backup created at $ARCHIVE"
echo "Verify with: $STACK_DIR/scripts/verify-backup.sh $ARCHIVE"

# Optional offsite sync - configure an encrypted rclone remote first.
# rclone copy "$ARCHIVE" "$ARCHIVE.sha256" remote:vpn-backups/

find "$BACKUP_DIR" -name "vpn-backup-*.tar.gz" -mtime +14 -delete
find "$BACKUP_DIR" -name "vpn-backup-*.tar.gz.sha256" -mtime +14 -delete

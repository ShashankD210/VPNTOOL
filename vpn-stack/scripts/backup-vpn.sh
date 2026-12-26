#!/usr/bin/env bash
# Consistent backup of VPN state and configuration. Store archives encrypted off-host.
set -euo pipefail
umask 077

STACK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKUP_DIR="${BACKUP_DIR:-/backups}"
DATE="$(date -u +%F)"
ARCHIVE="$BACKUP_DIR/vpn-backup-$DATE.tar.gz"
TMP_ARCHIVE="$ARCHIVE.tmp.$$"

mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"
exec 9>"$BACKUP_DIR/.vpn-backup.lock"
if ! flock -n 9; then
  echo "Another VPN backup is already running." >&2
  exit 1
fi
trap 'rm -f "$TMP_ARCHIVE" "$TMP_ARCHIVE.sha256"' EXIT

TARGETS=(
  "$STACK_DIR/docker-compose.yml"
  "$STACK_DIR/Caddyfile"
  "$STACK_DIR/monitoring/prometheus.yml"
)
for required in "${TARGETS[@]}"; do
  if [[ ! -f "$required" ]]; then
    echo "Required VPN config is missing: $required" >&2
    exit 1
  fi
done

found_wg_data=false
for data_dir in "$STACK_DIR/data/wg-easy" "$STACK_DIR/data/wg-easy-v15"; do
  if [[ -d "$data_dir" ]]; then
    TARGETS+=("$data_dir")
    found_wg_data=true
  fi
done
if [[ "$found_wg_data" != true ]]; then
  echo "No wg-easy data directory found; refusing to create an incomplete VPN backup." >&2
  exit 1
fi

# Preserve the other persistent services too. These directories may not exist
# before first deployment; include each one once it has been initialized.
for data_dir in \
  "$STACK_DIR/data/caddy_data" \
  "$STACK_DIR/data/caddy_config" \
  "$STACK_DIR/data/prometheus" \
  "$STACK_DIR/data/grafana"; do
  if [[ -d "$data_dir" ]]; then
    TARGETS+=("$data_dir")
  fi
done

# Archive relative paths (rather than absolute paths) so restore is portable.
RELATIVE_TARGETS=()
for target in "${TARGETS[@]}"; do
  RELATIVE_TARGETS+=("${target#/}")
done

tar -czf "$TMP_ARCHIVE" -C / "${RELATIVE_TARGETS[@]}"
chmod 600 "$TMP_ARCHIVE"
mv -f "$TMP_ARCHIVE" "$ARCHIVE"
(
  cd "$BACKUP_DIR"
  sha256sum "$(basename "$ARCHIVE")" > "$(basename "$ARCHIVE").sha256"
)
chmod 600 "$ARCHIVE" "$ARCHIVE.sha256"

echo "$(date -Is): Backup created at $ARCHIVE"
echo "Verify with: bash $STACK_DIR/scripts/verify-backup.sh $ARCHIVE"

# Configure an encrypted rclone crypt remote before enabling offsite copy.
# rclone copy "$ARCHIVE" "$ARCHIVE.sha256" remote:vpn-backups/

find "$BACKUP_DIR" -name "vpn-backup-*.tar.gz" -mtime +14 -delete
find "$BACKUP_DIR" -name "vpn-backup-*.tar.gz.sha256" -mtime +14 -delete

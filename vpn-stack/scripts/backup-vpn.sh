#!/bin/bash
#
# backup-vpn.sh
# Backs up wg-easy data, Netmaker data, and stack config files into a
# single dated tarball. Optionally syncs offsite via rclone.
#
# Schedule nightly via cron, e.g.:
#   0 2 * * * /path/to/backup-vpn.sh >> /var/log/backup-vpn.log 2>&1

set -euo pipefail

STACK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKUP_DIR="/backups"
DATE=$(date +%F)
ARCHIVE="$BACKUP_DIR/vpn-backup-$DATE.tar.gz"
NETMAKER_DATA="/root/netmaker-data"   # adjust to wherever nm-quick.sh placed it

mkdir -p "$BACKUP_DIR"

TARGETS=(
    "$STACK_DIR/data/wg-easy"
    "$STACK_DIR/docker-compose.yml"
    "$STACK_DIR/Caddyfile"
    "$STACK_DIR/monitoring/prometheus.yml"
)

if [ -d "$NETMAKER_DATA" ]; then
    TARGETS+=("$NETMAKER_DATA")
fi

tar -czf "$ARCHIVE" "${TARGETS[@]}"

echo "$(date): Backup created at $ARCHIVE"

# Optional offsite sync - requires rclone configured with a remote named 'remote'
# Uncomment to enable:
# rclone copy "$ARCHIVE" remote:vpn-backups/

# Keep only the last 14 days of local backups
find "$BACKUP_DIR" -name "vpn-backup-*.tar.gz" -mtime +14 -delete

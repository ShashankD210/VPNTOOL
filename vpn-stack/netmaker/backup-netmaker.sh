#!/usr/bin/env bash
# Quiesced, volume-aware backup for a Netmaker Compose installation.
set -euo pipefail
umask 077

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NETMAKER_DIR="${NETMAKER_INSTALL_DIR:-/opt/netmaker}"
BACKUP_DIR="${BACKUP_DIR:-/backups/netmaker}"
DATE="$(date -u +%F)"
ARCHIVE="$BACKUP_DIR/netmaker-backup-$DATE.tar.gz"
TMP_ARCHIVE="$BACKUP_DIR/.netmaker-backup-$DATE.tar.gz.tmp.$$"
STAGING=""

if [[ ! -f "$NETMAKER_DIR/docker-compose.yml" || ! -f "$NETMAKER_DIR/netmaker.env" ]]; then
  echo "Netmaker installation not found at $NETMAKER_DIR." >&2
  exit 1
fi

mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"
exec 9>"$BACKUP_DIR/.netmaker-backup.lock"
if ! flock -n 9; then
  echo "Another Netmaker backup is already running." >&2
  exit 1
fi

cd "$NETMAKER_DIR"
COMPOSE_JSON="$(docker compose config --format json)"
mapfile -t VOLUMES < <(printf '%s' "$COMPOSE_JSON" | jq -r --arg project "$(basename "$NETMAKER_DIR")" '. as $root | ($root.name // $project) as $p | (.volumes // {}) | to_entries[] | (.value.name // ($p + "_" + .key))')
if [[ ${#VOLUMES[@]} -eq 0 ]]; then
  echo "No named volumes found in the Netmaker Compose configuration." >&2
  exit 1
fi

mapfile -t RUNNING_SERVICES < <(docker compose ps --services --filter status=running)
STOPPED=0
restart_services() {
  if [[ "$STOPPED" -eq 1 && ${#RUNNING_SERVICES[@]} -gt 0 ]]; then
    docker compose start "${RUNNING_SERVICES[@]}" || echo "WARNING: could not restart all previously running Netmaker services." >&2
  fi
}
cleanup() {
  restart_services
  [[ -z "$STAGING" ]] || rm -rf "$STAGING"
  rm -f "$TMP_ARCHIVE"
}
trap cleanup EXIT

STAGING="$(mktemp -d "$BACKUP_DIR/.netmaker-stage.XXXXXX")"
mkdir -p "$STAGING/volumes"

# Stop writers so SQLite/MQTT and monitoring volumes are captured consistently.
docker compose stop
STOPPED=1

tar -czf "$STAGING/config.tar.gz" -C "$(dirname "$NETMAKER_DIR")" "$(basename "$NETMAKER_DIR")"
printf '%s\n' "Netmaker volume snapshot $(date -Is)" > "$STAGING/manifest.txt"
for volume in "${VOLUMES[@]}"; do
  if [[ ! "$volume" =~ ^[A-Za-z0-9][A-Za-z0-9_.-]*$ ]]; then
    echo "Unexpected Docker volume name: $volume" >&2
    exit 1
  fi
  docker run --rm --network none --read-only --cap-drop ALL --security-opt no-new-privileges:true \
    -v "$volume:/source:ro" -v "$STAGING/volumes:/backup" busybox:1.37.0 \
    sh -c 'tar -czf "/backup/$1.tar.gz" -C /source .' sh "$volume"
  printf 'volume=%s\n' "$volume" >> "$STAGING/manifest.txt"
done

tar -czf "$TMP_ARCHIVE" -C "$STAGING" .
chmod 600 "$TMP_ARCHIVE"
mv -f "$TMP_ARCHIVE" "$ARCHIVE"
(
  cd "$BACKUP_DIR"
  sha256sum "$(basename "$ARCHIVE")" > "$(basename "$ARCHIVE").sha256"
)
chmod 600 "$ARCHIVE" "$ARCHIVE.sha256"

echo "Netmaker backup created and checksummed: $ARCHIVE"
echo "Restore with: CONFIRM_RESTORE=YES bash $SCRIPT_DIR/restore-netmaker.sh $ARCHIVE"
echo "Encrypt and copy the archive and checksum off-host."
find "$BACKUP_DIR" -name "netmaker-backup-*.tar.gz" -mtime +30 -delete
find "$BACKUP_DIR" -name "netmaker-backup-*.tar.gz.sha256" -mtime +30 -delete

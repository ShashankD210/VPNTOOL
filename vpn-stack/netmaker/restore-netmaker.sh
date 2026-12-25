#!/usr/bin/env bash
# Restore Netmaker config and named volumes from a verified quiesced backup.
set -euo pipefail
umask 077

if [[ $# -ne 1 || ! -f "$1" ]]; then
  echo "Usage: CONFIRM_RESTORE=YES $0 /path/to/netmaker-backup-YYYY-MM-DD.tar.gz" >&2
  exit 2
fi
if [[ "${CONFIRM_RESTORE:-}" != "YES" ]]; then
  echo "Restore is destructive. Run a fresh backup, then set CONFIRM_RESTORE=YES." >&2
  exit 1
fi

NETMAKER_DIR="${NETMAKER_INSTALL_DIR:-/opt/netmaker}"
SNAPSHOT="$(realpath "$1")"
SNAPSHOT_DIR="$(dirname "$SNAPSHOT")"
SNAPSHOT_NAME="$(basename "$SNAPSHOT")"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
STAGING="$(mktemp -d)"
OLD_CONFIG="$NETMAKER_DIR.pre-restore.$STAMP"
trap 'rm -rf "$STAGING"' EXIT

if [[ ! -f "$SNAPSHOT.sha256" ]]; then
  echo "Checksum sidecar is missing: $SNAPSHOT.sha256" >&2
  exit 1
fi
(cd "$SNAPSHOT_DIR" && sha256sum --check "$SNAPSHOT_NAME.sha256")

LISTING="$(tar -tzf "$SNAPSHOT")"
if printf '%s\n' "$LISTING" | grep -Eq '(^/|(^|/)\.\.(/|$))'; then
  echo "Archive contains an unsafe absolute or parent-traversal path." >&2
  exit 1
fi
tar -xzf "$SNAPSHOT" -C "$STAGING"
if [[ ! -f "$STAGING/config.tar.gz" || ! -d "$STAGING/volumes" ]]; then
  echo "Backup is missing config or volume snapshots." >&2
  exit 1
fi

# Validate nested config archive and ensure every declared named volume has a snapshot.
CONFIG_LISTING="$(tar -tzf "$STAGING/config.tar.gz")"
if printf '%s\n' "$CONFIG_LISTING" | grep -Eq '(^/|(^|/)\.\.(/|$))'; then
  echo "Config archive contains an unsafe path." >&2
  exit 1
fi
mkdir -p "$STAGING/config"
tar -xzf "$STAGING/config.tar.gz" -C "$STAGING/config"
RESTORE_CONFIG_DIR="$STAGING/config/$(basename "$NETMAKER_DIR")"
if [[ ! -f "$RESTORE_CONFIG_DIR/docker-compose.yml" || ! -f "$RESTORE_CONFIG_DIR/netmaker.env" ]]; then
  echo "Config archive does not contain docker-compose.yml and netmaker.env." >&2
  exit 1
fi
mapfile -t EXPECTED_VOLUMES < <(cd "$RESTORE_CONFIG_DIR" && docker compose config --format json | jq -r --arg project "$(basename "$NETMAKER_DIR")" '. as $root | ($root.name // $project) as $p | (.volumes // {}) | to_entries[] | (.value.name // ($p + "_" + .key))')
for volume in "${EXPECTED_VOLUMES[@]}"; do
  if [[ ! -f "$STAGING/volumes/$volume.tar.gz" ]]; then
    echo "Backup is missing named volume snapshot: $volume" >&2
    exit 1
  fi
done

for volume_archive in "$STAGING"/volumes/*.tar.gz; do
  [[ -f "$volume_archive" ]] || continue
  volume="$(basename "$volume_archive" .tar.gz)"
  if [[ ! "$volume" =~ ^[A-Za-z0-9][A-Za-z0-9_.-]*$ ]]; then
    echo "Unexpected Docker volume name in backup: $volume" >&2
    exit 1
  fi
  if tar -tzf "$volume_archive" | grep -Eq '(^/|(^|/)\.\.(/|$))'; then
    echo "Volume archive contains an unsafe path: $volume" >&2
    exit 1
  fi
done

# Preserve current config for manual rollback; volumes are replaced below.
if [[ -f "$NETMAKER_DIR/docker-compose.yml" ]]; then
  (cd "$NETMAKER_DIR" && docker compose down)
fi
if [[ -d "$NETMAKER_DIR" ]]; then
  mv "$NETMAKER_DIR" "$OLD_CONFIG"
fi
mkdir -p "$(dirname "$NETMAKER_DIR")"
cp -a "$RESTORE_CONFIG_DIR" "$NETMAKER_DIR"

for volume_archive in "$STAGING"/volumes/*.tar.gz; do
  [[ -f "$volume_archive" ]] || continue
  volume="$(basename "$volume_archive" .tar.gz)"
  docker volume create "$volume" >/dev/null
  docker run --rm --network none -v "$volume:/target" -v "$STAGING/volumes:/backup:ro" busybox:1.37.0 \
    sh -c 'find /target -mindepth 1 -maxdepth 1 -exec rm -rf {} +; tar -xzf "/backup/$1.tar.gz" -C /target' sh "$volume"
done

cd "$NETMAKER_DIR"
docker compose config --quiet
docker compose up -d
echo "Netmaker restore started. Verify dashboard, API, broker, node handshakes and ACLs."
echo "Previous configuration was preserved at $OLD_CONFIG. Keep it until restore acceptance."

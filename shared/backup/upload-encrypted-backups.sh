#!/usr/bin/env bash
# Upload verified VPN or intake backups to an explicitly configured rclone crypt remote.
set -euo pipefail
umask 077

if [[ $# -ne 2 || ! -d "$1" || "$2" != *:* ]]; then
  echo "Usage: $0 /path/to/backup-directory crypt-remote:path" >&2
  exit 2
fi

BACKUP_DIR="$(cd "$1" && pwd)"
REMOTE="$2"
REMOTE_NAME="${REMOTE%%:*}"
REMOTE_PATH="${REMOTE#*:}"
if [[ -z "$REMOTE_NAME" || "$REMOTE_NAME" == "$REMOTE" ]]; then
  echo "Remote must use rclone remote:path syntax." >&2
  exit 2
fi
if ! command -v rclone >/dev/null 2>&1; then
  echo "rclone is required but was not found." >&2
  exit 1
fi
if ! rclone config show "$REMOTE_NAME" 2>/dev/null | grep -Eq '^[[:space:]]*type[[:space:]]*=[[:space:]]*crypt[[:space:]]*$'; then
  echo "Refusing upload: rclone remote '$REMOTE_NAME' is not configured as type=crypt." >&2
  exit 1
fi

shopt -s nullglob
archives=("$BACKUP_DIR"/*.tar.gz "$BACKUP_DIR"/*.sqlite)
if (( ${#archives[@]} == 0 )); then
  echo "No .tar.gz or .sqlite backup archives found in $BACKUP_DIR." >&2
  exit 1
fi

uploaded=0
for archive in "${archives[@]}"; do
  name="$(basename "$archive")"
  sidecar="$archive.sha256"
  if [[ ! -s "$sidecar" ]]; then
    echo "Missing checksum sidecar for $name; refusing upload." >&2
    exit 1
  fi
  (cd "$BACKUP_DIR" && sha256sum --check "$(basename "$sidecar")")
  expected="$(sha256sum "$archive" | awk '{print $1}')"
  rclone copyto "$archive" "$REMOTE/$name"
  rclone copyto "$sidecar" "$REMOTE/$name.sha256"
  actual="$(rclone cat "$REMOTE/$name" | sha256sum | awk '{print $1}')"
  if [[ "$actual" != "$expected" ]]; then
    echo "Remote verification failed for $name." >&2
    exit 1
  fi
  uploaded=$((uploaded + 1))
  echo "Encrypted off-site backup verified: $name"
done
echo "Uploaded and verified $uploaded backup archive(s) to the configured crypt remote."

#!/usr/bin/env bash
# SQLite-consistent backup of the intake database using SQLite's online backup API.
set -euo pipefail
umask 077

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKUP_DIR="${BACKUP_DIR:-/backups/intake-tool}"
DATE="$(date -u +%F)"
NAME="intake-db-$DATE.sqlite"
TMP="$APP_DIR/data/.intake-db-backup.sqlite.tmp"
mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"

cleanup() {
  rm -f "$TMP"
}
trap cleanup EXIT

cd "$APP_DIR"
docker compose exec -T intake-app python -c 'import sqlite3; source=sqlite3.connect("/data/submissions.db"); target=sqlite3.connect("/data/.intake-db-backup.sqlite.tmp"); source.backup(target); target.close(); source.close()'
test -s "$TMP"
install -m 600 "$TMP" "$BACKUP_DIR/$NAME"
(
  cd "$BACKUP_DIR"
  sha256sum "$NAME" > "$NAME.sha256"
)
chmod 600 "$BACKUP_DIR/$NAME.sha256"
echo "Database snapshot created: $BACKUP_DIR/$NAME"
echo "Encrypt and copy this file and its checksum off-host."
find "$BACKUP_DIR" -name "intake-db-*.sqlite" -mtime +30 -delete
find "$BACKUP_DIR" -name "intake-db-*.sqlite.sha256" -mtime +30 -delete

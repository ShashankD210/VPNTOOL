#!/usr/bin/env bash
# SQLite-consistent backup of the intake database using SQLite's online backup API.
set -euo pipefail
umask 077

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKUP_DIR="${BACKUP_DIR:-/backups/intake-tool}"
DATE="$(date -u +%F)"
NAME="intake-db-$DATE.sqlite"
TMP_DB="$APP_DIR/data/.intake-db-backup.sqlite.tmp"
TMP_ARCHIVE="$BACKUP_DIR/.$NAME.tmp.$$"

mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"
exec 9>"$BACKUP_DIR/.intake-backup.lock"
if ! flock -n 9; then
  echo "Another intake database backup is already running." >&2
  exit 1
fi
cleanup() {
  rm -f "$TMP_DB" "$TMP_ARCHIVE" "$TMP_ARCHIVE.sha256"
}
trap cleanup EXIT

cd "$APP_DIR"
docker compose exec -T intake-app python -c 'import sqlite3; source=sqlite3.connect("/data/submissions.db"); target=sqlite3.connect("/data/.intake-db-backup.sqlite.tmp"); source.backup(target); target.close(); source.close()'
test -s "$TMP_DB"
python3 - "$TMP_DB" <<'PY'
import sqlite3
import sys
db = sqlite3.connect(sys.argv[1])
try:
    result = db.execute("PRAGMA integrity_check").fetchone()[0]
    if result != "ok":
        raise SystemExit(f"SQLite integrity check failed: {result}")
finally:
    db.close()
PY

install -m 600 "$TMP_DB" "$TMP_ARCHIVE"
mv -f "$TMP_ARCHIVE" "$BACKUP_DIR/$NAME"
(
  cd "$BACKUP_DIR"
  sha256sum "$NAME" > "$NAME.sha256"
)
chmod 600 "$BACKUP_DIR/$NAME" "$BACKUP_DIR/$NAME.sha256"
echo "Database snapshot created and verified: $BACKUP_DIR/$NAME"
echo "Encrypt and copy this file and its checksum off-host."
find "$BACKUP_DIR" -name "intake-db-*.sqlite" -mtime +30 -delete
find "$BACKUP_DIR" -name "intake-db-*.sqlite.sha256" -mtime +30 -delete

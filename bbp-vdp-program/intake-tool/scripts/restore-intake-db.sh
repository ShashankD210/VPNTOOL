#!/usr/bin/env bash
# Restore a verified SQLite snapshot. This stops the app and preserves its current DB.
set -euo pipefail
umask 077

if [[ $# -ne 1 || ! -f "$1" ]]; then
  echo "Usage: $0 /path/to/intake-db-YYYY-MM-DD.sqlite" >&2
  exit 2
fi

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SNAPSHOT="$(realpath "$1")"
SNAPSHOT_DIR="$(dirname "$SNAPSHOT")"
SNAPSHOT_NAME="$(basename "$SNAPSHOT")"
DATA_DIR="$APP_DIR/data"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
STAGED="$DATA_DIR/.submissions.db.restore.$STAMP"

if [[ ! -f "$SNAPSHOT.sha256" ]]; then
  echo "Checksum sidecar is missing: $SNAPSHOT.sha256" >&2
  exit 1
fi
(cd "$SNAPSHOT_DIR" && sha256sum --check "$SNAPSHOT_NAME.sha256")

python3 - "$SNAPSHOT" <<'PY'
import sqlite3
import sys
db = sqlite3.connect(f"file:{sys.argv[1]}?mode=ro", uri=True)
try:
    if db.execute("PRAGMA integrity_check").fetchone()[0] != "ok":
        raise SystemExit("Snapshot failed SQLite integrity_check")
    names = {row[0] for row in db.execute("SELECT name FROM sqlite_master WHERE type='table'")}
    if "submissions" not in names or "activity_log" not in names:
        raise SystemExit("Snapshot is missing expected intake tables")
finally:
    db.close()
PY

mkdir -p "$DATA_DIR"
chmod 700 "$DATA_DIR"
cd "$APP_DIR"
docker compose stop intake-app
if [[ -f "$DATA_DIR/submissions.db" ]]; then
  cp -p "$DATA_DIR/submissions.db" "$DATA_DIR/submissions.db.pre-restore.$STAMP"
fi
install -m 600 "$SNAPSHOT" "$STAGED"
mv -f "$STAGED" "$DATA_DIR/submissions.db"
rm -f "$DATA_DIR/submissions.db-wal" "$DATA_DIR/submissions.db-shm"
docker compose up -d intake-app
echo "Restore staged. Verify the app, records, and logs before removing the pre-restore copy."

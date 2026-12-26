#!/usr/bin/env bash
# Synthetic recovery test for the intake SQLite restore script.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

APP_DIR="$TMP_DIR/intake-tool"
BIN_DIR="$TMP_DIR/bin"
SNAPSHOT_DIR="$TMP_DIR/snapshots"
mkdir -p "$APP_DIR/scripts" "$APP_DIR/data" "$BIN_DIR" "$SNAPSHOT_DIR"
cp "$SCRIPT_DIR/restore-intake-db.sh" "$APP_DIR/scripts/restore-intake-db.sh"

cat > "$BIN_DIR/docker" <<'DOCKER'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$FAKE_DOCKER_LOG"
case "$*" in
  "compose stop intake-app"|"compose up -d intake-app") exit 0 ;;
  *) echo "Unexpected docker invocation: $*" >&2; exit 90 ;;
esac
DOCKER
chmod 0755 "$BIN_DIR/docker"
export PATH="$BIN_DIR:$PATH"
export FAKE_DOCKER_LOG="$TMP_DIR/docker.log"
: > "$FAKE_DOCKER_LOG"

create_db() {
  local path="$1"
  local marker="$2"
  python3 - "$path" "$marker" <<'PY'
import sqlite3
import sys
db = sqlite3.connect(sys.argv[1])
db.execute("CREATE TABLE submissions (id INTEGER PRIMARY KEY, marker TEXT)")
db.execute("CREATE TABLE activity_log (id INTEGER PRIMARY KEY, marker TEXT)")
db.execute("INSERT INTO submissions(marker) VALUES (?)", (sys.argv[2],))
db.execute("INSERT INTO activity_log(marker) VALUES (?)", (sys.argv[2],))
db.commit()
db.close()
PY
}

read_marker() {
  python3 - "$1" <<'PY'
import sqlite3
import sys
db = sqlite3.connect(sys.argv[1])
try:
    print(db.execute("SELECT marker FROM submissions LIMIT 1").fetchone()[0])
finally:
    db.close()
PY
}

create_db "$APP_DIR/data/submissions.db" "pre-restore"
SNAPSHOT="$SNAPSHOT_DIR/intake-db-2026-12-26.sqlite"
create_db "$SNAPSHOT" "restored"
(cd "$SNAPSHOT_DIR" && sha256sum "$(basename "$SNAPSHOT")" > "$(basename "$SNAPSHOT").sha256")

bash "$APP_DIR/scripts/restore-intake-db.sh" "$SNAPSHOT"
test "$(read_marker "$APP_DIR/data/submissions.db")" = "restored"
test "$(read_marker "$(find "$APP_DIR/data" -name 'submissions.db.pre-restore.*' -type f -print -quit)")" = "pre-restore"
grep -qx "compose stop intake-app" "$FAKE_DOCKER_LOG"
grep -qx "compose up -d intake-app" "$FAKE_DOCKER_LOG"

# A checksum mismatch must fail before stopping the running application.
: > "$FAKE_DOCKER_LOG"
printf 'tamper' >> "$SNAPSHOT"
if bash "$APP_DIR/scripts/restore-intake-db.sh" "$SNAPSHOT" >/dev/null 2>&1; then
  echo "Restore unexpectedly accepted a checksum mismatch." >&2
  exit 1
fi
test ! -s "$FAKE_DOCKER_LOG"

# A valid checksum is not enough: the expected application tables are required.
BAD_SCHEMA="$SNAPSHOT_DIR/intake-db-bad-schema.sqlite"
python3 - "$BAD_SCHEMA" <<'PY'
import sqlite3
import sys
db = sqlite3.connect(sys.argv[1])
db.execute("CREATE TABLE unrelated (id INTEGER PRIMARY KEY)")
db.commit()
db.close()
PY
(cd "$SNAPSHOT_DIR" && sha256sum "$(basename "$BAD_SCHEMA")" > "$(basename "$BAD_SCHEMA").sha256")
if bash "$APP_DIR/scripts/restore-intake-db.sh" "$BAD_SCHEMA" >/dev/null 2>&1; then
  echo "Restore unexpectedly accepted a snapshot missing required tables." >&2
  exit 1
fi
test ! -s "$FAKE_DOCKER_LOG"

echo "Synthetic intake restore, pre-restore preservation, checksum, and schema validation tests passed."

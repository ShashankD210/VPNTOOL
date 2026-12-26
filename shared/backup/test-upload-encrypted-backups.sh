#!/usr/bin/env bash
# Regression tests for encrypted off-site backup uploads.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
UPLOAD_SCRIPT="$ROOT_DIR/shared/backup/upload-encrypted-backups.sh"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

mkdir -p "$TMP_DIR/bin" "$TMP_DIR/backups" "$TMP_DIR/remote"
cat > "$TMP_DIR/bin/rclone" <<'RCLONE'
#!/usr/bin/env bash
set -euo pipefail
case "$1" in
  config)
    [[ "$2" == show && $# -eq 3 ]]
    if [[ "$3" == plain ]]; then
      printf '[plain]\ntype = s3\n'
    else
      printf '[%s]\ntype = crypt\n' "$3"
    fi
    ;;
  copyto)
    [[ $# -eq 3 ]]
    destination="${3#*:}"
    mkdir -p "$FAKE_REMOTE_DIR/$(dirname "$destination")"
    cp "$2" "$FAKE_REMOTE_DIR/$destination"
    ;;
  cat)
    [[ $# -eq 2 ]]
    cat "$FAKE_REMOTE_DIR/${2#*:}"
    ;;
  *)
    echo "Unexpected fake rclone command: $*" >&2
    exit 90
    ;;
esac
RCLONE
chmod 0755 "$TMP_DIR/bin/rclone"
export PATH="$TMP_DIR/bin:$PATH"
export FAKE_REMOTE_DIR="$TMP_DIR/remote"

printf 'synthetic vpn backup data\n' > "$TMP_DIR/backups/vpn.tar.gz"
(cd "$TMP_DIR/backups" && sha256sum vpn.tar.gz > vpn.tar.gz.sha256)
bash "$UPLOAD_SCRIPT" "$TMP_DIR/backups" secure-vpn:unit-test
cmp "$TMP_DIR/backups/vpn.tar.gz" "$TMP_DIR/remote/unit-test/vpn.tar.gz"
cmp "$TMP_DIR/backups/vpn.tar.gz.sha256" "$TMP_DIR/remote/unit-test/vpn.tar.gz.sha256"

if bash "$UPLOAD_SCRIPT" "$TMP_DIR/backups" plain:unit-test >/dev/null 2>&1; then
  echo "Uploader accepted a plaintext remote." >&2
  exit 1
fi

mkdir -p "$TMP_DIR/bad-checksum"
printf 'synthetic intake snapshot\n' > "$TMP_DIR/bad-checksum/intake.sqlite"
printf '%064d  intake.sqlite\n' 0 > "$TMP_DIR/bad-checksum/intake.sqlite.sha256"
if bash "$UPLOAD_SCRIPT" "$TMP_DIR/bad-checksum" secure-vpn:bad-checksum >/dev/null 2>&1; then
  echo "Uploader accepted a mismatched checksum." >&2
  exit 1
fi
if [[ -e "$TMP_DIR/remote/bad-checksum/intake.sqlite" ]]; then
  echo "Uploader uploaded an archive with a mismatched checksum." >&2
  exit 1
fi

mkdir -p "$TMP_DIR/missing-sidecar"
printf 'archive without sidecar\n' > "$TMP_DIR/missing-sidecar/no-sidecar.tar.gz"
if bash "$UPLOAD_SCRIPT" "$TMP_DIR/missing-sidecar" secure-vpn:missing >/dev/null 2>&1; then
  echo "Uploader accepted an archive without a checksum sidecar." >&2
  exit 1
fi

echo "Encrypted backup uploader regression tests passed."

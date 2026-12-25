#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 || ! -f "$1" ]]; then
  echo "Usage: $0 /path/to/vpn-backup-YYYY-MM-DD.tar.gz" >&2
  exit 2
fi

archive="$(realpath "$1")"
archive_dir="$(dirname "$archive")"
archive_name="$(basename "$archive")"
checksum="$archive.sha256"

if [[ ! -f "$checksum" ]]; then
  echo "Checksum sidecar is missing: $checksum" >&2
  exit 1
fi
if ! (cd "$archive_dir" && sha256sum --check --status "$archive_name.sha256"); then
  echo "Backup checksum verification failed." >&2
  exit 1
fi

listing="$(tar -tzf "$archive")"
if printf '%s\n' "$listing" | grep -Eq '(^/|(^|/)\.\.(/|$))'; then
  echo "Archive contains an unsafe absolute or parent-traversal path." >&2
  exit 1
fi
if ! printf '%s\n' "$listing" | grep -Eq '(^|/)vpn-stack/docker-compose.yml$'; then
  echo "Archive does not contain vpn-stack/docker-compose.yml." >&2
  exit 1
fi
if ! printf '%s\n' "$listing" | grep -Eq '(^|/)vpn-stack/data/(wg-easy|wg-easy-v15)(/|$)'; then
  echo "Archive does not contain a wg-easy data directory." >&2
  exit 1
fi
if ! printf '%s\n' "$listing" | grep -Eq '(^|/)vpn-stack/Caddyfile$'; then
  echo "Archive does not contain vpn-stack/Caddyfile." >&2
  exit 1
fi

echo "Checksum and archive structure verified: $archive"
echo "This does not prove a live WireGuard restore; complete RESTORE-DRILL.md."

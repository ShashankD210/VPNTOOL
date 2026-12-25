#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 || ! -f "$1" ]]; then
  echo "Usage: $0 /path/to/vpn-backup-YYYY-MM-DD.tar.gz" >&2
  exit 2
fi

archive="$(realpath "$1")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

tar -tzf "$archive" >/dev/null
tar -xzf "$archive" -C "$tmp"

if ! find "$tmp" -type d \( -name wg-easy -o -name wg-easy-v15 \) -print -quit | grep -q .; then
  echo "Archive does not contain a wg-easy data directory" >&2
  exit 1
fi

if ! find "$tmp" -type f -name docker-compose.yml -print -quit | grep -q .; then
  echo "Archive does not contain docker-compose.yml" >&2
  exit 1
fi

echo "Archive structure verified: $archive"
echo "This check does not prove a live WireGuard restore; perform RESTORE-DRILL.md."

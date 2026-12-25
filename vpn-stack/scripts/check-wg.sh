#!/usr/bin/env bash
# Monitor WireGuard peer handshakes inside the wg-easy container.
# Configure WG_ALERT_EMAIL and use only for peers expected to remain online;
# roaming/mobile clients naturally have long idle periods.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STACK_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
INTERFACE="${WG_INTERFACE:-wg0}"
THRESHOLD_SECONDS="${WG_HANDSHAKE_THRESHOLD_SECONDS:-300}"
ALERT_EMAIL="${WG_ALERT_EMAIL:-}"

if [[ -z "$ALERT_EMAIL" || "$ALERT_EMAIL" == "you@email.com" ]]; then
  echo "Set WG_ALERT_EMAIL to a real alert recipient." >&2
  exit 2
fi
if ! command -v docker >/dev/null 2>&1 || ! command -v mail >/dev/null 2>&1; then
  echo "This check requires Docker Compose and a configured mail command." >&2
  exit 1
fi
if ! docker compose -f "$STACK_DIR/docker-compose.yml" ps --services --filter status=running | grep -qx "wg-easy"; then
  echo "wg-easy service is not running." >&2
  exit 1
fi

NOW="$(date +%s)"
docker compose -f "$STACK_DIR/docker-compose.yml" exec -T wg-easy awg show "$INTERFACE" latest-handshakes |
while read -r PUBKEY LAST_HANDSHAKE; do
  [[ "$PUBKEY" =~ ^[A-Za-z0-9+/=]+$ ]] || continue
  [[ "$LAST_HANDSHAKE" =~ ^[0-9]+$ ]] || continue

  if [[ "$LAST_HANDSHAKE" -eq 0 ]]; then
    MSG="WireGuard peer $PUBKEY on $INTERFACE has never handshaked."
  else
    DIFF=$((NOW - LAST_HANDSHAKE))
    if [[ "$DIFF" -le "$THRESHOLD_SECONDS" ]]; then
      continue
    fi
    MSG="WireGuard peer $PUBKEY on $INTERFACE has not handshaked in $((DIFF / 60)) minutes."
  fi

  echo "$(date -Is): $MSG"
  printf '%s\n' "$MSG" | mail -s "VPN alert: peer handshake stale" "$ALERT_EMAIL" || true
done

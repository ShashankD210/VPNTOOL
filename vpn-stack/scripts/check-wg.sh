#!/bin/bash
#
# check-wg.sh
# Watchdog for WireGuard peer handshakes. Alerts via email if a peer
# hasn't handshaken in more than the configured threshold.
#
# Requires: wireguard-tools, mailutils (or any `mail` provider)
# Schedule via cron, e.g.:
#   */5 * * * * /path/to/check-wg.sh >> /var/log/check-wg.log 2>&1

set -euo pipefail

INTERFACE="wg0"
THRESHOLD_SECONDS=300   # 5 minutes
ALERT_EMAIL="you@email.com"

if ! command -v wg &> /dev/null; then
    echo "wg command not found. Is wireguard-tools installed?"
    exit 1
fi

NOW=$(date +%s)

# Loop over all peers and their latest handshake timestamps
wg show "$INTERFACE" latest-handshakes | while read -r PUBKEY LAST_HANDSHAKE; do
    if [ "$LAST_HANDSHAKE" -eq 0 ]; then
        echo "$(date): Peer $PUBKEY has never handshaked."
        continue
    fi

    DIFF=$((NOW - LAST_HANDSHAKE))
    if [ "$DIFF" -gt "$THRESHOLD_SECONDS" ]; then
        MSG="WireGuard peer $PUBKEY on $INTERFACE has not handshaked in $((DIFF / 60)) minutes."
        echo "$(date): $MSG"
        echo "$MSG" | mail -s "VPN Alert: Peer Down" "$ALERT_EMAIL" || true
    fi
done

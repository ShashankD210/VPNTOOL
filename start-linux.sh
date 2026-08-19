#!/usr/bin/env bash
#
# VPNTOOL launcher for Linux
# Starts the self-hosted VPN stack and/or the BBP/VDP intake tool via Docker Compose.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=============================================="
echo " VPNTOOL launcher (Linux)"
echo "=============================================="

# --- Prerequisite check ---
if ! command -v docker >/dev/null 2>&1; then
    echo "ERROR: docker is not installed."
    echo "Install it, e.g.:"
    echo "  sudo apt-get update && sudo apt-get install -y docker.io docker-compose-plugin"
    echo "  sudo systemctl enable --now docker"
    echo "Then re-run this script (you may need to log out/in or: sudo usermod -aG docker \$USER)."
    exit 1
fi

if ! docker compose version >/dev/null 2>&1; then
    echo "ERROR: docker compose (v2) plugin is not available."
    echo "Install it: sudo apt-get install -y docker-compose-plugin"
    exit 1
fi

if ! docker info >/dev/null 2>&1; then
    echo "ERROR: docker daemon is not running. Start it with: sudo systemctl start docker"
    exit 1
fi

# --- Choose what to start ---
echo
echo "Which stack do you want to start?"
echo "  1) VPN stack        (vpn-stack/)"
echo "  2) BBP/VDP intake   (bbp-vdp-program/intake-tool/)"
echo "  3) Both"
read -r -p "Enter choice [3]: " CHOICE
CHOICE="${CHOICE:-3}"

start_vpn() {
    echo ">>> Starting VPN stack..."
    ( cd vpn-stack && docker compose up -d )
}

start_bbp() {
    echo ">>> Starting BBP/VDP intake tool..."
    ( cd bbp-vdp-program/intake-tool && docker compose up -d )
}

case "$CHOICE" in
    1) start_vpn ;;
    2) start_bbp ;;
    3) start_vpn; start_bbp ;;
    *) echo "Invalid choice: $CHOICE"; exit 1 ;;
esac

echo
echo "Done. Verify with 'docker compose ps' inside each stack directory."

#!/bin/bash
#
# install-netmaker.sh
# Thin wrapper around Netmaker's official quickstart installer.
# Run this on a SEPARATE server (or subdomain) from your wg-easy stack.
#
# Prompts you'll be asked by the underlying script:
#   - Domain name (e.g. netmaker.yourdomain.com) - must have DNS A record set
#   - Email address (for Let's Encrypt)
#   - Community (free) vs Pro dashboard

set -euo pipefail

echo "Downloading official Netmaker quickstart script..."
wget -O /tmp/nm-quick.sh https://raw.githubusercontent.com/gravitl/netmaker/master/scripts/nm-quick.sh
chmod +x /tmp/nm-quick.sh

echo "Running installer (requires sudo)..."
sudo /tmp/nm-quick.sh

cat <<'EOF'

Next steps:
1. Visit https://dashboard.<your-netmaker-domain> and log in with the
   generated admin credentials (printed above by the installer).
2. Create a network (e.g. "main-mesh") with a subnet like 10.10.0.0/16.
3. Generate a join token under Networks -> [network] -> Access Keys.
4. On each node you want in the mesh, run:
     curl -sfL https://raw.githubusercontent.com/gravitl/netmaker/master/scripts/netclient-install.sh | sudo bash
     sudo netclient join -t <join_token>
5. Verify with: sudo wg show

See netmaker/README.md in this repo for ACL and egress gateway notes.
EOF

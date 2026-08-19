# Netmaker Reference Notes

Netmaker runs as its own server/stack (via `install-netmaker.sh`), separate
from the wg-easy stack in the repo root. Use it if you need full mesh
networking across multiple sites rather than a single star-topology VPN.

## Egress Gateways
Lets a mesh node relay traffic to an external subnet (e.g. an office LAN).

1. Dashboard -> Nodes -> select the node physically inside the target LAN
2. Click "Create Egress Gateway"
3. Enter the external range, e.g. `192.168.1.0/24`
4. Netmaker configures iptables NAT/forwarding automatically and propagates
   routes to the rest of the mesh - no manual AllowedIPs editing needed.

You can have multiple egress gateways, each exposing a different subnet.

## Access Control Lists (ACLs)
By default every node can reach every other node. Restrict this under:

  Networks -> [network] -> Access Control

Use tags/groups instead of toggling node-by-node once you have more than
~5 nodes - the matrix view gets unwieldy fast.

Example policy: clients can reach servers, but not each other.

|            | Server A | Server B | Client 1 | Client 2 |
|------------|----------|----------|----------|----------|
| Server A   | -        | yes      | yes      | yes      |
| Server B   | yes      | -        | yes      | yes      |
| Client 1   | yes      | yes      | -        | no       |
| Client 2   | yes      | yes      | no       | -        |

## Verifying changes
On any node:

```bash
sudo netclient list   # current peer connections for that node
sudo wg show          # live WireGuard peer/handshake status
```

## Gotchas
- If a client is blocked from a node via ACL, it also loses any egress
  route that node provides. Test after every ACL change.
- Key rotation: re-keying a node just requires a `netclient` re-join,
  no need to manually reconfigure every peer.

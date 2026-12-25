# Safe migration to wg-easy v15

The legacy `weejewel/wg-easy` container is not upgraded in place. wg-easy v15 is a rewrite and requires an exported `wg0.json` backup plus a fresh setup. The Compose file deliberately mounts a new `data/wg-easy-v15` directory so the old `data/wg-easy` data remains untouched for rollback.

Official migration guide: https://wg-easy.github.io/wg-easy/v15.4/advanced/migrate/from-14-to-15/

## Before changing production

1. Schedule a maintenance window and notify VPN users.
2. Confirm that the published v15 image manifest supports the host architecture. The upstream v15 migration guide explicitly excludes ARMv6 and ARMv7; do not attempt this migration on those architectures without a separately validated replacement.
3. In the existing wg-easy UI, download the built-in backup (`wg0.json`). Also copy the entire `vpn-stack/data/wg-easy` directory to encrypted offline storage.
4. Back up the current Compose file, Caddyfile, environment file, and any custom firewall / WireGuard settings. Record the old image tag and environment values.
5. Verify the archive and ensure the JSON backup is readable. Never commit either backup to Git.

## Cutover

1. Stop the old stack cleanly:
   ```sh
   cd vpn-stack
   docker compose down
   ```
   Do not delete `data/wg-easy`.
2. Pull and start the reviewed v15 image:
   ```sh
   docker compose pull caddy node-exporter prometheus grafana
   docker compose build wg-easy
   docker compose up -d
   docker compose logs -f wg-easy
   ```
3. Open the VPN management UI through the HTTPS Caddy hostname. Create the first administrator account. When asked whether an existing configuration is available, choose **Yes** and upload the saved `wg0.json`.
4. Complete the wizard and confirm the server endpoint, UDP port, DNS, client address pool, and allowed IPs match the old deployment. v15 moved most former environment settings into the Admin Panel; review each setting rather than assuming the old variables carried over.
5. Enable the wg-easy account's built-in two-factor authentication after initial sign-in. Store recovery codes securely and test recovery before ending the maintenance window.
6. Test a representative client on each supported OS. Confirm handshake, DNS resolution, intended routes, access to internal services, and that disabled/revoked clients remain disabled.
7. Confirm Grafana access over the configured VPN client subnet and verify Prometheus scrapes Node Exporter.
8. Keep the old directory and offline archive until the migration has been accepted and a second backup has been verified.

## Rollback

1. Stop the v15 stack with `docker compose down`.
2. Restore the saved pre-migration Compose file and Caddyfile, then restore the original `.env`.
3. Start the old image against the untouched `./data/wg-easy` directory (never point the old image at `./data/wg-easy-v15`).
4. Verify existing client handshakes. If the v15 import altered client state outside the old directory, use the offline copy of the old data directory.

Do not run both versions against the same data directory. Do not delete the old data until rollback is no longer required.

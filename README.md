# VPNTOOL

This repository bundles two independent, self-hostable projects:

1. **[`vpn-stack/`](vpn-stack/)** — WireGuard VPN infrastructure using wg-easy v15, HTTPS management, monitoring, and backup / restore runbooks.
2. **[`bbp-vdp-program/`](bbp-vdp-program/)** — policy documents and a self-hostable intake/triage tool for a Vulnerability Disclosure Program (VDP) and/or Bug Bounty Program (BBP).

Each sub-project has its own Compose stack and is intended to be deployed on a separate server or subdomain.

## Quick start

Before launch, copy each sub-project's `.env.example` to `.env` in that directory and replace placeholders. Never commit populated `.env` files. Configure real hostnames in each Caddyfile and point DNS at the relevant server.

The launcher scripts start the selected stack(s), but do not replace the pre-deployment migration, identity, backup, and recovery checks below.

## VPN stack

The VPN stack pins reviewed image versions (wg-easy 15.5.0, Caddy 2.11.9 rebuilt with Go 1.27.5 and patched Go modules, Prometheus 3.17.0, Node Exporter 1.13.1 rebuilt with Go 1.27.5 and golang.org/x/net 0.64.0, Grafana 13.4.1). Caddy, wg-easy, and Node Exporter are locally rebuilt from pinned upstream source versions; Node Exporter receives patched Go and x/net dependencies. Dependabot tracks their build bases and all other image tags. Do not use floating `latest` tags.

### Upgrade from legacy wg-easy

The old `weejewel/wg-easy` data format is not upgraded in place. Follow [vpn-stack/MIGRATION-V15.md](vpn-stack/MIGRATION-V15.md) to export `wg0.json`, preserve the old data directory, import into v15, and test client connectivity. The new Compose file uses a separate `data/wg-easy-v15` directory.

### Deploy

1. Copy `vpn-stack/.env.example` to `vpn-stack/.env`, set a unique Grafana admin password, and set `GRAFANA_VPN_CIDR` to the actual WireGuard client subnet configured in wg-easy (default `10.8.0.0/24`).
2. Set the VPN and Grafana hostnames in `vpn-stack/Caddyfile`.
3. Prepare the Caddy bind-mount directories for its unprivileged UID: `sudo install -d -o 1000 -g 1000 vpn-stack/data/caddy_data vpn-stack/data/caddy_config`. For existing directories, run `sudo chown -R 1000:1000` on those two paths after stopping Caddy.
4. Open UDP 51820 and TCP 80/443 on the host firewall. Do not expose the wg-easy UI port 51821, Prometheus 9090, Node Exporter 9100, or Grafana 3000 directly.
5. Complete the wg-easy v15 setup wizard through the HTTPS VPN hostname.
6. Grafana access is restricted by Caddy to `GRAFANA_VPN_CIDR`; verify access from an allowed VPN client and confirm a non-VPN client receives HTTP 403.
7. Grafana is restricted to the VPN subnet and its OIDC configuration uses strict group-to-role mapping. Follow [vpn-stack/IDENTITY-MFA.md](vpn-stack/IDENTITY-MFA.md) to enable IdP MFA and wg-easy account 2FA.
8. Run `docker compose config`, then `docker compose up -d --build` and review container logs. The wg-easy image is built locally from upstream v15.5.0 with updated Alpine packages and a rebuilt, pinned AmneziaWG Go helper. The optional `vpn-stack/scripts/check-wg.sh` watchdog now queries peers inside the wg-easy container; configure `WG_ALERT_EMAIL` and use it only for peers expected to remain online.

### Backups and restore

Schedule `vpn-stack/scripts/backup-vpn.sh` nightly and `bbp-vdp-program/intake-tool/scripts/backup-intake-db.sh` according to your recovery-point objective. The VPN archive includes WireGuard, Caddy certificate/configuration, Prometheus, and Grafana state when those data directories exist; it deliberately excludes deployment `.env` files, so retain secrets in a separate encrypted secret store. Store backups encrypted off-host; archives contain VPN private keys and service credentials. Run `bash vpn-stack/scripts/verify-backup.sh` on each archive and perform an isolated-host restore rehearsal using [vpn-stack/RESTORE-DRILL.md](vpn-stack/RESTORE-DRILL.md) at least quarterly. Archive verification alone is not a successful live restore test. For encrypted off-host copies of VPN and intake backups, configure an rclone `crypt` remote and follow [shared/backup/README.md](shared/backup/README.md); the uploader verifies each local checksum and reads uploaded content back for integrity verification. Before treating the backups as recoverable, configure provider-side versioning/immutability, separate upload and restore identities, independently escrow the encryption keys, and complete the documented quarterly recovery test. See [ops/BACKUP-OPERATIONS.md](ops/BACKUP-OPERATIONS.md) for the acceptance checklist, GitHub required-check names, key escrow, retention policy, unprivileged uploader migration, and alert delivery setup.

## BBP / VDP intake tool

The Flask application provides a public vulnerability submission form and a password-protected triage dashboard.

1. Copy `bbp-vdp-program/intake-tool/.env.example` to `.env` in that directory.
2. Generate a random `SECRET_KEY` and a Werkzeug password hash for `ADMIN_PASSWORD_HASH`; quote the hash in single quotes in `.env`.
3. Set the real hostname in `bbp-vdp-program/intake-tool/Caddyfile`.
4. Prepare Caddy storage for UID 1000 and the Flask data directory for UID 10001:
   ```sh
   sudo install -d -o 1000 -g 1000 bbp-vdp-program/intake-tool/caddy_data bbp-vdp-program/intake-tool/caddy_config
   ```
5. Prepare the host data directory for the unprivileged container user:
   ```sh
   mkdir -p bbp-vdp-program/intake-tool/data
   sudo chown -R 10001:10001 bbp-vdp-program/intake-tool/data
   ```
6. Start with `docker compose up -d --build`. Redis is isolated on an internal data network and provides shared rate-limit storage. The app container has a read-only root filesystem and explicit resource limits.
7. Keep the admin dashboard behind the VPN or an identity-aware proxy. Optional OIDC administrator login is documented in [IDENTITY-MFA.md](bbp-vdp-program/intake-tool/IDENTITY-MFA.md); when enabled, local password login is disabled and the IdP must enforce MFA.
8. Schedule `bash scripts/backup-intake-db.sh` and test `bash scripts/restore-intake-db.sh [snapshot]` using an encrypted SQLite snapshot in a staging instance.

## Optional Netmaker mesh

The optional Netmaker installer and security/backup runbooks are under [`vpn-stack/netmaker/`](vpn-stack/netmaker/). Netmaker runs as a separate stack/host from wg-easy. The wrapper pins its upstream installer, uses `/opt/netmaker` for persistent state, and the dedicated backup scripts include Docker named volumes. See [Netmaker security guidance](vpn-stack/netmaker/SECURITY.md) before enabling OAuth, enrolling nodes, or opening firewall ports.

## CI and dependency maintenance

GitHub Actions runs Flask security/application tests, validates both Compose configurations, checks recovery-script syntax, audits Python dependencies, scans source with CodeQL, and scans pinned container images and the repository for secrets. The container scan also builds the intake image from the pinned Python base. Dependabot proposes weekly Docker, pip, and GitHub Actions updates. Review and test updates before deployment; automated scans do not replace runtime testing or an operational restore drill.

## Production gate

Do not declare production-ready until the v15 migration has been completed on the target host, Grafana access has been verified from allowed and denied networks, MFA is enforced by the selected IdP for every administrative surface, provider retention and key escrow are tested, alert delivery is confirmed, and an isolated VPN/intake restore drill has passed. GitHub branch rules must require the security-and-tests and container-security jobs before merge. See `SECURITY.md`, [ops/BACKUP-OPERATIONS.md](ops/BACKUP-OPERATIONS.md), and the runbooks under `vpn-stack/`.

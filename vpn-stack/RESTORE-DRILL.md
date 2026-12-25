# VPN backup and restore drill

A successful archive creation is not proof of recoverability. Perform this drill on an isolated replacement host at least quarterly and before major wg-easy upgrades.

## Create a protected backup

```sh
cd vpn-stack
sudo ./scripts/backup-vpn.sh
sudo bash ./scripts/verify-backup.sh /backups/vpn-backup-YYYY-MM-DD.tar.gz
```

The archive contains the old and v15 wg-easy data directories when present, stack configuration, and monitoring configuration. Keep the archive encrypted at rest and copy it off-host. The archive may contain VPN private keys; restrict access accordingly. Keep `.env` and the UI-exported `wg0.json` in a separate encrypted secret backup.

## Restore rehearsal

1. Provision a disposable host with a compatible Linux kernel, Docker Compose, and firewall rules.
2. Retrieve the encrypted backup and decrypt it only on the protected host.
3. Verify the archive using `verify-backup.sh`, then extract it into a temporary directory first.
4. Restore the relevant data directory and reviewed configuration. Restore `.env` from the separate secret backup; never retrieve secrets from Git.
5. Start the stack and inspect logs. For v15, if rebuilding from an exported configuration, use the setup wizard to import `wg0.json` as described in [MIGRATION-V15.md](MIGRATION-V15.md).
6. Verify an existing client handshake, DNS, routed networks, revoked-client behavior, Grafana authentication/access restrictions, and Prometheus targets.
7. Record the recovery time, data loss window, failures, and corrective actions. Destroy the disposable host and securely remove temporary key material.

The repository CI can validate the backup script syntax and archive verifier logic, but cannot prove a live WireGuard restore. Mark the production drill complete only after the isolated-host checks above succeed.

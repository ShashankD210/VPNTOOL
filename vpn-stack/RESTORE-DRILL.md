# VPN backup and restore drill

A successful archive creation is not proof of recoverability. Perform this drill on an isolated replacement host at least quarterly and before major wg-easy upgrades.

## Create and verify a protected backup

```sh
cd vpn-stack
sudo bash ./scripts/backup-vpn.sh
sudo bash ./scripts/verify-backup.sh /backups/vpn-backup-YYYY-MM-DD.tar.gz
```

The backup script locks against concurrent runs, writes a temporary archive, atomically publishes it, and creates a SHA-256 sidecar. The verifier checks the checksum and archive paths without extracting untrusted archive entries. Archives contain VPN private keys; keep them encrypted at rest and off-host. Keep `.env` and the UI-exported `wg0.json` in a separate encrypted secret backup.

## Restore rehearsal

1. Provision a disposable host with a compatible Linux kernel, Docker Compose, and firewall rules.
2. Retrieve the encrypted backup and decrypt it only on the protected host.
3. Run the verifier. Extract the archive into a protected staging directory only after checksum validation.
4. Restore the relevant data directory and reviewed configuration. Restore `.env` from the separate secret backup; never retrieve secrets from Git.
5. Build the local hardened wg-easy image, then start the stack and inspect logs: `docker compose build wg-easy && docker compose up -d`. For v15, if rebuilding from an exported configuration, use the setup wizard to import `wg0.json` as described in [MIGRATION-V15.md](MIGRATION-V15.md).
6. Verify an existing client handshake, DNS, routed networks, revoked-client behavior, Grafana authentication/access restrictions, and Prometheus targets.
7. Record recovery time, data-loss window, failures, and corrective actions. Destroy the disposable host and securely remove temporary key material.

## Intake database

The intake SQLite database contains vulnerability reports and potentially sensitive researcher information. Schedule `bbp-vdp-program/intake-tool/scripts/backup-intake-db.sh` independently. It uses SQLite's online backup API to obtain a consistent snapshot while the application is running. Encrypt the resulting database and copy it off-host. To restore, run `bash scripts/restore-intake-db.sh /path/to/intake-db-YYYY-MM-DD.sqlite` from the intake-tool directory; it verifies the checksum and SQLite integrity, stops the app, preserves the current database, installs the snapshot, and restarts the app. Test a restore into a separate staging instance before relying on the backup.

The repository CI can validate scripts and application tests, but cannot prove a live VPN or database restore. Mark a production recovery drill complete only after the isolated-host checks above succeed.

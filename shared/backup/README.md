# Encrypted off-site backup uploads

`upload-encrypted-backups.sh` uploads VPN `.tar.gz` archives and intake `.sqlite` snapshots to an rclone `crypt` remote. It refuses non-crypt remotes, requires a matching local SHA-256 sidecar, and reads each uploaded archive back through rclone to verify its plaintext digest.

## Configure

1. Install rclone on the backup host using the official installation instructions.
2. Configure a remote with `rclone config` and choose `crypt` as its type. Point that crypt remote at a separate storage remote (for example, an S3-compatible bucket or a second server).
3. Store the crypt password and salt in the host's protected rclone configuration or secret-management system. Do not commit rclone.conf, remote credentials, encryption passwords, or `.env` files.
4. Restrict the underlying storage credentials to the backup prefix and avoid granting delete permissions if the provider supports prefix-scoped policies.
5. Run a dry operational test with synthetic data before scheduling uploads.

## Run

```sh
bash shared/backup/upload-encrypted-backups.sh vpn-stack/backups secure-vpn:path/to/vpn
bash shared/backup/upload-encrypted-backups.sh bbp-vdp-program/intake-tool/backups secure-vpn:path/to/intake
```

Use the actual local backup directories configured by each backup job. The commands above are examples; they do not create those directories or schedule jobs.

## Scheduling and recovery

Schedule the script after each local backup completes, using a dedicated unprivileged service account and a protected rclone configuration. Alert on non-zero exit status. Retain remote versions according to the recovery policy and enable provider-side object versioning/immutability where available. Test recovery by downloading through the crypt remote, running the existing checksum/SQLite integrity checks, and performing the documented isolated restore drill.

The script uses `rclone copyto` and `rclone cat`; it does not delete remote objects. It verifies transfer integrity, not provider durability, credential recovery, or a full application restore.

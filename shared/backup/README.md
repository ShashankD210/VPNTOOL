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

## Example systemd scheduling

The repository includes separate example service/timer pairs under `ops/systemd/` for the VPN host and intake host. They run the local backup first, then invoke the encrypted uploader as `ExecStartPost`; a failed local backup therefore does not proceed to upload. The timers use persistent daily schedules with randomized delays. Both backup services also use `OnFailure=` to start a shared alert-handler unit when the backup or encrypted upload fails. The handler always writes a clear error to the system journal and optionally invokes a host-installed notification adapter.

Install only the pair appropriate to each independent host, remove the `.example` suffix, and review the commands before enabling them. Configure the matching root-owned environment file with restrictive permissions (`chmod 600`):

VPN host, `/etc/vpntool/vpn-backup.env`:
```sh
VPNTOOL_ROOT=/opt/vpntool
BACKUP_DIR=/backups
RCLONE_REMOTE=secure-vpn:path/to/vpn
RCLONE_CONFIG=/etc/vpntool/rclone.conf
```

Intake host, `/etc/vpntool/intake-backup.env`:
```sh
VPNTOOL_ROOT=/opt/vpntool
BACKUP_DIR=/backups/intake-tool
RCLONE_REMOTE=secure-vpn:path/to/intake
RCLONE_CONFIG=/etc/vpntool/rclone.conf
```

Adjust `VPNTOOL_ROOT`, backup directories, remote names, and times to the actual host layout and recovery objectives. The examples run as root because the intake backup calls Docker Compose and both jobs may need privileged bind-mount access; membership in the Docker group is effectively root-equivalent. Keep the rclone config root-owned and readable only by root. The service units also enable read-only home access, private devices, kernel/control-group protections, and restrictions on realtime scheduling, SUID/SGID changes, and process personality. These are defense-in-depth controls, not a substitute for reducing root privileges. Keep the deployed repository and every parent directory in the `VPNTOOL_ROOT` path owned by root (or another trusted deployment identity) and not writable by the service's untrusted users: the units execute scripts from that tree with root privileges. If a dedicated backup identity and narrowly scoped Docker/volume access are available, adapt the units to that identity rather than granting broad privileges.

Install the service and timer files into `/etc/systemd/system/`, then run `systemctl daemon-reload`, enable the appropriate timer, and verify it with `systemctl list-timers`. Test immediately with `systemctl start vpn-backup.service` or `systemctl start intake-backup.service`, then inspect `journalctl -u <service> --since today`. Install `backup-alert@.service.example` as `/etc/systemd/system/backup-alert@.service` alongside the backup service/timer pair. The handler logs the failed unit with `logger` and, if you install a root-owned executable at `/usr/local/sbin/vpntool-backup-alert`, invokes it with the failed unit name as its sole argument. Implement that adapter for your chosen mail, webhook, or incident-management provider; keep provider credentials in a root-readable secret file and never commit them. The optional adapter's failure is deliberately non-fatal so it cannot hide the original backup failure. Verify notifications end-to-end after installation. A successful timer invocation is not a substitute for a periodic restore drill.

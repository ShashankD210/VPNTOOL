# Backup operations hardening and acceptance checklist

This runbook turns the remaining backup recommendations into explicit operator tasks. Repository changes and CI tests do not configure a production host, cloud account, or GitHub repository settings.

## 1. Require security checks before merging

The repository has two CI workflows and the expected required-check job names are:

- `security-and-tests / intake-tests`
- `security-and-tests / compose-validation`
- `security-and-tests / filesystem-scan`
- `container-security / build-and-scan`

In GitHub, open **Settings → Rules → Rulesets**, edit the active ruleset applying to `main`, and add a required-status-check rule for all four job names above. Require pull requests before merging, require the branch to be up to date before merging if the team accepts the additional CI cost, and disallow force pushes/deletion. Keep the existing deletion and non-fast-forward protections. Test with a draft PR and confirm a merge is blocked while any required check is pending or failing.

The currently readable repository ruleset `DGTS` protects against branch deletion and non-fast-forward updates only; it does not currently list required status checks. The GitHub integration used for this change has read-only ruleset access and cannot add those requirements. Do not treat this item as complete until a repository administrator verifies the settings in the GitHub UI.

## 2. Independent encryption-key escrow

The rclone crypt password and salt are the keys to the encrypted backup content. Losing them makes the off-site copies unusable; storing them only on the backup host makes host loss a single-point failure.

- Keep the rclone crypt password and salt in an approved enterprise password manager/secrets vault or sealed offline recovery kit that is independent of both the backup host and backup storage account.
- Escrow the minimum rclone remote configuration metadata needed to reconstruct the crypt remote, plus recovery instructions for the underlying storage account. Never escrow the host's entire credential set if a narrower recovery set is possible.
- Require two-person approval for emergency retrieval where supported. Name a primary and alternate recovery custodian and review access quarterly.
- Keep the underlying storage credentials separate from the crypt keys. Use a distinct read/restore identity for recovery and do not give the upload identity permission to read escrow.
- Perform a witnessed retrieval test at least quarterly. A recovery operator who did not configure the backup host must retrieve the keys and decrypt a test object. Record the result without recording the secret values.
- Rotate keys only with a planned re-encryption/migration process. Retain access to prior keys for as long as any retained object depends on them.

Never commit secrets, screenshots of secrets, real rclone configuration, or populated environment files to this repository or CI logs.

## 3. Object lock, versioning, and retention

Configure these controls in the actual cloud/object-storage account; the repository cannot set provider-side policies.

- Enable bucket/container versioning before the first production upload.
- Where supported, enable object lock/immutability with a retention mode and duration approved for the data classification and legal requirements. Prefer governance controls only if an independently controlled security role can prevent routine bypass; consider compliance mode only after understanding its irreversible retention behavior.
- Scope the upload identity to the required backup prefix and write operations. Deny deletion, lifecycle changes, retention bypass, and bucket-policy changes to that identity.
- Create a separate read-only restore identity. Keep storage-admin and break-glass credentials outside the backup host.
- Apply lifecycle rules that preserve enough daily/weekly/monthly restore points to meet the approved RPO/RTO while also deleting sensitive vulnerability-report data when retention expires. Do not retain intake submissions indefinitely by default.
- Test that an ordinary uploader cannot delete or shorten retention on a locked object, and that a restore operator can retrieve an older object version.
- Document provider, bucket/container, prefix, versioning state, immutability mode, retention duration, lifecycle rule, and last verification date in the organization's controlled asset inventory (not in a public repository).

## 4. Quarterly isolated restore drill

Run this at least once per calendar quarter, after storage-policy changes, and before major VPN upgrades. Use a disposable isolated host/account with no route to production networks.

1. Select one recent and one older backup version from off-site storage. Retrieve them using the dedicated restore identity.
2. Retrieve crypt keys through the independent escrow process, not from the original backup host.
3. Verify the archive checksum and archive structure. For intake snapshots, run SQLite integrity checks.
4. Restore VPN state to the disposable host. Verify service startup, a test client handshake, DNS/routing, revoked-client behavior, Grafana access policy, and Prometheus targets. Do not connect test clients to production peers.
5. Restore the intake database into an isolated staging instance. Verify representative synthetic/test records, admin access, and application health; do not expose real researcher data to an unapproved environment.
6. Measure RTO from restore authorization to service validation. Measure RPO from the latest recoverable backup timestamp to the incident cut-off. Compare both with approved objectives.
7. Record operator, witness, backup object/version, key-escrow retrieval result, checksum/integrity result, measured RTO/RPO, validation outcomes, issues, and action owners.
8. Securely destroy the disposable host and temporary plaintext/key material. Track corrective actions to closure and repeat failed steps.

Use `vpn-stack/RESTORE-DRILL.md` for the VPN/intake restore commands. CI synthetic tests are not a substitute for this live, isolated operational drill.

## 5. Dedicated unprivileged backup identity

The current example systemd units run as root because they invoke Docker Compose and read/write host bind mounts. Adding the account to the `docker` group is not a meaningful privilege reduction: Docker socket access is effectively root-equivalent.

Preferred migration plan:

1. Create a dedicated locked service account (for example, `vpntool-backup`) with no interactive shell and no unrelated group memberships.
2. Keep application snapshot/export operations in a narrowly scoped privileged helper only where required. Do not grant the account unrestricted sudo, Docker socket access, or write access to the deployment tree.
3. Have the privileged helper create root-owned, mode-0600 local snapshots in a staging directory and atomically hand off completed files to a dedicated backup-owned spool directory. Ensure filenames and paths are validated and symlinks are not followed.
4. Run the rclone uploader as `vpntool-backup`, with read-only access to the completed spool, its own root-managed rclone config/secret injection, and write-only access to the remote backup prefix. The uploader must not be able to modify source application data or deployment scripts.
5. Keep restore credentials and key escrow unavailable to the upload account. Use a separate operator-controlled restore workflow.
6. Test ownership, permissions, service restart behavior, and failure handling before disabling the current root service. Review systemd sandboxing with the actual Docker, mount, and filesystem requirements.

Do not switch the current units to a non-root user until the required access has been tested on the target host; doing so blindly would cause incomplete backups or encourage unsafe broad permissions. The current service units remain root-run examples and should be treated as a documented residual risk until this migration is completed.

## 6. Real alert delivery

The example alert handler always writes to the system journal. A provider-neutral HTTPS webhook adapter is included at `ops/backup-alert/send-backup-alert.py`. Install it as `/usr/local/sbin/vpntool-backup-alert`, configure `/etc/vpntool/backup-alert.env` with a protected webhook URL, and install the updated systemd unit. The webhook receiver must authenticate the request, accept a small JSON event, and avoid returning sensitive data.

Test with a controlled failure of a non-production backup unit and confirm the notification arrives at the monitored destination. Confirm the event identifies the failed unit and directs responders to the host journal, without containing backup paths, report contents, credentials, or encryption keys. Also test a missing/invalid endpoint and confirm the original backup failure remains visible in the journal. Assign an alert owner and alternate and periodically test delivery.

## Completion record

Track each control in the organization's operational register with an owner, evidence link, last-tested date, next due date, and exception/expiry date. Repository documentation alone is not evidence that provider or host controls have been deployed.

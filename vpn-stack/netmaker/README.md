# Netmaker deployment and operations

Netmaker is a separate, optional mesh-VPN server. Run it on a dedicated host or dedicated public IP/subdomain, separate from the wg-easy stack. Do not run both Caddy stacks on the same host ports unless you deliberately consolidate their reverse-proxy configuration.

## Install

Run the repository wrapper as root (it will request sudo if needed):

```sh
sudo bash vpn-stack/netmaker/install-netmaker.sh -c
```

Use `-p` for the licensed Pro edition, `-m` for the Pro monitoring stack, and `-s` for a server-only install that skips local netclient/mesh enrollment. The wrapper stores the upstream installer and all Netmaker configuration under `/opt/netmaker`, not `/tmp`. Note: the upstream Pro monitoring option currently downloads Grafana dashboards and Prometheus configuration from unversioned `downloads.netmaker.io` URLs. Review and archive those assets before using `-m`; for a strict immutable-assets deployment, install without `-m` and add monitoring only after separately reviewing/versioning those files.

The wrapper pins the official upstream installer to release `v1.8.5` commit `33388992fa752bb52addff9eaeb6b9b846c191a9` and changes the installer's secondary configuration downloads to the same immutable commit. It applies pinned Mosquitto, Prometheus and Grafana image tags after installation. It also builds the repository's hardened Caddy image from the signed Caddy `v2.11.9` source commit with Go `1.27.5`, `golang.org/x/net v0.64.0`, and `klauspost/compress v1.20.2`, then configures the Netmaker Caddy service to use that local image as UID/GID `1000:1000` with only `NET_BIND_SERVICE` added. If your generated Netmaker Compose file uses bind mounts for Caddy's `/data` or `/config`, make those host directories writable by UID/GID `1000:1000`; Docker named volumes inherit the image's writable directory permissions when first created. The wrapper pulls the remaining services and validates the final Compose stack.

If the pinned Netmaker server/UI image tags are not yet available in the registry, the final Compose pull will fail rather than silently using a floating `latest` image. Do not bypass that failure with `latest`; wait for the matching release images or deliberately select a fully reviewed release pair.

## First-login hardening

The wrapper:
- disables persistent display of client/enrollment keys (`DISPLAY_KEYS=off`);
- replaces wildcard CORS with the exact dashboard origin when the domain is available;
- changes wildcard OAuth email signup to a fail-closed placeholder.

Before enabling OAuth/SSO, edit `/opt/netmaker/netmaker.env` and replace `ALLOWED_EMAIL_DOMAINS=REPLACE_WITH_YOUR_ORG_DOMAIN` with your exact email domain(s). Do not use `*` in production.

Enable MFA for every Netmaker administrator. Create least-privilege roles and ACLs before enrolling untrusted devices. The reference notes in [README.md](README.md) explain that the default mesh allows node-to-node connectivity until access controls are configured.

## Netclient on additional Linux nodes

Prefer the official signed package repository instead of piping a moving `master` install script into a root shell. For Debian/Ubuntu:

```sh
curl -fsSL https://apt.netmaker.org/gpg.key | sudo gpg --dearmor -o /usr/share/keyrings/netmaker-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/netmaker-keyring.gpg] https://apt.netmaker.org stable main" | sudo tee /etc/apt/sources.list.d/netclient.list
sudo apt update
apt-cache madison netclient
sudo apt install netclient=<reviewed-version-from-apt-cache>
sudo netclient join -t '<enrollment-token>'
```

Verify the package repository signing key against Netmaker's current official documentation before first use. Store enrollment tokens as secrets, use limited-scope/expiry where available, and revoke them after onboarding.

Other operating systems: https://docs.netmaker.io/docs/client-installation

## Backups and restore

Netmaker stores state in Docker named volumes as well as its `/opt/netmaker` configuration directory. A tar of the config directory alone is not a complete backup.

Run these scripts on the Netmaker host:

```sh
sudo bash vpn-stack/netmaker/backup-netmaker.sh
sudo env CONFIRM_RESTORE=YES bash vpn-stack/netmaker/restore-netmaker.sh /backups/netmaker/netmaker-backup-YYYY-MM-DD.tar.gz
```

The backup stops running services briefly to capture a consistent snapshot of named volumes, includes the secret-bearing configuration, and writes a checksum. Keep the archive encrypted and off-host. Restore is destructive: take a fresh backup first, verify the checksum, and rehearse on an isolated replacement host before production. CI validates script syntax and Compose, but it cannot prove an actual host restore or mesh reconnection; record a successful isolated-host drill before production.

See [SECURITY.md](SECURITY.md) for the operational security checklist.

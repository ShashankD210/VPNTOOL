# Netmaker production security checklist

## Installation and updates

- Use the repository wrapper, which pins the official installer/configuration source to a reviewed immutable commit and installs into `/opt/netmaker`.
- Keep `SERVER_IMAGE_TAG` and `UI_IMAGE_TAG` on reviewed version tags. Do not use `latest`, `master`, or `edge` in production.
- Review upstream release notes before upgrading. Back up first and test the upgrade/rollback on a staging server.
- Review the generated Compose file after every installer or upgrade run. The wrapper pins known floating monitoring images, but verify the resulting image list and run the Trivy scan.

## Authentication and authorization

- Enable MFA for every Netmaker administrator and verify recovery.
- Replace `ALLOWED_EMAIL_DOMAINS=REPLACE_WITH_YOUR_ORG_DOMAIN` with the exact organization domain(s) before enabling OAuth. Never use `*` in production.
- Keep `CORS_ALLOWED_ORIGIN` limited to the exact dashboard origin(s), not `*`.
- Keep `DISPLAY_KEYS=off`; reveal client keys only when needed and rotate/revoke any key that may have been exposed.
- Use named roles/groups and least-privilege access. Review admin membership regularly.

## Mesh and network access

- Netmaker's default mesh connectivity is permissive. Create and test ACLs before onboarding untrusted devices; explicitly define which clients may reach servers, other clients, and egress networks.
- Restrict enrollment tokens: issue only to intended nodes, set expiry/limits where supported, and revoke after enrollment.
- Keep management/API/dashboard access behind TLS and restrict access with network controls where practical.
- Expose only ports required by the chosen topology and features. Do not open monitoring ports to the public internet. Port 50051 is used by the TCP proxy feature in the upstream stack; allow it only if that feature is configured and needed.
- Review egress gateways and routes as privileged network changes; validate the effective routes and ACL behavior after each change.

## Backups and recovery

- Back up the entire `/opt/netmaker` config directory and every Docker named volume, including SQLite data, DNS config, Caddy state, and MQTT data. The repository backup script snapshots these named volumes while services are stopped.
- Backups contain `netmaker.env`, master keys, credentials, and private network state. Restrict permissions, encrypt at rest, and store off-host.
- Verify checksums and perform quarterly restore rehearsals on a separate host. Record RTO/RPO and confirm API, dashboard, broker, node handshakes, routes, and ACLs.
- Do not assume a successful archive or checksum proves the service can be restored.

## Identity and operations

- Configure audit/event monitoring and alert on unexpected administrator, ACL, enrollment, egress, and key changes.
- Keep server, netclient, Docker, host kernel, and firewall packages patched.
- Document a break-glass account and recovery process; test it without weakening normal MFA.

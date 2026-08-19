# VPNTOOL

This repository bundles two independent, self-hostable projects:

1. **[`vpn-stack/`](vpn-stack/)** — a WireGuard-based VPN infrastructure
   (wg-easy + optional Netmaker mesh), HTTPS-secured management UI,
   monitoring, and backups.
2. **[`bbp-vdp-program/`](bbp-vdp-program/)** — policy documents and a
   self-hostable intake/triage tool for running a Vulnerability Disclosure
   Program (VDP) and/or Bug Bounty Program (BBP).

Each sub-project has its own `docker-compose.yml`, `Caddyfile`, and
supporting files. They are meant to be deployed on separate servers or
subdomains.

## Quick start (launchers)

Platform-specific launcher scripts verify the prerequisites (Docker / Compose
installed and running) and start the chosen stack(s) with `docker compose up -d`:

| OS | Script | Usage |
|----|--------|-------|
| Linux | `start-linux.sh` | `./start-linux.sh` |
| macOS | `start-macos.sh` | `./start-macos.sh` |
| Windows | `start-windows.bat` | run `start-windows.bat` |

Each script prompts for: **1)** VPN stack, **2)** BBP/VDP intake tool, or
**3)** both (default). They print OS-specific install hints if Docker or its
daemon is missing.

> Before launching, fill in the config placeholders in each sub-project's
> `docker-compose.yml` / `Caddyfile` (domains, `WG_HOST`, `PASSWORD`,
> `ADMIN_PASSWORD_HASH`, `SECRET_KEY`) as described in the sections below.

---

# Self-Hosted VPN Stack

WireGuard-based VPN infrastructure: wg-easy (star topology) + optional
Netmaker (full mesh), HTTPS-secured management UI, monitoring, and backups.

## Stack contents

```
vpn-stack/
├── docker-compose.yml       # wg-easy, Caddy, node-exporter, Prometheus, Grafana
├── Caddyfile                # HTTPS reverse proxy config
├── monitoring/
│   └── prometheus.yml
├── scripts/
│   ├── check-wg.sh          # tunnel watchdog / alerting
│   └── backup-vpn.sh        # nightly backup of keys + configs
├── wg-easy/
│   └── client-split-tunnel.conf.example
└── netmaker/
    ├── install-netmaker.sh  # separate mesh-network stack (optional)
    └── README.md            # ACL / egress gateway notes
```

## Setup order

1. **Edit config placeholders**
   - `vpn-stack/docker-compose.yml`: set `WG_HOST` and `PASSWORD`
   - `vpn-stack/Caddyfile`: set your real domain(s), point DNS A records at this server

2. **Open required ports** on your firewall/security group:
   - `51820/udp` - WireGuard
   - `80/tcp`, `443/tcp` - Caddy (HTTP-01 challenge + HTTPS)
   - Do **not** expose `51821` publicly - Caddy proxies to it internally

3. **Launch the core stack**
   ```bash
   cd vpn-stack
   docker compose up -d
   ```

4. **Access the dashboard** at `https://vpn.yourdomain.com`, add clients,
   download configs / scan QR codes.

5. **(Optional) Split-tunnel a client** - see
   `vpn-stack/wg-easy/client-split-tunnel.conf.example`.

6. **(Optional) Add Netmaker** for multi-site mesh networking - see
   `vpn-stack/netmaker/install-netmaker.sh` and `vpn-stack/netmaker/README.md`. Run this on a
   separate server/subdomain from the core stack above.

7. **Enable monitoring** - Grafana is reachable at
   `https://grafana.yourdomain.com` (default login `admin` / `admin`,
   change immediately). Add Prometheus as a data source
   (`http://prometheus:9090`) and import a Node Exporter dashboard
   (e.g. Grafana dashboard ID `1860`).

8. **Enable watchdog + backups** via cron on the host:
   ```bash
   crontab -e
   ```
   ```
   */5 * * * * /path/to/vpn-stack/scripts/check-wg.sh   >> /var/log/check-wg.log 2>&1
   0 2 * * *   /path/to/vpn-stack/scripts/backup-vpn.sh >> /var/log/backup-vpn.log 2>&1
   ```
   Edit `ALERT_EMAIL` in `check-wg.sh` and (optionally) uncomment the
   `rclone` line in `backup-vpn.sh` for offsite backup sync.

## Security checklist
- [ ] Changed `PASSWORD` in `vpn-stack/docker-compose.yml` to a strong value
- [ ] Port `51821` (wg-easy raw UI) is NOT publicly exposed
- [ ] Grafana default password changed
- [ ] Caddyfile IP-allowlist or Basic Auth enabled if extra restriction needed
- [ ] Backup tarball tested via a restore drill on a fresh VPS
- [ ] `check-wg.sh` cron confirmed to actually send alert emails (test it)

## Disaster recovery drill
1. Spin up a fresh VPS
2. Copy this repo + latest backup tarball to it
3. Extract backup into `vpn-stack/data/wg-easy` (and `netmaker-data` if used)
4. `docker compose up -d`
5. Confirm an existing client config reconnects without regeneration

---

# BBP / VDP Program Package

Policy documents and a self-hostable intake/triage tool for running a
Vulnerability Disclosure Program (VDP) and/or Bug Bounty Program (BBP).

## Contents

```
bbp-vdp-program/
├── docs/
│   ├── VDP-POLICY.md                  # public-facing VDP policy + safe harbor
│   ├── BBP-POLICY.md                  # public-facing BBP policy + reward table
│   ├── security.txt                   # RFC 9116 file for /.well-known/
│   ├── TRIAGE-SLA-PROCESS.md          # internal triage workflow + SLAs
│   └── RESEARCHER-COMMS-TEMPLATES.md  # email templates for every triage stage
└── intake-tool/
    ├── docker-compose.yml             # Flask app + Caddy (HTTPS)
    ├── Caddyfile
    └── app/
        ├── app.py                     # Flask app (SQLite-backed)
        ├── requirements.txt
        ├── Dockerfile
        └── templates/                 # public form + admin triage dashboard
```

## 1. Policy documents — what to do with them

1. **Fill in placeholders**: `[Your Company Name]`, `yourdomain.com`,
   asset lists, reward amounts — search for `[` to find every
   placeholder across the docs.
2. **Get legal review** before publishing, especially the Safe Harbor
   section of `VDP-POLICY.md` — this doc grants researchers legal
   assurances and should reflect your actual risk tolerance and
   jurisdiction.
3. **Publish**:
   - `VDP-POLICY.md` / `BBP-POLICY.md` → convert to a page at
     `yourdomain.com/security/vdp-policy` and `/bbp-policy`
   - `security.txt` → host at `https://yourdomain.com/.well-known/security.txt`
     exactly as specified in RFC 9116
4. **Distribute internally**: `TRIAGE-SLA-PROCESS.md` and
   `RESEARCHER-COMMS-TEMPLATES.md` are for your security team, not
   public-facing.

## 2. Intake tool — what it does

A minimal self-hosted Flask app with:
- **Public submission form** at `/` — no login required, researchers
  submit reports and get a ticket reference (`SEC-YYYYMMDD-XXXXXX`)
- **Admin dashboard** at `/admin` — password-protected, shows all
  submissions with state/severity filters and counts
- **Per-submission triage view** — update state, severity, CVSS
  vector, reward amount, and leave internal notes (activity log)

This is intentionally simple — it's meant to be a working starting
point, not a HackerOne/Bugcrowd replacement. If your program scales up
significantly, consider migrating to one of those platforms.

### Setup

1. **Set real credentials** in `bbp-vdp-program/intake-tool/docker-compose.yml`:
   ```bash
   python3 -c "from werkzeug.security import generate_password_hash; print(generate_password_hash('YOUR_REAL_PASSWORD'))"
   ```
   Paste the output into `ADMIN_PASSWORD_HASH`, and set a random
   `SECRET_KEY` (e.g. `openssl rand -hex 32`).

2. **Set your domain** in `bbp-vdp-program/intake-tool/Caddyfile` (`reports.yourdomain.com`) and
   point DNS at your server.

3. **Open ports** `80` and `443` on your firewall.

4. **Launch**:
   ```bash
   cd bbp-vdp-program/intake-tool
   docker compose up -d
   ```

5. Visit `https://reports.yourdomain.com` for the public form, and
   `https://reports.yourdomain.com/admin` to log in and triage.

### Data & backups

All submissions live in `bbp-vdp-program/intake-tool/data/submissions.db` (SQLite).
Back this up the same way described in the VPN stack's
`backup-vpn.sh` pattern — a simple cron job tarring the `data/`
directory nightly to offsite storage is sufficient at small scale.

```bash
tar -czf /backups/bbp-vdp-backup-$(date +%F).tar.gz bbp-vdp-program/intake-tool/data/submissions.db
```

### Security notes for the tool itself
- Change `ADMIN_PASSWORD_HASH` and `SECRET_KEY` before deploying —
  the defaults in the compose file are placeholders only
- The admin dashboard has no rate limiting or MFA built in; if this
  will hold sensitive reports (e.g. unpatched critical vulns), put it
  behind an additional layer such as a VPN, IP allowlist in the
  Caddyfile, or an SSO proxy
- SQLite is fine for low-to-moderate submission volume; if you expect
  high traffic, migrate `app.py` to Postgres

### Policy docs in the running app
The submission form links to the policy markdown that
`intake-tool/docker-compose.yml` mounts from `../docs` into the container at
`/app/static/docs`. The running app therefore serves them at:
- `https://reports.yourdomain.com/static/docs/VDP-POLICY.md`
- `https://reports.yourdomain.com/static/docs/BBP-POLICY.md`
- `https://reports.yourdomain.com/static/docs/security.txt`

## 3. Suggested rollout order

1. Finalize and legal-review `VDP-POLICY.md` first — a VDP with no
   monetary rewards is lower-risk to launch and validates your triage
   process before you add payouts
2. Publish `security.txt` and the VDP policy page
3. Deploy the intake tool, test the full submission → triage →
   resolution flow internally with a dummy report
4. Once your team is comfortable with the SLA process, layer in
   `BBP-POLICY.md` and the reward table
5. Consider a private/invite-only BBP phase before going fully public,
   to validate reward calibration with a smaller researcher pool

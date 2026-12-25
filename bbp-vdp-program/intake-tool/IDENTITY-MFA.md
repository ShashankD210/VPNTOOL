# Identity provider and MFA configuration

This repository supports standards-based OpenID Connect (OIDC) for the Flask intake administrator and optional Grafana sign-in. The identity provider (IdP) must enforce MFA; an OIDC login flow alone is not proof that MFA was performed.

## Flask intake administrator

1. Register a confidential OIDC web application with your IdP.
2. Register this exact redirect URI: `https://reports.yourdomain.com/admin/oidc/callback`.
3. Configure the IdP to issue an ID-token or userinfo `groups` claim containing the administrator group.
4. Require MFA for this application in the IdP policy. Prefer phishing-resistant MFA (passkeys/FIDO2 or hardware security keys), require re-authentication for privileged actions as appropriate, and block legacy/password-only sign-in.
5. Set the following in `bbp-vdp-program/intake-tool/.env`:
   - `OIDC_ENABLED=true`
   - `OIDC_ISSUER_URL`: issuer base URL whose discovery document is at `/.well-known/openid-configuration`
   - `OIDC_CLIENT_ID` and `OIDC_CLIENT_SECRET`
   - `OIDC_ADMIN_GROUP`: exact group value returned in the `groups` claim
6. When OIDC is enabled, the local password login route is disabled. Keep `ADMIN_PASSWORD_HASH` unset or empty. Do not give the IdP application broad group membership.
7. Restart with `docker compose up -d --build`. Test an authorized member, a non-member (must receive 403), an account without MFA (must be denied by the IdP), local logout, and IdP outage behavior before production. The current logout clears the local application session; configure IdP session termination separately if your organization requires global single logout.

The app trusts the IdP's signed OIDC response and group claim. Ensure the IdP is configured to issue the group claim for this client and that the issuer URL is the exact issuer identifier from its discovery document. Do not put the client secret in Git or logs.

## Grafana

1. Register a separate OIDC client for Grafana.
2. Register redirect URI `https://grafana.yourdomain.com/login/generic_oauth`.
3. Enforce MFA in the IdP policy for the Grafana application.
4. Set `GRAFANA_OIDC_ENABLED=true` and the Grafana OIDC values in `vpn-stack/.env`.
5. Keep `GF_AUTH_GENERIC_OAUTH_ALLOW_SIGN_UP=false`; pre-provision matching Grafana accounts and assign least-privilege roles locally. Keep the local Grafana admin account as a controlled break-glass account with a unique password stored offline.
6. Test both allowed and denied users, MFA enforcement, logout, and recovery before disabling any local login method.

Grafana is also restricted by Caddy to the WireGuard client CIDR in `vpn-stack/Caddyfile`. Confirm that CIDR matches the actual wg-easy network. The network restriction remains in place even when OIDC is enabled.

## Identity-provider acceptance checklist

- [ ] MFA policy is mandatory, not optional or user-enrollable only.
- [ ] Administrator group membership is approved and periodically reviewed.
- [ ] Group claim is present and exact; untrusted email-domain matching is not used for authorization.
- [ ] Client secrets are stored only in protected `.env` files or a secret manager.
- [ ] MFA-denied, non-member, expired-session, and IdP-outage cases have been tested.
- [ ] Recovery accounts are controlled, monitored, and stored offline.

Do not claim MFA is active until the IdP policy is configured and the negative tests above pass. Provider-specific values cannot be pre-filled without knowing which IdP/tenant you operate.

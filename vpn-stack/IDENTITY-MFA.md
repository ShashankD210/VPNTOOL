# VPN, Grafana and identity-provider MFA

## wg-easy administrator

wg-easy v15 supports account-level two-factor authentication. After the initial administrator is created during setup, enable 2FA from the account settings, save recovery codes in an encrypted password manager, and test recovery with a separate session. Do this before treating the management UI as production-ready.

Upstream setup guide: https://wg-easy.github.io/wg-easy/edge/guides/setup/

## Grafana OIDC

1. Register a separate confidential OIDC application with your identity provider.
2. Register the redirect URI: `https://grafana.yourdomain.com/login/generic_oauth`.
3. Configure the IdP to issue a `groups` claim in the ID token or UserInfo response.
4. Enforce mandatory MFA for this application at the IdP. Prefer phishing-resistant passkeys/FIDO2 or security keys.
5. Pre-provision Grafana users because automatic sign-up is disabled.
6. Set `GRAFANA_OIDC_ENABLED=true`, client ID/secret and authorization, token, and userinfo URLs in `vpn-stack/.env`.
7. Set `GRAFANA_OIDC_ADMIN_GROUP` to the exact IdP group name allowed Grafana **organization administrator** access. Other authenticated users receive Viewer. Strict role mapping denies access if the group claim is absent or invalid.
8. Restart Grafana and test a group member, a non-member, a user with no group claim, and MFA denial. With OIDC enabled, the Compose configuration disables the local login form and HTTP Basic authentication so these paths cannot bypass IdP MFA. Test break-glass recovery by temporarily re-enabling local authentication only from a trusted console while firewall access is restricted, then restore OIDC-only mode.

The configured group mapping does not grant Grafana server-admin privileges. Keep the local admin account as a unique, monitored break-glass credential stored offline; its web login is intentionally unavailable while OIDC is enabled. Do not set a group as administrator unless membership is tightly controlled and reviewed.

Grafana remains network-restricted by Caddy to the WireGuard client subnet in `vpn-stack/Caddyfile`. Verify that `10.8.0.0/24` matches the actual VPN subnet. This network control is independent of OIDC.

## Operational controls

- Keep client secrets in a permission-restricted `.env` file or a secret manager, never Git.
- Require MFA in the IdP policy; OIDC authentication by itself does not imply MFA.
- Review privileged group membership quarterly and after staff changes.
- Maintain a documented break-glass procedure and test it without disabling MFA for normal users.

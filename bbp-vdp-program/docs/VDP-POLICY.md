# Vulnerability Disclosure Policy (VDP)

**Organization:** [Your Company Name]
**Last updated:** [Date]
**Contact:** security@yourdomain.com

## 1. Our Commitment

We take the security of our systems seriously and value the security
research community. This policy sets out how to report vulnerabilities
to us, what you can expect from us in return, and the boundaries within
which we will not pursue legal action against good-faith researchers.

This is a **Vulnerability Disclosure Program (VDP)** — it does not offer
monetary rewards. See our separate Bug Bounty Program (BBP) policy if
you're looking for paid rewards on in-scope assets.

## 2. Scope

### In scope
- `*.yourdomain.com` (production web applications)
- Mobile apps: [iOS app name] / [Android app name]
- Public APIs at `api.yourdomain.com`

### Out of scope
- Third-party services we don't control (unless the vulnerability is
  clearly in our integration/configuration of them)
- `staging.yourdomain.com`, `dev.yourdomain.com`, and other
  non-production environments
- Physical security, social engineering, or phishing of our employees
- Denial-of-service (DoS/DDoS) testing
- Automated scanning that generates significant traffic without prior
  coordination

### Out-of-scope vulnerability classes
- Missing security headers without a demonstrated exploit
- Self-XSS requiring victim to paste attacker-supplied script into console
- Clickjacking on pages with no sensitive state-changing actions
- Rate limiting / brute-force issues on non-authentication endpoints
- Software version disclosure / banner grabbing
- CSRF on forms with no meaningful security impact (e.g., logout)

## 3. Safe Harbor

We consider security research conducted under this policy to be:
- Authorized in accordance with the Computer Fraud and Abuse Act (CFAA)
  and similar state laws, and we will not initiate or support legal
  action against researchers for accidental, good-faith violations
- Exempt from DMCA anti-circumvention provisions for the purposes of
  this research
- Authorized under any relevant anti-hacking terms in our Terms of
  Service, to the extent necessary for good-faith security research

This safe harbor applies only if you:
- Comply with this policy
- Do not exploit a vulnerability beyond what's needed to confirm it
  (no data exfiltration beyond proof-of-concept, no pivoting into other
  systems, no modifying/deleting data)
- Stop testing and notify us immediately upon discovering any exposure
  of personal data, credentials, or other sensitive information
- Give us reasonable time to remediate before any public disclosure
  (see Section 5)

If legal action is initiated by a third party against you for activity
conducted in compliance with this policy, we will take steps to make it
known that your actions were conducted in compliance with this policy.

## 4. How to Report

Email **security@yourdomain.com** with:
- A clear description of the vulnerability and its potential impact
- Steps to reproduce, including any tools, scripts, or requests used
- Affected URL(s), endpoint(s), or app version(s)
- Your assessment of severity (CVSS vector if you have one)
- Whether you'd like public credit (see Section 6)

Please encrypt sensitive reports using our PGP key (see `security.txt`).

## 5. Disclosure Timeline

- **Acknowledgment:** within 3 business days
- **Initial triage / validity assessment:** within 10 business days
- **Remediation target:** 90 days for critical/high severity, negotiable
  for lower severity issues
- We ask that you **do not publicly disclose** the vulnerability until
  we've had the opportunity to remediate it, or 90 days have passed
  since your report, whichever comes first
- We will keep you updated on remediation progress at reasonable
  intervals

## 6. Recognition

We maintain a public Hall of Fame at `yourdomain.com/security/thanks`
for researchers who submit valid, in-scope reports, with your
permission. This VDP does not pay monetary rewards; see the BBP policy
for paid scope.

## 7. Legal

This policy does not authorize any activity against systems or accounts
you do not own or have explicit permission to test, including other
users' accounts. Testing must never affect the availability or
integrity of production systems for other users.

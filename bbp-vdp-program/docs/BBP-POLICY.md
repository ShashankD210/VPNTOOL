# Bug Bounty Program (BBP) Policy

**Organization:** [Your Company Name]
**Last updated:** [Date]
**Contact:** bugbounty@yourdomain.com
**Platform:** [Self-hosted / HackerOne / Bugcrowd / Intigriti — delete as applicable]

## 1. Overview

This program offers monetary rewards for qualifying, in-scope
vulnerability reports. It builds on our Vulnerability Disclosure Policy
(VDP) — all terms, safe harbor provisions, and reporting rules in
`VDP-POLICY.md` apply here as well, with the addition of the rewards
structure below.

## 2. Scope

### In scope (paid)
| Asset | Notes |
|---|---|
| `*.yourdomain.com` | Production only |
| `api.yourdomain.com` | Public API endpoints |
| [iOS/Android app name] | Latest released version only |
| [Critical internal tool, if applicable] | Contact us first for access |

### Out of scope
Same exclusions as the VDP policy, plus:
- Assets not explicitly listed above
- Findings from automated scanners without manual validation and a
  demonstrated proof-of-concept
- Duplicate reports (first valid report received wins; see Section 5)
- Reports on software known to be end-of-life or explicitly flagged as
  "accepted risk" in our public changelog

## 3. Reward Table

Rewards are based on severity (CVSS v3.1) and exploitability, not
solely the CVSS score. Final amounts are at our discretion, informed by
real-world impact.

| Severity | CVSS Range | Reward Range |
|---|---|---|
| Critical | 9.0 – 10.0 | $3,000 – $10,000 |
| High | 7.0 – 8.9 | $1,000 – $3,000 |
| Medium | 4.0 – 6.9 | $250 – $1,000 |
| Low | 0.1 – 3.9 | $50 – $250 |
| Informational | N/A | Recognition only, no payment |

### Examples by category
| Vulnerability | Typical Severity |
|---|---|
| Remote code execution | Critical |
| SQL injection with data extraction | Critical / High |
| Authentication bypass | High |
| Stored XSS (authenticated) | High / Medium |
| IDOR exposing other users' data | High / Medium |
| Reflected XSS | Medium |
| CSRF with meaningful impact | Medium |
| Open redirect | Low |
| Missing rate limiting (non-auth) | Low / Informational |

### Bonus considerations
- First-to-report on a novel vulnerability class: +10-20%
- Exceptional report quality (clear PoC, remediation suggestion): up to +15%
- Chained exploits demonstrating greater impact: evaluated at the
  severity of the final impact, not the sum of individual parts

## 4. Eligibility

To receive a reward, you must:
- Be the first to report the specific vulnerability (see Section 5)
- Not be a current or former employee, contractor, or vendor with
  privileged access in the last 12 months
- Not be located in a jurisdiction under applicable trade sanctions
- Provide any tax/payment information we're legally required to
  collect for payout
- Comply with all terms in the VDP policy (safe harbor conditions)

## 5. Duplicate Reports

- Rewards go to the first report that provides sufficient detail for
  us to reproduce the issue internally
- If two reports arrive close together, we use internal timestamps, not
  the time you believe you discovered it
- Duplicate reporters may still receive Hall of Fame recognition at our
  discretion, but not a monetary reward

## 6. Payment

- Payments are processed within 30 days of a report being marked
  "Resolved" or "Accepted — Fix Pending" (our discretion, some payments
  issued before fix ships for critical issues)
- Paid via [bank transfer / PayPal / Bugcrowd or HackerOne payout rails]
- You are responsible for any tax obligations in your jurisdiction

## 7. Program Changes

We may modify scope, reward amounts, or eligibility at any time.
Reports submitted before a policy change are evaluated under the policy
in effect at the time of submission.

# Triage & SLA Process (Internal)

This document defines the internal workflow for handling incoming
VDP/BBP submissions from intake through resolution and payout.

## 1. Submission States

| State | Meaning |
|---|---|
| `New` | Just received, not yet reviewed |
| `Triaging` | Security team actively validating |
| `Needs Info` | Waiting on researcher for reproduction details |
| `Accepted` | Confirmed valid, severity assigned |
| `Duplicate` | Matches an existing accepted/known report |
| `Informative` | Valid but out of reward scope / no real impact |
| `Not Applicable` | Not reproducible or not a real vulnerability |
| `Fix In Progress` | Engineering actively remediating |
| `Resolved` | Fix deployed and verified |
| `Paid` | Reward issued (BBP only) |
| `Closed` | Terminal state, archived |

## 2. SLA Targets

| Action | Target |
|---|---|
| Initial acknowledgment to researcher | 3 business days |
| Triage decision (Accepted / Not Applicable / Duplicate) | 10 business days |
| Severity + reward assignment (if Accepted) | 5 business days after triage |
| Critical/High fix deployed | 30-90 days depending on complexity |
| Medium/Low fix deployed | 90-180 days |
| Payout after Accepted (BBP) | 30 days |

Escalate internally if any SLA is at risk of being missed by more than
20% — notify the researcher proactively rather than letting the clock
run out silently.

## 3. Triage Checklist

For every new submission, the triager should:

1. **Confirm scope** — is the asset/vulnerability class in scope per
   the VDP/BBP policy?
2. **Attempt reproduction** — using exactly the steps provided; if it
   doesn't reproduce, request clarification before rejecting
3. **Check for duplicates** — search existing tickets by
   vulnerability type + affected component
4. **Assess severity** — assign a CVSS v3.1 vector and score
5. **Assign owner** — route to the relevant engineering team
6. **Set researcher expectations** — send a status update, even if
   it's "still triaging, thank you for your patience"

## 4. Severity Assignment Guide

Use CVSS v3.1 as a baseline, then apply business context:
- **Increase** severity if: affects authentication, exposes PII/PHI/
  payment data, allows privilege escalation, affects all users vs. one
- **Decrease** severity if: requires physical access, requires
  already-compromised credentials, has negligible real-world impact
  despite a high raw CVSS score

Document the reasoning for any adjustment away from raw CVSS score —
this protects against inconsistent decisions and researcher disputes.

## 5. Communication Cadence

- Acknowledge immediately (automated ok) within minutes
- Human triage response within SLA (Section 2)
- Status updates at least every 2 weeks for open Accepted reports,
  even without engineering movement
- Always close the loop with a resolution message and, for BBP,
  reward amount + payment timeline

## 6. Escalation Paths

| Trigger | Escalate to |
|---|---|
| Active exploitation in the wild | Incident Response / on-call security |
| Researcher threatens public disclosure before SLA | Security lead + Legal |
| Report involves customer PII exposure | Privacy/Legal + IR |
| Disagreement over reward amount | BBP program owner (final say) |
| Suspected researcher policy violation (safe harbor breach) | Security lead + Legal |

## 7. Post-Resolution

- Verify fix in production, not just in code review
- Update internal knowledge base / secure coding guidelines if the
  vulnerability class reveals a systemic gap
- Add researcher to Hall of Fame (with permission)
- Close ticket only after payout confirmed (BBP) or public
  acknowledgment sent (VDP)

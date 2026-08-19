# Researcher Communication Templates

Copy-paste starting points for common triage stages. Adjust tone/detail
as needed — these are meant to save time, not replace judgment.

---

## 1. Acknowledgment (auto-reply or first human response)

Subject: Re: [Report Title] — Received

Hi [Name],

Thanks for your submission. We've received your report and assigned it
reference **[TICKET-ID]**. Our security team will begin triage and aim
to get back to you with an initial assessment within [X] business days,
per our disclosure policy at [link].

Please don't publicly disclose this issue until we've had a chance to
review and, if applicable, remediate it.

Thanks for helping us keep things secure.

[Security Team]

---

## 2. Requesting more information

Subject: Re: [Report Title] — [TICKET-ID] — Need more detail

Hi [Name],

Thanks for the report. We attempted to reproduce this using the steps
provided but weren't able to confirm the issue. Could you help clarify:

- [Specific missing detail, e.g., exact request/response, account
  state, browser/OS version]
- [Any screenshots, HAR file, or script you used]

Happy to hop on a call if that's easier. Appreciate your patience while
we work through this.

[Security Team]

---

## 3. Accepted — severity + reward assigned (BBP)

Subject: Re: [Report Title] — [TICKET-ID] — Accepted

Hi [Name],

Good news — we've confirmed this is a valid, in-scope finding. We've
assessed it as **[Severity]** (CVSS [score]), and based on our reward
table this qualifies for **$[amount]**.

Our engineering team is now working on remediation. We'll update you
when a fix is deployed, and payment will follow within 30 days of
acceptance per our program policy.

Thanks again for the excellent report.

[Security Team]

---

## 4. Informative / out of reward scope

Subject: Re: [Report Title] — [TICKET-ID] — Informative

Hi [Name],

Thanks for taking the time to report this. We've confirmed the
behavior you described, but based on [reasoning — e.g., "requires
physical device access," "no meaningful security impact in our
threat model"], this falls outside our reward scope per [policy
section link].

We've noted it internally and, if you're open to it, would be happy to
add you to our Hall of Fame for the report.

Appreciate you looking into this.

[Security Team]

---

## 5. Duplicate

Subject: Re: [Report Title] — [TICKET-ID] — Duplicate

Hi [Name],

Thanks for the submission. After review, this matches an existing
report we received on [date] (internal ref [TICKET-ID-ORIGINAL]), so
per our duplicate policy we're unable to offer a reward for this one.

We really appreciate the effort — please keep the reports coming.

[Security Team]

---

## 6. Not applicable / not reproducible

Subject: Re: [Report Title] — [TICKET-ID] — Not Applicable

Hi [Name],

Thanks for the report. We spent time trying to reproduce this using
[steps/environment] but weren't able to confirm any security impact.
[Brief reasoning, e.g., "the endpoint requires an already-authenticated
session with the same privilege level, so this doesn't cross a trust
boundary."]

If you have additional detail that changes this assessment, we're glad
to take another look.

[Security Team]

---

## 7. Resolution notice

Subject: Re: [Report Title] — [TICKET-ID] — Resolved

Hi [Name],

Just following up to let you know the fix for this issue has been
deployed and verified in production as of [date]. [If BBP: Payment of
$[amount] has been processed / will be processed by [date].]

Thanks again for your work on this — we've added you to our Hall of
Fame at [link] (let us know if you'd prefer to stay anonymous).

[Security Team]

---

## 8. Requesting embargo / holding off public disclosure

Subject: Re: [Report Title] — [TICKET-ID] — Disclosure timing

Hi [Name],

We understand you're planning to publish details on [date]. We're
still working on a fix and would appreciate [X additional days] before
public disclosure to make sure the fix is fully deployed and verified.

We'll keep you updated on our progress in the meantime, and we're happy
to coordinate a joint disclosure date if that works better for you.

Thanks for working with us on this.

[Security Team]

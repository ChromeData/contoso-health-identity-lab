# ADR 0076: Third-party app permissions (OAuth app governance)

- **Status:** BUILT. `lab/scripts/powershell/app-governance/Get-OAuthGrantReview.ps1` (Pester; its high-risk list is pinned to `app-consent-granted.kql`), `lab/kql/app-consent-new-app-by-user.kql` (harness cases, emulator only). Never run. Builds on ADR 0018 and the existing `Set-ConsentPolicy.ps1` and `app-consent-granted.kql`. Backlog chapter D07.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario. Not a real employer.

## Context

The lab already has three controls for app consent:
- PREVENT: `Set-ConsentPolicy.ps1`: users consent only to verified
  publishers for low-impact scopes; the rest goes to the admin-consent
  request workflow, reviewed by App-Consent-Reviewers.
- DETECT: `app-consent-granted.kql` scores every new grant by permission.
- PLATFORM: `Set-AppGovernancePolicy.ps1`: no secrets on new apps.

Three gaps remain: grants that existed before the policy were never
reviewed; the rule does not use the strongest phishing signal (an app that
arrived in the tenant today); and nobody has shown the admin-consent request
flow end to end.

Microsoft Defender for Cloud Apps app governance (Learn, "Turn on app
governance", updated 2026-12-04): available "to organizations with a valid
Defender for Cloud Apps license"; turned on at Microsoft Defender >
Settings > Cloud Apps > App governance; "wait up to 10 hours"; not in some
billing regions (the US is supported).

## Options considered

1. **Native review script + a sharper rule + app governance if the trial has
   it (chosen).**
2. **App governance only.** Needs the licence and up to 10 hours; the lab
   must not depend on one paid add-on for the basic review.
3. **Microsoft's free "Review permissions" blade only.** Per app, by hand;
   no export, no rule.

## Decision

1. `Get-OAuthGrantReview.ps1` (read-only): every delegated grant and every
   application permission held by non-Microsoft apps, with publisher
   verification, home tenant, last sign-in and an action: Revoke (high-risk
   permission and an unverified foreign publisher, or no sign-in for 90
   days), Review, or Keep. It never revokes; the app owner decides.
2. `app-consent-new-app-by-user.kql`: a USER consent to a service principal
   first added in the last 24 hours. High when any scope is outside the
   consent policy's low-impact list (a policy bypass), else Medium.
3. The admin-consent request flow on camera: a test user asks for
   Mail.Read for a test app, a reviewer denies it in Enterprise apps >
   Admin consent requests, then a second request is approved.
4. App governance: turned on only if the E5 trial includes Defender for
   Cloud Apps. Its built-in policies (for example, new app with high
   privilege) are shown, not tuned.

## Consequences

- **Licences:** the script and the rule need none beyond AuditLogs export;
  the last-sign-in report needs Entra ID P1. App governance needs Defender
  for Cloud Apps. verify on the day: the Microsoft 365 E5 trial lists it
  (Microsoft 365 admin center > Billing > Your products > the trial's apps),
  and the Defender portal shows the App governance toggle.
- **Cost:** $0.
- **Rule limits:** the join between "Add service principal" and "Consent to
  application" is not documented by Microsoft (verify on the first run).
  The rule is not wired into `modules/monitoring` (one entry to add).

## How it is measured

| Measure | Source | Target |
|---|---|---|
| Grants reviewed, by action | the review CSV | fill after running |
| The test consent to a new app raises the rule | Log Analytics / Sentinel | fill after running |
| Admin-consent request denied, then approved, both audited | Audit log | fill after running |

## Amendment 2026-12-05: the consent test uses a verified app, and needs no second tenant (review 2)

The first runbook used a test app registered in a second tenant, or Graph
Explorer. A self-registered app in another tenant has no verified
publisher, so `Set-ConsentPolicy.ps1` sends the user to the admin-consent
request and the new rule (user consent to a first-day app) never fires;
and a second tenant is an account the hospital's lab does not have. Runbook
D07 step 4 now uses a multi-tenant app from a **verified publisher** that
asks only for low-impact sign-in scopes and that this tenant has never
seen (pick it on the day: the consent screen shows the blue verified
badge). The admin-consent request flow (steps 5 to 7) is unchanged.

## Revisit trigger

- The tenant buys Defender for Cloud Apps: move the review into app
  governance policies and keep the script as the offline check.

## Evidence

- `lab/scripts/powershell/app-governance/Get-OAuthGrantReview.ps1`
- `lab/kql/app-consent-new-app-by-user.kql`, `lab/monitoring/kusto-harness/cases/app-consent-new-app-by-user.json`
- Existing: `post-apply/Set-ConsentPolicy.ps1`, `lab/kql/app-consent-granted.kql`, ADR 0018
- Runbook: `demo/walkdown/backlog/D07-third-party-app-permissions.md`

## Sources (read 2026-12-05)

- https://learn.microsoft.com/en-us/defender-cloud-apps/app-governance-get-started

# D07. Third-party app permissions

Backlog · 2 h · cost: $0 · no DC01

## Ticket (open it first)

- **Summary:** D07: review existing app grants, alarm on risky new consent, admin-consent request flow
- **Priority:** Medium
- **Request:** Find every permission third-party apps hold, revoke what is risky and unused, alert on consent to brand-new apps, and show how a user asks for a permission they cannot grant.
- **Done when:** The review CSV exists with an action per grant, one risky grant is revoked, the new rule fires on a test consent, and one admin-consent request is denied and one approved.

## Must already exist

Chapter 14 (NHI governance: `Set-ConsentPolicy.ps1`, App-Consent-Reviewers). Chapter 16 (workspace, AuditLogs). A multi-tenant app from a **verified publisher** that this tenant has never seen and that asks only for sign-in scopes (`openid`, `profile`, `email`, `User.Read`): pick it on the day; its consent screen shows the blue verified badge. No second tenant is needed. A self-registered app is unverified: `Set-ConsentPolicy.ps1` sends the user to the admin-consent request, and the new rule never fires.

## Steps

1. [PC] `Connect-MgGraph -Scopes Application.Read.All,Directory.Read.All,AuditLog.Read.All`. Run `lab/scripts/powershell/app-governance/Get-OAuthGrantReview.ps1`. → "Grants reviewed: N (Keep=.., Review=.., Revoke=..)" and a CSV. **LIVE**
2. [PC] For one "Revoke" row: Enterprise apps > the app > Permissions > review, then revoke (or `Remove-MgOauth2PermissionGrant`). Ticket the app owner. **LIVE**
3. [PC] Load `lab/kql/app-consent-new-app-by-user.kql` as a Log Analytics query (or a Sentinel rule). **LIVE**
4. [PC] As a test user, sign in to the verified app for the first time and accept its sign-in scopes. → Within 15 minutes the query returns a Medium row (a first-day app). **LIVE**
5. [PC] As the test user, use a feature of the same app that asks for a scope users here cannot grant (for example Mail.Read). → "Need admin approval", with a request form. Send it with a reason. If the app has no such feature, use any unverified test app for steps 5 to 7: the request flow does not need a verified publisher. **LIVE**
6. [PC] As a reviewer: Entra admin center > Enterprise apps > Admin consent requests > the request > Deny with a reason. → The user gets the email. **LIVE**
7. [PC] Repeat step 5 for a low-risk scope and Approve. → Audit log: "Consent to application", admin consent. `app-consent-granted.kql` scores it. **LIVE**
8. [PC] Microsoft Defender > Settings > Cloud Apps > App governance. → If the toggle exists, turn it on (up to 10 hours). If not, record "not in this trial". (check on the day) **LIVE**

## Say this (in your own words)

- Consent phishing never touches a password or MFA: the user hands an app a token. Users here can only consent to verified publishers for sign-in scopes. (`Set-ConsentPolicy.ps1`, ADR 0018)
- Old grants are the gap a new policy does not close, so I review every existing grant and revoke what is risky and unused. (ADR 0076)
- App governance needs a Defender for Cloud Apps licence. (Learn, "Turn on app governance", read 2026-12-05)

## If it goes wrong

- The review cannot read last sign-in: the report needs P1 and AuditLog.Read.All; the script then counts every grant as unused. Say so.
- Step 4 gives no row: the "Add service principal" event may not share the target id (a verify item in the rule). Look at both audit events and fix the join.
- No "Admin consent requests" item: the workflow is off; run `Set-ConsentPolicy.ps1`.

## Undo

Revoke the test app's grants and delete its service principal (Enterprise apps > the app > Properties > Delete). Nothing bills.

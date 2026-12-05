# UAT script: Clinic Lab Results (Okta → Entra, wave 1)

| | |
|---|---|
| App | Clinic Lab Results ([`clinic-results/app.mjs`](../../okta-migration/clinic-results/app.mjs)) and its API |
| Protocol | OpenID Connect, authorization code + PKCE, public client ([integration record](../integrations.md#7-clinic-lab-results-oidc-moved-from-okta-wave-1)) |
| Business owner (scenario role) | Clinic lab manager |
| Technical owner (scenario role) | Clinic IT lead |
| Cut-over and rollback | `node lab/okta-migration/cutover.mjs` ([`lab/okta-migration`](../../okta-migration/README.md), "How to run it") |
| Walk-down tickets | `23` (cut-over), `U23` (this script) |

## Preconditions

- [ ] The Entra app, its API, `App-ClinicResults-Users` and CA061 exist (PR flow, runbook 23 step 1).
- [ ] The Okta identity provider points at the current tenant (runbook 23 step 2).
- [ ] Test user A is in `App-ClinicResults-Users` and has MFA registered. Test user B is not in the group.
- [ ] The app's IdP config file `~/.contoso-operator/clinic-results/idp.json` exists and names the active IdP.
- [ ] The tracker shows the app before the test ([`tracker.md`](../../okta-migration/tracker.md)).

## Cases

The first run's results come from E184 (2026-11-08), run by the operator with `test-user-b` as the pilot. They were not run by an app owner.

| # | Case | Steps (app owner, no admin rights) | Expected result | Result | Evidence | Defect |
|---|---|---|---|---|---|---|
| 1 | Sign in through Entra | Open the app on the workstation. Sign in as test user A with password and authenticator code | The app shows the results page for user A | PASS (operator run) | E184 | |
| 2 | The right user in the right place | Read the name shown by the app | The name is test user A; the app verified the ID token's signature, issuer, audience, expiry and nonce | PASS (operator run: ID token verified) | E184 | |
| 3 | The access the app needs | Open a result | The app holds an API token: `aud` = Clinic Lab Results API, `scp` = `Results.Read` | PASS (operator run) | E184 | |
| 4 | The clinic's sign-in rule still applies | Sign in again after 8 hours, or ask IAM for the sign-in log row | MFA is asked; CA061 shows "success" on the sign-in | PASS with a note: 3 sign-ins show CA061; one sign-in about 1 minute after CA061 appeared shows no CA061 entry (cause not verified) | E184 | |
| 5 | No assignment, no access | Sign in as test user B | Entra refuses before the app (AADSTS50105) | To run in the walk-down | | |
| 6 | An Okta token is refused after the cut-over | Ask IAM to replay the Okta sign-in after the cut-over | The app refuses the token | To run in the walk-down (unit test only: `okta-migration/tests/lib.test.mjs`) | | |
| 7 | Sign-out | Sign out in the app, then open it again | A new sign-in is needed | To run in the walk-down | | |
| 8 | Rollback | IAM runs `rollback`; sign in again | Sign-in goes through Okta and passes; then the cut-over back passes | PASS (operator run: rollback 34 s, cut-over back 26 s) | E184 | |
| 9 | Okta is no longer used | IAM reads the Okta System Log after the cut-over | 0 `user.authentication.sso` events to the Okta app | PASS (operator run: 9 before, 0 after) | E184 | |

Mandatory: 1, 2, 3, 5, 8.

## Sign-off

There are no real app owners in this lab. The owner plays the business owner on camera. This block stays empty until someone signs it.

| Role | Name | Decision (accept / reject) | Date | Signature |
|---|---|---|---|---|
| Business owner (Clinic lab manager) | | | | |
| Technical owner (Clinic IT lead) | | | | |
| IAM Engineering | | | | |

# UAT script: Clinic Billing (Okta → Entra, wave 2)

| | |
|---|---|
| App | Clinic Billing |
| Protocol | SAML 2.0. In Okta: signed response and assertion, NameID `user.userName` as emailAddress, a `department` attribute ([`clinic-apps.tf`](../../terraform/okta/clinic-apps.tf), E115) |
| Business owner (scenario role) | Clinic revenue-cycle manager ([`tracker.md`](../../okta-migration/tracker.md)) |
| Status | Not built in Entra. Blocker: no billing service provider exists in the lab. Its users arrive with an HR department (runbook Phase 3) |
| Walk-down tickets | None yet: wave 2 is not in the walk-down schedule |

## Preconditions

- [ ] A service provider for Clinic Billing exists (a test instance of the app).
- [ ] The Entra app is pre-staged with the same Entity ID and ACS URL as the Okta app (runbook Phase 2, step 1).
- [ ] The Okta group rule "Clinic billing by department" is rebuilt as an Entra dynamic group on `department -eq "Clinic Billing"` (tracker, "Group rules").
- [ ] Test user A is in that department. Test user B is not.

## Cases

| # | Case | Steps (app owner, no admin rights) | Expected result | Result | Evidence | Defect |
|---|---|---|---|---|---|---|
| 1 | Sign in through Entra | Open the app's sign-in page as test user A | Sent to Entra, MFA, back in the app | To run in the walk-down | | |
| 2 | The right account | Read the user shown in the app | The account whose user name equals the NameID (the UPN or mail) | To run in the walk-down | | |
| 3 | The department claim | Open a page that the `department` attribute controls | Access matches "Clinic Billing" | To run in the walk-down | | |
| 4 | Signed assertion | Ask IAM for the decoded SAML response | Response and assertion are signed by the Entra certificate | To run in the walk-down | | |
| 5 | No assignment, no access | Sign in as test user B | Entra refuses (AADSTS50105) | To run in the walk-down | | |
| 6 | Sign-out | Sign out, then open the app | A new sign-in is needed | To run in the walk-down | | |
| 7 | Rollback | IAM swaps the app's IdP metadata back to Okta | Sign-in goes through Okta and passes | To run in the walk-down | | |
| 8 | Okta is no longer used | IAM reads the Okta System Log after the cut-over | 0 sign-ins to the Okta app | To run in the walk-down | | |

Mandatory: 1, 2, 3, 5, 7.

## Sign-off

There are no real app owners in this lab. The owner plays the business owner on camera. This block stays empty until someone signs it.

| Role | Name | Decision (accept / reject) | Date | Signature |
|---|---|---|---|---|
| Business owner (Clinic revenue-cycle manager) | | | | |
| IAM Engineering | | | | |

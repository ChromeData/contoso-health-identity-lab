# UAT script: Contoso Claims Viewer (AD FS → Entra)

| | |
|---|---|
| App | Contoso Claims Viewer, SimpleSAMLphp 2.4.10 on `https://localhost:8443` ([`lab/adfs/claims-viewer`](../../adfs/claims-viewer)) |
| Protocol | SAML 2.0, SP-initiated ([integration record](../integrations.md#10-contoso-claims-viewer-saml-moved-from-ad-fs)) |
| Business owner | Not recorded (a scenario role) |
| Cut-over and rollback | `claims-viewer/cutover.sh entra` / `cutover.sh adfs` ([`lab/adfs`](../../adfs/README.md), "Run order", step 9) |
| Status | AD FS side ran on DC01 (E140). The Entra app and the cut-over did not run (L10) |
| Walk-down tickets | `22` (cut-over), `U22` (this script) |

## Preconditions

- [ ] The AD FS relying party `urn:contoso:claims-viewer` works and the "before" claims are saved (`before.json`, runbook 22 step 3).
- [ ] The Entra app exists (`enable_claims_viewer_app`) and its signing certificate is active.
- [ ] Test user A is in `GRP-ClaimsViewer-Clinicians`. Test user C is in `GRP-ClaimsViewer-Admins`. Test user B is in neither.
- [ ] All three users are synced to Entra by Cloud Sync.

## Cases

| # | Case | Steps (app owner, no admin rights) | Expected result | Result | Evidence | Defect |
|---|---|---|---|---|---|---|
| 1 | Sign in through Entra | Open `https://localhost:8443/` as test user A | Sent to Entra, MFA, back in the app | To run in the walk-down | | |
| 2 | The right user | Read `upn` and NameID on the claims page | Both equal test user A's UPN; NameID format unspecified | To run in the walk-down | | |
| 3 | Same claims as AD FS | IAM runs `compare_claims.py before.json after.json` | `"same": true` | To run in the walk-down (unit tests 7/7 offline, L10) | | |
| 4 | Clinician role | Read the role claim as test user A | `ClaimsViewer.Clinician` only | To run in the walk-down | | |
| 5 | Admin role | Sign in as test user C | `ClaimsViewer.Admin` | To run in the walk-down | | |
| 6 | Short name claim | Read `urn:contoso:claims:shortname` | The UPN before the `@` (was the AD FS regex rule) | To run in the walk-down | | |
| 7 | No assignment, no access | Sign in as test user B | Entra refuses (AADSTS50105) | To run in the walk-down | | |
| 8 | Sign-out | Sign out, then open the app | A new sign-in is needed | To run in the walk-down | | |
| 9 | Rollback | IAM runs `cutover.sh adfs`; sign in as test user A | Sign-in through AD FS works; claims equal `before.json` | To run in the walk-down | | |

Mandatory: 1, 2, 3, 4, 7, 9.

AD FS "before" state for reference: 5 sign-ins through AD FS with all five rules, `signatureValid: true` (E140). That is the baseline, not a UAT result.

## Sign-off

There are no real app owners in this lab. The owner plays the business owner on camera. This block stays empty until someone signs it.

| Role | Name | Decision (accept / reject) | Date | Signature |
|---|---|---|---|---|
| Business owner | | | | |
| IAM Engineering | | | | |

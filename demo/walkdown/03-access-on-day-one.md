# 3. Access on day one

Day 3 (governance, before the hire) and Day 4 (apps, AWS) · 3 h · cost: $0 Azure; AWS: cents (the account is on the Paid plan, no credit)

## Ticket (open it first)

- **Summary:** Ch03: birthright access packages, AWS SSO and SCIM, the patient portal
- **Priority:** Highest
- **Request:** Give staff their day-one access from the HR job title: the clinical catalog and packages, AWS IAM Identity Center sign-in through Entra with SCIM, and view-only access to the patient-portal stand-in bucket.
- **Done when:** Sam gets "IT - Cloud Engineering Apps" with no request, signs in to AWS from My Apps, and the SCIM log shows his Create, Success.

## Must already exist

Governance trial on (Day 0). Task B17 done (AWS root MFA). The old `idlab-admin` login was deleted on 2026-11-05: the AWS admin path on Day 4 is the root step and the `idlab-labadmin` profile in [RELINK-OKTA-AWS](RELINK-OKTA-AWS.md) sections 3a and 3b.

**Order on Day 3** (see [RUN-PLAN](RUN-PLAN.md)): chapter 1 "Before the hire" H1 to H7 (the roster load), then step 1 of this chapter, then [chapter 19](19-change-access-with-code.md) (the cloud engineer package), then step 2 of this chapter (H8 in chapter 1), then the hire. Each apply after the roster load is green: the automatic access rules need workers with a hire date. Steps 3 to 8 are Day 4, after chapters 1 and 2.

## Steps

0. [PC] Jira: open ticket `I03`. Fill the 12 intake fields for AWS IAM Identity Center in the ticket ([`app-onboarding-intake.md`](../../lab/docs/standards/app-onboarding-intake.md)). Copy the answers from its [integration record](../../lab/docs/integrations.md#2-aws-iam-identity-center-saml--scim). → Every field has an answer or an exception. **LIVE**
1. Day 3, after the roster load (chapter 1, H7) [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-03-governance`: `enable_governance = true`, `enable_nhi_governance = true`. → The plan adds the Clinical catalog and the packages. **LIVE**
2. Day 3, after chapter 19 (chapter 1, H8) [PC] `lab/scripts/powershell/post-apply/Invoke-PostApply.ps1 -ListOnly`, then the dry run, then `-Execute`. → Auto-assignment and the SoD links are set. Before the roster load it refuses: no worker has a hire date yet. **LIVE**
3. Day 4 [PC, WSL] Bootstrap again with `ENABLE_APP_MANAGEMENT_ROLES=true lab/setup/after-signup.sh --yes --only=B`. → APPLY gets the app-management roles. **LIVE (no camera)**
4. [PC] PR flow, branch `kan-03-apps`: `enable_sso_apps = true`, `enable_scim_provisioning = true`, `enable_pim_aws_admin = true`. → The AWS IAM Identity Center app and the Clinical Portal app. **LIVE**
5. [PC, WSL] AWS still trusts the OLD tenant, and only root can change the identity source: do [RELINK-OKTA-AWS](RELINK-OKTA-AWS.md) section 3a (the root step, off camera, MFA from task B17), then section 3b (`idlab-labadmin` replaces root). Then re-link the `aws/` root, whose state is lost ([RELINK-OKTA-AWS](RELINK-OKTA-AWS.md), section 3), and do the SCIM token seeding apply ([`lab/terraform/aws/README.md`](../../lab/terraform/aws/README.md), "Order of operations"). Then PR `aws_scim_job_enabled = true`. **LIVE (no camera)**
6. [PC] Entra > Enterprise applications > AWS IAM Identity Center > Provisioning > Provision on demand > Sam Rivera. → Import, scope, match, Create: each step Success. **LIVE**
7. [PC] As Sam (hidden recorder sign-in or a private window, with his one-time pass from chapter 1 step 6): `https://myapps.microsoft.com` > AWS > ViewOnlyAccess > the patient-portal bucket. → The two object names show; opening one is AccessDenied, by design. **LIVE**
8. [PC] My Access > Access packages > Active, as Sam. → "IT - Cloud Engineering Apps", assigned automatically. **LIVE**

## Say this (in your own words)

- Entra ID Governance does the access packages; open-source midPoint stood in for SailPoint or Saviynt. (ADR 0008)
- Sam's package exists because of a code change I made before his hire (chapter 19). The same change took AWS off the nurse package. (#204)
- The AWS app's signing certificate had to fit the tenant's 180-day key-credential policy. (E22)
- SCIM provision-on-demand for the first user ran import, scope, match and create, all successful. (E23)
- Entra sends a SAML response only to a reply URL listed on the app. AWS used a second host, so the first sign-in failed with AADSTS50011 until the app listed both. (E101)
- Conditional Access is still report-only today. The policies are enforced on Day 9 (chapter 7, part 2), so Sam's sign-in log shows CA001 as report-only.

## If it goes wrong

- Plan fails "app management" permission: step 3 was skipped.
- SCIM test connection fails: the token was cut when copied. The first run had the same fault. Copy it again. (E23)
- No package on Sam: the department or job title in HR does not match the rule in `lab/iga/birthright-rules.json` (Information Technology, Cloud Engineer), or chapter 19 was not applied, or step 2 ran before the roster load.

## Undo

PRs that set the flags back to `false`, in reverse order. AWS: [PC, WSL] `terraform -chdir=lab/terraform/aws destroy` (read its README first).

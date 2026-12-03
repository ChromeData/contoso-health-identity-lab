# 3. Access on day one

Day 3 (governance) and Day 4 (apps, AWS) · 3 h · cost: $0 Azure; AWS: cents (the account is on the Paid plan, no credit)

## Ticket (open it first)

- **Summary:** Ch03: birthright access packages, AWS SSO and SCIM, the patient portal
- **Priority:** Highest
- **Request:** Give staff their day-one access from the HR job title: the clinical catalog and packages, AWS IAM Identity Center sign-in through Entra with SCIM, and read-only access to the patient portal.
- **Done when:** A test user gets the package with no request, signs in to AWS from My Apps, and the SCIM log shows Create, Success.

## Must already exist

Chapters 1 and 2. Governance trial on (Day 0). The `idlab-admin` SSO profile made again in WSL (`aws configure sso --profile idlab-admin`; task B7).

## Steps

1. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-03-governance`: `enable_governance = true`, `enable_nhi_governance = true`. → The plan adds the Clinical catalog and the packages. **LIVE**
2. [PC] `lab/scripts/powershell/post-apply/Invoke-PostApply.ps1 -ListOnly`, then the dry run, then `-Execute`. → Auto-assignment and the SoD links are set. **LIVE**
3. [PC, WSL] Bootstrap again with `ENABLE_APP_MANAGEMENT_ROLES=true lab/setup/after-signup.sh --yes --only=B`. → APPLY gets the app-management roles. **LIVE (no camera)**
4. [PC] PR flow, branch `kan-03-apps`: `enable_sso_apps = true`, `enable_scim_provisioning = true`, `enable_pim_aws_admin = true`. → The AWS IAM Identity Center app and the Clinical Portal app. **LIVE**
5. [PC, WSL] AWS still trusts the OLD tenant: in IAM Identity Center > Settings > Identity source, load the new tenant's federation metadata. Then re-link the `aws/` root, whose state is lost ([RELINK-OKTA-AWS](RELINK-OKTA-AWS.md), section 3), and do the SCIM token seeding apply ([`lab/terraform/aws/README.md`](../../lab/terraform/aws/README.md), "Order of operations"). Then PR `aws_scim_job_enabled = true`. **LIVE (no camera)**
6. [PC] Entra > Enterprise applications > AWS IAM Identity Center > Provisioning > Provision on demand > a test user. → Import, scope, match, Create: each step Success. **LIVE**
7. [PC] As the test user (hidden recorder sign-in or a private window): `https://myapps.microsoft.com` > AWS. → The AWS access portal. **LIVE**
8. [PC] My Access > Access packages > Active. → "Nurse - Clinical Apps", assigned automatically. **LIVE**

## Say this (in your own words)

- Entra ID Governance does the access packages; open-source midPoint stood in for SailPoint or Saviynt. (ADR 0008)
- The AWS app's signing certificate had to fit the tenant's 180-day key-credential policy. (E22)
- SCIM provision-on-demand for the first user ran import, scope, match and create, all successful. (E23)

## If it goes wrong

- Plan fails "app management" permission: step 3 was skipped.
- SCIM test connection fails: the token was cut when copied. The first run had the same fault. Copy it again. (E23)
- No package on the user: the department or job title in HR does not match the rule in `lab/iga/birthright-rules.json`.

## Undo

PRs that set the flags back to `false`, in reverse order. AWS: [PC, WSL] `terraform -chdir=lab/terraform/aws destroy` (read its README first).

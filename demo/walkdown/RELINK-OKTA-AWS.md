# Re-link the Okta and AWS roots (their state is lost)

`lab/terraform/okta` and `lab/terraform/aws` kept their state in local files on the Mac (no backend block, on purpose: ADR 0022). Those files did not reach this PC. Their `terraform.tfvars` files are gone too. The objects still exist in Okta and in AWS. Without state, a plain `apply` tries to create each object again, and most creates fail on a name that is taken. So, for each object: **import** it (Terraform takes it over as it is) or **create it fresh**.

All of this is a Day 13 job (Okta) and a Day 4 and 13 job (AWS) on this PC, in WSL. Nothing here can be rehearsed without a sign-in; the Okta and AWS reads below are the first step of that day.

## 1. A new home for the state (Before the clock: decide; Day 0: create)

| Where | Why |
|---|---|
| The new state account, container `tfstate-clinic`, blob `okta.tfstate` and `aws.tfstate` | It is on this PC's side (you own it), versioned with 30-day soft delete (a real backup), and the PLAN and APPLY identities have no role on this container. |
| Plus a copy after each apply: `terraform state pull > %USERPROFILE%\contoso-demo\tfstate\<root>-<UTC>.tfstate` | The state account goes on Day 27; the Okta org and the AWS account do not. Keep the last copy. |

Code change (ticket B13, its own PR before the clock): add `backend "azurerm" {}` to `lab/terraform/okta/versions.tf` and `lab/terraform/aws/versions.tf`, and a short ADR that amends ADR 0022 ("the state is isolated in its own container, not on one laptop"). Then `terraform -chdir=lab/terraform/okta init -backend-config="resource_group_name=rg-identity-lab-tfstate" -backend-config="storage_account_name=<state account>" -backend-config="container_name=tfstate-clinic" -backend-config="key=okta.tfstate" -backend-config="use_azuread_auth=true"`. The Okta state holds the IdP client secret: only you get Storage Blob Data Contributor on `tfstate-clinic`.

## 2. Okta (`integrator-8288815`): import everything, then point the IdP at the new tenant

Read each id with the Okta Admin API (token: Credential Manager `contoso-lab-okta-token`), as `GET https://integrator-8288815.okta.com<path>`:

| Address | Import id | Read the id from |
|---|---|---|
| `okta_group.clinic_staff` | `<group id>` | `/api/v1/groups?q=Clinic-Staff` |
| `okta_group_rule.clinic_staff` | `<rule id>` | `/api/v1/groups/rules?search=Clinic staff by login domain` |
| `okta_app_bookmark.clinic_scheduling` | `<app id>` | `/api/v1/apps?q=<legacy_app_label>` (Clinic Scheduling) |
| `okta_app_group_assignment.clinic_scheduling_staff` | `<app id>/<group id>` | the two above |
| `okta_group.clinic_billing` | `<group id>` | `/api/v1/groups?q=<clinic_billing_group_name>` |
| `okta_group_rule.clinic_billing` | `<rule id>` | `/api/v1/groups/rules?search=Clinic billing by department` |
| `okta_app_signon_policy.clinical_apps` | `<policy id>` | `/api/v1/policies?type=ACCESS_POLICY` ("Clinic clinical apps") |
| `okta_app_signon_policy_rule.clinical_staff` | `<policy id>/<rule id>` | `/api/v1/policies/<policy id>/rules` |
| `okta_app_oauth.clinic_results` | `<app id>` | `/api/v1/apps?q=Clinic Lab Results` |
| `okta_app_group_assignment.clinic_results_staff` | `<app id>/<group id>` | the app above + Clinic-Staff |
| `okta_app_saml.clinic_billing` | `<app id>` | `/api/v1/apps?q=Clinic Billing` |
| `okta_app_group_assignment.clinic_billing_team` | `<app id>/<group id>` | the app above + the billing group |
| `okta_idp_oidc.entra[0]` | `<idp id>` | `/api/v1/idps?type=OIDC` ("Microsoft Entra ID (Contoso Health)") |
| `okta_policy_rule_idp_discovery.clinic_to_entra[0]` | `<policy id>/<rule id>` | `/api/v1/policies?type=IDP_DISCOVERY`, then its rules (`routing_rule_name`) |
| `okta_app_signon_policy_rule.admin_console_phishing_resistant[0]` | `<policy id>/<rule id>` | only if that rule exists; else leave `admin_console_phishing_resistant = false` |

Then: write `terraform.tfvars` again from `terraform.tfvars.example` (`after-signup.sh --only=D`), set `entra_tenant_id` and `entra_client_id` to the NEW tenant, put each import in an `imports.tf` (`import { to = <address> id = "<id>" }`, Terraform 1.5+), and run `terraform plan`. **Expect only** the IdP's issuer, client id and secret to change, and nothing to be created or destroyed. Any other change: stop and read it. The client secret goes in as `TF_VAR_entra_client_secret`, never in a file.

## 3. AWS (account `182002546409`, Paid plan): import the identity objects, create the operator trust fresh

Read the ids as the owner with `aws sso login --profile idlab-admin` (never the root login).

| Address | Action | Import id, and where it comes from |
|---|---|---|
| `aws_ssoadmin_permission_set.view_only` | import | `<permission set ARN>,<instance ARN>`: `aws sso-admin list-instances`, then `list-permission-sets` + `describe-permission-set` (name ViewOnlyAccess) |
| `aws_ssoadmin_managed_policy_attachment.view_only` | import | `arn:aws:iam::aws:policy/job-function/ViewOnlyAccess,<permission set ARN>,<instance ARN>` |
| `aws_ssoadmin_account_assignment.view_only_users` | import, or create fresh | `<group id>,GROUP,182002546409,AWS_ACCOUNT,<permission set ARN>,<instance ARN>`; group id from `aws identitystore list-groups` (App-AWS-IdentityCenter-Users). If SCIM from the new tenant makes a NEW group, delete the old group's assignment in the console and let Terraform create it. |
| `aws_ssoadmin_permission_set.lab_admin[0]`, `aws_ssoadmin_managed_policy_attachment.lab_admin[0]`, `aws_ssoadmin_account_assignment.lab_admins[0]` | import (same id forms) | permission set LabAdministrator; group PIM-AWS-Lab-Admins |
| `aws_s3_bucket.patient_portal` and its `_public_access_block`, `_ownership_controls`, `_versioning`, `_server_side_encryption_configuration`, `_lifecycle_configuration`, `_policy` | import | the bucket name for each of the seven: `contoso-health-patient-portal-182002546409` (the default in `patient-portal.tf`; check with `aws s3api list-buckets`) |
| `aws_s3_object.patient_portal["index.html"]`, `aws_s3_object.patient_portal["status.json"]` | import | `contoso-health-patient-portal-182002546409/index.html`, `…/status.json` |
| `aws_iam_openid_connect_provider.entra[0]` | **create fresh** | Its URL is the OLD tenant's issuer; a new URL is a new provider. Delete the old one after the new one works. |
| `aws_iam_role.entra_operator[0]`, `aws_iam_role_policy_attachment.entra_operator_admin[0]`, `aws_iam_role_policy.entra_operator_guardrails[0]` | import the role (`contoso-lab-operator`), the attachment (`contoso-lab-operator/arn:aws:iam::aws:policy/AdministratorAccess`) and the inline policy (`contoso-lab-operator:guardrails`), then let the plan change the trust to the new tenant | `aws iam get-role --role-name contoso-lab-operator`, `aws iam list-role-policies` |
| Session Manager (19 resources), the audit trail, GitHub OIDC | nothing | destroyed after the 2026-11-07 capture, or never applied (`lab/terraform/aws/README.md`); created fresh on Day 13 only if chapter 12 runs live |

Then `terraform plan` with the rebuilt `terraform.tfvars` (`aws_profile = "idlab-admin"`, `allowed_account_ids = ["182002546409"]`, the flags `enable_entra_operator` and `enable_lab_admin_jit` = `true`, the new tenant's ids). **Expect:** the new OIDC provider, the role's trust change, and nothing else. Never destroy `entra_operator_guardrails` (README, Session Manager step 4).

## 4. What already exists in AWS and may bill (read the bill on Day -1)

From the repo's records (not a live read; the bill is the truth): the patient-portal S3 bucket (cents), CloudWatch log groups from the Session Manager run if any were kept (cents), IAM Identity Center and IAM objects (no charge). Expected bill before Day 0: under $1 a month. Anything above that: open Billing and Cost Management > Bills, find the service, and stop it before Day 0.

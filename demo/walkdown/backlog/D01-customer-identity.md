# D01. Customer identity (the patient portal)

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Backlog · 2 h 30 min · cost: $0 (50,000 MAU free) · no DC01

## Ticket (open it first)

- **Summary:** D01: patient portal sign-up and sign-in in a separate External ID tenant
- **Priority:** Medium
- **Request:** Patients must sign up and sign in without becoming staff. Build an external tenant, a sign-up flow with email one-time passcode and a "preferred clinic" field, branding, and a small app that signs a patient in with OpenID Connect.
- **Done when:** A new patient signs up, the portal shows name, email and preferred clinic, and the workforce tenant has no patient object.

## Must already exist

The lab subscription (RUN-PLAN Day 0 line 4). WSL tools (B12). Python 3 in WSL.

## Steps

1. [PC, WSL] `terraform -chdir=lab/terraform/external-id init`, then `apply -var enable_external_tenant=true -var subscription_id=<id>`. → Output `external_tenant_id`. **LIVE**
2. [PC] If step 1 fails on the preview API: Entra admin center > Entra ID > Overview > Manage tenants > Create > External. Use the same name. → The tenant appears in Manage tenants. (check on the day) **LIVE**
3. [PC, WSL] `az login --tenant <external tenant id> --allow-no-subscriptions`, then `apply -var enable_portal_app=true -var external_tenant_id=<id>`. → Output `portal_client_id`. **LIVE**
4. [PC] `Connect-MgGraph -TenantId <external id> -Scopes EventListener.ReadWrite.All,IdentityUserFlow.ReadWrite.All,Application.Read.All,Organization.ReadWrite.All`. Run `lab/scripts/powershell/external-id/Set-PatientPortalSignUp.ps1` (plan), then `-Apply`. → "CREATE user flow attribute", "CREATE user flow". **LIVE**
5. [PC] Entra admin center (external tenant) > External Identities > User flows > "Patient portal - sign up and sign in". → Identity provider: Email one-time passcode. Application: the portal. (check on the day) **LIVE**
6. [PC] App registrations > the portal app > Token configuration > Add optional claim, or the user flow's "Application claims": add PreferredClinic. → The claim is listed. (check on the day) **LIVE**
7. [PC, WSL] In `lab/external-id/portal-app`: make a venv, `pip install -r requirements.txt`, set `PORTAL_TENANT_SUBDOMAIN` and `PORTAL_CLIENT_ID`, run `python app.py`. Open `http://localhost:24500/`. Sign up with a test email. → The page shows name, email, preferred clinic. **LIVE**
8. [PC] Workforce tenant > Users: search the test email. → No result. **LIVE**

## Say this (in your own words)

- Customers are not staff: they live in their own tenant, sign themselves up, and are billed per monthly active user. (ADR 0070)
- The first 50,000 monthly active users are free; SMS, M2M and Go-Local cost extra. (Microsoft Entra External ID pricing page, read 2026-12-05)
- The portal is a public client with PKCE: no secret exists to leak. (ADR 0070, `lab/terraform/external-id/main.tf`)

## If it goes wrong

- Step 1 "subscription not registered": `az provider register -n Microsoft.AzureActiveDirectory`, wait, apply again.
- Step 4 refuses "Signed in to tenant ...": you are in the workforce tenant. Connect with `-TenantId` of the external one.
- Step 4 fails on the provider id: open the flow in the portal, pick "Email one-time passcode", fix the id in the script, PR.
- Step 7 shows no clinic: step 6 was skipped, or the patient signed up before it. Sign up a second test user.

## Undo

Delete the test users in the external tenant. Entra admin center > Manage tenants > the external tenant > Delete (follow its checklist: apps and users first). Then `terraform state rm` both resources in `lab/terraform/external-id`, or `destroy` with both flags. Nothing bills while idle.

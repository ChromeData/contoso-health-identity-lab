# ADR 0070: Customer identity for the patient portal (Microsoft Entra External ID)

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT. `lab/terraform/external-id` (mocked tests 7/7), `lab/scripts/powershell/external-id/Set-PatientPortalSignUp.ps1` (Pester), `lab/external-id/portal-app` (unit tests 9/9). Never applied: no external tenant exists. Backlog chapter D01.
- **Date:** 2026-12-05
- **Scope:** Contoso Health lab scenario (fictional hospital). Not a real employer.

## Context

Patients need a portal account: book a visit, see a letter, pick a clinic.
Patients are not staff. They must never appear in the workforce tenant, its
groups, its Conditional Access scope or its access reviews.

How customer identity differs from workforce identity:

- **Who:** workforce = staff the HR system creates; customer = the public, who sign themselves up.
- **Where:** workforce lives in the company tenant; customers live in a separate external tenant with its own policies and branding.
- **Trust:** workforce gets managed devices, PIM and reviews; customers get self-service sign-up, a light sign-in and a billing model per monthly active user.

## Options considered

1. **External ID in an external tenant (chosen).** Microsoft's current
   customer identity product. User flows, custom attributes, email one-time
   passcode or social sign-in, branding, an OIDC authority on
   `<name>.ciamlogin.com`. Billed per monthly active user (MAU).
2. **Azure AD B2C.** The older product. Microsoft points new customers to
   External ID. verify: the B2C end-of-sale date on the day.
3. **B2B guests in the workforce tenant.** Wrong population: patients would
   sit next to staff, inside workforce policies.
4. **A third-party CIAM (Auth0, Okta Customer Identity).** Real products,
   but a second vendor for one portal, and the lab is Microsoft-native.

## Decision

1. One external tenant, `contosohealthpatients`, data location United
   States, linked to the lab subscription (External ID needs a linked
   subscription for billing). Code: `lab/terraform/external-id`, phase 1
   (`azapi`, `Microsoft.AzureActiveDirectory/ciamDirectories@2023-05-17-preview`).
2. One public-client app registration in that tenant for the portal
   (phase 2). No secret: authorization code flow with PKCE.
3. One sign-up and sign-in user flow: email with one-time passcode (no
   password to phish or reset), sign-up allowed, one custom attribute
   `PreferredClinic` collected at sign-up. Branding: colour and text.
   Code: `Set-PatientPortalSignUp.ps1`.
4. A small Flask + MSAL sample signs a patient in with OIDC and shows name,
   email and preferred clinic. It runs on `127.0.0.1:24500` only.

## Consequences

- **Cost:** the first 50,000 MAU are free (Microsoft Entra External ID
  pricing page, read 2026-12-05). The lab has a handful of users: $0.
  Not free: SMS one-time passcode, M2M (client credentials) and Go-Local.
  None is used.
- **A second tenant to clean up.** Deleting an external tenant is a portal
  task with its own checks (all users and apps removed first). Runbook D01,
  "Undo".
- **Preview API.** The tenant resource type is a preview ARM API. If it
  fails, the portal path in runbook D01 step 2 is the fallback.
- **Email OTP only.** No social IdP in the lab: a Google or Facebook IdP
  needs a developer app registered under the owner's personal account.
- **Not built:** custom URL domain, MFA for customers, fraud protection,
  account deletion by the patient, a real patient record.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| A new patient signs up with email OTP and the clinic is stored | user's profile, `extension_*_PreferredClinic` | fill after running |
| The portal shows the three claims, no ids | the sample's page | fill after running |
| The workforce tenant has no patient object | workforce Users list | 0 |

## Revisit trigger

- MAU above 50,000, or a request for SMS sign-in (paid add-on).
- The portal needs to call an API on the patient's behalf (add an API app and scopes).

## Evidence

- `lab/terraform/external-id/`, tests in `tests/external_id.tftest.hcl`
- `lab/scripts/powershell/external-id/Set-PatientPortalSignUp.ps1`
- `lab/external-id/portal-app/`
- Runbook: `demo/walkdown/backlog/D01-customer-identity.md`

## Sources (read 2026-12-05)

- https://learn.microsoft.com/en-us/entra/external-id/external-identities-pricing (MAU billing, add-ons, linked subscription; updated 2026-06-19)
- https://www.microsoft.com/en-us/security/pricing/microsoft-entra-external-id ("includes the first 50,000 Monthly Active Users (MAU) at no cost")
- https://learn.microsoft.com/en-us/azure/templates/microsoft.azureactivedirectory/ciamdirectories (resource format, SKU, locations; updated 2026-07-20)
- https://learn.microsoft.com/en-us/graph/api/identitycontainer-post-authenticationeventsflows (user flow body; EventListener.ReadWrite.All). verify: the `EmailOtpSignup-OAUTH` id.

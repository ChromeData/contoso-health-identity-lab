# 4. Request more access

Day 5 · 1 h · cost: $0

## Ticket (open it first)

- **Summary:** Ch04: a nurse requests ICU float access in ServiceNow; her manager approves
- **Priority:** High
- **Request:** A float nurse needs ICU apps for her shifts. She asks in the ServiceNow portal, her manager approves, and Entra gives the ICU - Float Access package. No admin touches it.
- **Done when:** ServiceNow shows the request closed, and Entra shows the package delivered with the end date the nurse asked for (180 days at most).

## Must already exist

Chapter 3. ServiceNow `dev467702` awake (task B3). The nurse Sofia Reyes and her manager Grace Mwangi, from the roster load (chapter 1, H6 and H7). Each needs a one-time pass for the first sign-in, issued like Sam's (chapter 1 step 6). Grace has a mail value in Entra (chapter 1, H2 `--mail-domain`).

WSL, for steps 1, 4 and 5: `keytool` (`sudo apt-get install -y openjdk-17-jre-headless`; this WSL does not have it yet), OpenSSL 3, the lab operator signed in (`op`), and `export SN_INSTANCE_URL=https://dev467702.service-now.com SN_KEYCHAIN_SERVICE=contoso-lab-servicenow-admin-dev467702` ([BUILD-ON-THIS-PC](BUILD-ON-THIS-PC.md) section 2).

## Steps

The committed signing certificate (`lab/terraform/modules/apps/files/servicenow-fulfilment.pem`) and `tenantId` in `lab/servicenow/config.json` are from the first run (instance `dev459905`, the old tenant). Steps 1 and 2 make new ones on the PR branch. The order is the one in [`lab/servicenow/README.md`](../../lab/servicenow/README.md), "Order".

0. [PC] Jira: open ticket `I04`. Fill the 12 intake fields for ServiceNow in the ticket ([`app-onboarding-intake.md`](../../lab/docs/standards/app-onboarding-intake.md)). Copy the answers from its integration records ([sign-in](../../lab/docs/integrations.md#3-servicenow-saml-sign-in), [accounts](../../lab/docs/integrations.md#4-servicenow-account-provisioning), [fulfilment](../../lab/docs/integrations.md#5-servicenow-access-fulfilment-to-entra-id-governance)). → Every field has an answer or an exception. **LIVE**
1. [PC, WSL] P1, branch `kan-04-servicenow`. Then `python3 -I lab/servicenow/fulfilment-cert.py`. → A new key in a ServiceNow Java key store, the JWT provider points at it, and a new `servicenow-fulfilment.pem` (public half only). The private key stays in ServiceNow. **LIVE (no camera)**
2. [PC] VS Code, `lab/servicenow/config.json`: `tenantId` = the new tenant id. Commit it with the new PEM. **LIVE (no camera)**
3. [PC] PR flow (P2 to P11 in [19](19-change-access-with-code.md)), the same branch: `enable_servicenow_sso`, `enable_servicenow_provisioning`, `servicenow_provisioning_job_enabled`, `enable_servicenow_fulfilment` = `true`. Set repo Variable `TF_SERVICENOW_INSTANCE_URL` first. → After the apply: the app "ServiceNow - Access Fulfilment" with the new certificate, and the provisioning job started. **LIVE**
4. [PC, WSL] `python3 -I lab/servicenow/apply.py --plan`, then `python3 -I lab/servicenow/apply.py`. → The catalog item, the column `u_entra_object_id`, and the fulfilment app id (read from Graph) are set. **LIVE (no camera)**
5. [PC, WSL] `python3 -I lab/servicenow/provisioning-mapping.py --plan`, then the same command without `--plan`. → "read back: both mappings present" (`manager` and `u_entra_object_id` from `objectId`). **LIVE (no camera)**
6. [PC] Entra > Enterprise apps > ServiceNow - Provisioning > Provision on demand: Sofia Reyes, then Grace Mwangi. (Check on the day: the label.) → ServiceNow > Users > Sofia Reyes: `u_entra_object_id` holds her object id, and Manager = Grace Mwangi. Without the object id, ServiceNow does not send the request to Entra ("The person has no Entra object id in ServiceNow", `ContosoEntraAccess.js`). **LIVE (no camera)**
7. [PC] As Sofia: ServiceNow portal (Entra sign-in) > the ICU float catalog item > a reason and an end date (for example 14 days) > Submit. → A request number. **LIVE**
8. [PC] As Grace: My Approvals > Approve, with a reason. On this path the ServiceNow approval is the only approval: the Entra policy's own approval is not used (E170). **LIVE**
9. [PC] Entra > Identity Governance > Entitlement management > Access packages > ICU - Float Access > Assignments. → Sofia: Delivered, end date = the date she asked for. **LIVE**
10. [PC] ServiceNow: the request. → Closed complete. **LIVE**

## SAML 2.0, two ways (about 3 min)

Ticket `S04`. Why ServiceNow: it is a non-gallery app, so every SAML field is typed, not pre-filled. It also ran in the first tenant (E57, E83), and this chapter is not one to drop. Show the fields by hand on a throwaway app, then as the lab's code for ServiceNow. The clicks never touch the real app.

**By hand (about 2 min).** A throwaway app has no service provider, so there is no test sign-in here. Step 7 of this runbook shows a real SAML sign-in to ServiceNow.

1. [PC] Entra admin center > **Entra ID** > **Enterprise apps** > **All applications** > **New application** > **Create your own application**.
2. [PC] Name `zz-demo-saml-<date>`. Choose the non-gallery option ("Integrate any other application you don't find in the gallery"). Select **Create**. (Check on the day: the option label.)
3. [PC] **Single sign-on** > **SAML**.
4. [PC] **Basic SAML Configuration** > **Edit**. **Identifier (Entity ID)**: `urn:contoso:saml-demo`. **Reply URL (Assertion Consumer Service URL)**: `https://localhost/saml-demo/acs`. **Save**. Say: for ServiceNow these are the instance URL and `<instance>/navpage.do`.
5. [PC] **Attributes & Claims** > **Edit**: show **Unique User Identifier (Name ID)** = `user.userprincipalname` and its format. Change nothing. (Check on the day: the labels.)
6. [PC] **SAML Certificates**: show the active certificate, its expiry date and the notification email. Say: Entra mails 60, 30 and 7 days before expiry.
7. [PC] **Properties** > **Assignment required?** = **Yes** > **Save**. (Check on the day: the label.)
8. [PC] **Users and groups** > **Add user/group** > one test group > **Select** > **Assign**.
9. [PC] **Properties** > **Delete** > **Yes**. (Check on the day.)

Pages checked 2026-12-05 on Microsoft Learn: "Quickstart: Add an enterprise application", "Enable SAML single sign-on for an enterprise application", "Tutorial: Manage federation certificates", "Manage access to apps", "Manage users and groups assignment to an application".

**As code (about 1 min).** The same settings for ServiceNow, in [`servicenow.tf`](../../lab/terraform/modules/apps/servicenow.tf):

| Portal step | Terraform resource | Lines |
|---|---|---|
| 1-2 Non-gallery app | `azuread_application_from_template.servicenow` (template id in `local.nongallery_application_template_id`) | 97-109 |
| 3 SAML mode | `azuread_service_principal.servicenow` (`preferred_single_sign_on_mode = "saml"`) | 122-143 |
| 4 Identifier (Entity ID) | `azuread_application_identifier_uri.servicenow` (the instance URL) | 152-159 |
| 4 Reply URL | `azuread_application_redirect_uris.servicenow` (`local.servicenow_reply_url`) | 72, 163-169 |
| 5 Name ID and claims | `azuread_claims_mapping_policy.servicenow` + its assignment (NameID = `userprincipalname`) | 190-216 |
| 6 Signing certificate | `azuread_service_principal_token_signing_certificate.servicenow` (activation: output `servicenow_saml_signing_cert_activation_command`, after the apply) | 176-182 |
| 7 Assignment required | `azuread_service_principal.servicenow` (`app_role_assignment_required = true`) | 132 |
| 8 One group | `azuread_app_role_assignment.servicenow_users` (`App-ServiceNow-Users`) | 220-240 |

1. [PC] Open the pull request from step 3 (`kan-04-servicenow`). Show the plan comment: the `Plan:` line and the `servicenow` resources it adds. **RECORD if the PR is merged:** the plan comment on GitHub.
2. [PC] Show the approval and the apply run (P8 to P11 in [19](19-change-access-with-code.md)). **RECORD**

**Say this (in your own words)**

- The identifier is added only after the app is in SAML mode. Otherwise the tenant's identifier-URI policy refuses a domain the tenant has not verified. (Learn, "Restrictions on identifier URIs of Microsoft Entra applications"; `servicenow.tf`)
- Terraform never holds the SAML private key. Entra makes the certificate; only its activation is a step after the apply. (`servicenow.tf`; modules/apps README)

## Say this (in your own words)

- The first real request ran in My Access: the nurse asked with a reason, her manager approved with a reason, and Entra delivered the package 5 seconds after the approval. (E92)
- Later the same grant ran end to end from the ServiceNow portal, with a real fulfilment app that holds a certificate and no Graph permission. (E182)
- ICU - Float Access is a request package with a 180-day expiry: the expiry plus the manager's re-approval is its certification. On the ServiceNow path the end date is the one the nurse asked for (14 days in E171), and 180 days is the most. (ADR 0012, E110, E171)
- ServiceNow matches the SAML NameID, the UPN, to `user_name`. Provisioning writes the same value, so the sign-in lands in the account Entra made. (E82, E83)

## If it goes wrong

- REST calls to ServiceNow return 401: basic auth on the new instance is not proven yet. Use the UI path and check the user's roles.
- The instance is asleep: sign in at developer.servicenow.com and wake it. Wait 5 minutes.
- "You cannot request access": the nurse holds a package that conflicts. That is chapter 13, not a fault.

## Undo

Entra: the assignment > Remove. ServiceNow: close the request. Flags back to `false` by PR if you stop here.

# Systems connected to Entra ID

**Verdict.** Eleven integrations connect to Microsoft Entra ID in this lab. Seven ran in the tenant with evidence. Two ran in part: the HR source ran on ServiceNow only, and the Clinical Portal exists as an object with no recorded sign-in. Two are built and tested offline only. SAML 2.0 signs staff in to AWS and ServiceNow. OpenID Connect signs staff in to the Okta clinic org and to Clinic Lab Results. SCIM 2.0 and a provisioning connector create and switch off the accounts. The tenant ran from 2026-10-26 to 2026-11-26 (capture log E08).

Contoso Health is a made-up hospital. Every value below comes from the code or the capture log. Where the repo does not hold a value, this page says "not recorded".

Related: [BRD](brd.md) · [HLD](hld.md) · [delivery](delivery.md) · [UAT](uat/README.md) · [intake form](standards/app-onboarding-intake.md) · [architecture](architecture.md).

**Status words** (from [`architecture.md`](architecture.md)): **RAN · tenant** = ran in the Entra tenant, with a capture-log row. **RAN · ServiceNow** = ran on the ServiceNow instance, not in Entra. **BUILT** = code and offline tests, never applied. **DESIGNED** = written down only.

## SAML 2.0 and OpenID Connect in this lab

**SAML 2.0 in this lab**

- **AWS IAM Identity Center** (gallery app). Configured: Entity ID and two reply URLs, an Entra-minted signing certificate, NameID = UPN, a `Department` session tag, SP-initiated sign-on from My Apps. RAN · tenant (E22, E101). Broke and fixed: the access portal sent an ACS host that the app did not list (AADSTS50011); the app now lists both hosts (E101, PR #136). The first SCIM token was cut when copied (E23).
- **ServiceNow** (non-gallery app). Configured: Entity ID = the instance URL, reply URL `/navpage.do`, NameID = UPN in the format ServiceNow asks for, the ServiceNow Multi-Provider SSO identity-provider record. RAN · tenant (E57, E80, E83). Broke and fixed: the API-made identity-provider record had no SSO script (E80) and no link to the Entra signing certificate (E83); ServiceNow refused the SSO switch until an account-recovery user existed (E80).
- **Contoso Claims Viewer** (non-gallery app, the AD FS move). Configured: the same identifier and reply URL as the AD FS relying party, five AD FS claim rules converted to a claims-mapping policy and two app roles. BUILT (L10). No failure is recorded: it never ran against the tenant.
- **Clinic Billing** (still in Okta). The Okta side is a SAML app with signed responses and assertions (E115). The Entra side is not built.

**OpenID Connect in this lab**

- **okta-clinic-idp** (Entra is the identity provider for the clinic's Okta org). Configured: authorization code flow with a client secret held by Okta, one redirect URI, the `email` optional claim, the v1.0 endpoints. RAN · tenant (E58, E102). Broke and fixed: Okta sent a signed request object (AADSTS70013, PR #140), admin consent was missing (PR #152), the routing domain was wrong (PR #159), Okta JIT needed first and last names, and the v1.0 ID token had no `email` claim (PR #162). The v2.0 ID token carries no `amr`, so the lab uses v1.0 (E102).
- **Clinic Lab Results** (moved from Okta, wave 1). Configured: a public client, authorization code + PKCE, loopback redirect, no secret, and a separate API that Conditional Access policy CA061 targets. RAN · tenant (E184). Broke and fixed: Graph refused CA061 on a public client (error 1034 `PublicClientsAreUnsupported`); the fix split the app into a client and an API. CA061 then failed with `AppPrincipalObjectNotFound` until a 90-second replication wait was added ([`clinic_results.tf`](../terraform/modules/apps/clinic_results.tf) header).
- **Contoso Clinical Portal**. Configured: a web app with three app roles, a `Clinical.Read` scope, an app-assigned groups claim, implicit grants off. The object exists in the tenant (E22: a state import). No sign-in is recorded: the planned token capture E25 is not in the capture log.
- **guacamole-psm** (the PAM broker stand-in). Configured: `id_token` implicit flow, because Guacamole 1.6 asks for it. BUILT, not applied.

**Not user single sign-on.** The pipeline's GitHub Actions jobs sign in to Entra with GitHub's OpenID Connect token (workload identity federation, E01, E03). The lab operator gets an Entra token that AWS STS accepts (ADR 0024). These use OIDC tokens, but no person signs in. They are workload sign-ins. Do not count them as SSO apps. They are in a separate table [below](#workload-sign-ins-not-user-sso).

## The systems table

| # | System | Purpose | Sign-in protocol | Provisioning | Flow direction | Integration credential | Status | Code · evidence |
|---|---|---|---|---|---|---|---|---|
| 1 | HR: ServiceNow HR Service Delivery (`dev467702`) | Source of truth for hire, move, leave | None (HR staff sign in to ServiceNow) | API-driven inbound provisioning (SCIM `bulkUpload`) to on-premises AD | HR view → connector → `hr-feed` outbox → Entra provisioning → AD | Connector to ServiceNow: basic auth as `svc.hr-feed` (machine identity). Connector to Entra: HR-SYNC app, GitHub OIDC federated credential, no secret | RAN · ServiceNow (L11). The Entra leg ran in the tenant with the earlier HR sources (E121, E174-E177), not with ServiceNow HR | [`lab/hris`](../hris/README.md), [ADR 0038](adr/0038-servicenow-hr-service-delivery-as-the-hr-system.md), [ADR 0006](adr/0006-api-driven-inbound-provisioning-vs-workday-connector.md) |
| 2 | Active Directory (DC01) | Workforce accounts; hybrid apps | Kerberos/NTLM inside AD (not Entra SSO) | Microsoft Entra Cloud Sync, AD → Entra | AD → Entra | Cloud Sync agent with a gMSA ([`04-Install-CloudSyncAgent.ps1`](../scripts/dc/04-Install-CloudSyncAgent.ps1)); the agent was registered with a Hybrid Identity Administrator, removed after (E90) | RAN · tenant (E52, E174) | [ADR 0001](adr/0001-cloud-sync-vs-connect-sync.md) |
| 3 | AWS IAM Identity Center | Staff and admin access to the AWS account | SAML 2.0, SP-initiated | SCIM 2.0 (gallery connector) | Entra → AWS | SCIM bearer token from Key Vault (`aws-scim-token`) | RAN · tenant (E22, E23, E101, E96-E99) | [`main.tf`](../terraform/modules/apps/main.tf), [`lab/terraform/aws`](../terraform/aws/README.md), [ADR 0025](adr/0025-aws-admin-just-in-time-through-entra.md) |
| 4 | ServiceNow (sign-in) | Tickets, requests, approvals | SAML 2.0, SP-initiated | (row 5) | Entra → ServiceNow | Entra-minted SAML signing certificate | RAN · tenant on `dev459905` (E57, E80, E83). That instance was reclaimed; the walk-down rebuilds it on `dev467702` | [`servicenow.tf`](../terraform/modules/apps/servicenow.tf) |
| 5 | ServiceNow (accounts) | Create, update, switch off ServiceNow users | None (hidden app) | ServiceNow gallery connector (`ServiceNowOutDelta`) | Entra → ServiceNow | ServiceNow integration user and password, from Key Vault | RAN · tenant (E81-E84) | [`servicenow_provisioning.tf`](../terraform/modules/apps/servicenow_provisioning.tf) |
| 6 | ServiceNow (access fulfilment) | After a manager approves in ServiceNow, ask Entra ID Governance to add or remove an access package | None (app-only client credentials, OAuth 2.0) | None | ServiceNow → Entra | Certificate; ServiceNow signs a 5-minute client assertion; no Graph permission, one catalog role | RAN · tenant (E182; throwaway twin E170-E172) | [`servicenow_fulfilment.tf`](../terraform/modules/apps/servicenow_fulfilment.tf), [`lab/servicenow`](../servicenow/README.md) |
| 7 | Okta clinic org (`okta-clinic-idp`) | The acquired clinic's users sign in to Okta through Entra during coexistence | OpenID Connect, authorization code; Entra is the IdP, Okta the relying party | None (Okta JIT links the user by email) | Entra → Okta | Client secret, 180 days, held only in Okta, under an app-management exception for this one app | RAN · tenant (E58, E102) | [`okta.tf`](../terraform/modules/apps/okta.tf), [`lab/terraform/okta`](../terraform/okta/README.md), [ADR 0022](adr/0022-okta-coexistence-as-code.md) |
| 8 | Clinic Lab Results (+ its API) | The clinic's lab results viewer, moved off Okta | OpenID Connect, authorization code + PKCE, public client | None | Entra → app | None (public client) | RAN · tenant (E184) | [`clinic_results.tf`](../terraform/modules/apps/clinic_results.tf), [`lab/okta-migration`](../okta-migration/README.md) |
| 9 | Contoso Clinical Portal | Clinical app roles (Clinician, Pharmacist, Auditor) | OpenID Connect, authorization code (web) | None | Entra → app | Not recorded: no credential resource in the code | Object in the tenant (E22); sign-in not recorded (E25 planned) | [`main.tf`](../terraform/modules/apps/main.tf) section 3 |
| 10 | guacamole-psm (PAM broker stand-in) | Operators open recorded Tier-0 sessions | OpenID Connect, `id_token` implicit | None | Entra → app | None (no secret) | BUILT | [`guacamole.tf`](../terraform/modules/apps/guacamole.tf) |
| 11 | Contoso Claims Viewer (AD FS move) | The app that moves off AD FS | SAML 2.0, SP-initiated | None | Entra → app (after cut-over); AD FS → app (before) | Entra-minted SAML signing certificate | BUILT (L10). The AD FS side ran on DC01 (E140) | [`claims_viewer.tf`](../terraform/modules/apps/claims_viewer.tf), [`lab/adfs`](../adfs/README.md), [ADR 0009](adr/0009-adfs-to-entra-id-retirement-path.md) |

### Workload sign-ins (not user SSO)

| System | What signs in | Protocol | Credential | Status | Where |
|---|---|---|---|---|---|
| GitHub Actions → Entra (PLAN, APPLY, HR-SYNC, EVIDENCE apps) | The pipeline jobs | OIDC token from GitHub exchanged for an Entra access token (workload identity federation) | Federated credential, subject pinned to the repo and the branch or environment | RAN · tenant (E01, E03, E74) | [`2-oidc-trust.md`](../pipelines/docs/2-oidc-trust.md), [ADR 0004](adr/0004-pipeline-workload-identity-federation.md) |
| Lab operator → Entra → AWS STS | Unattended admin scripts | Entra token traded at AWS STS (web identity) | Certificate on the operator app | RAN · tenant (ADR 0024 status) | [`entra-operator.tf`](../terraform/aws/entra-operator.tf), [ADR 0024](adr/0024-lab-operator-workload-identity.md) |
| GitHub Actions → AWS | A read-only AWS role | GitHub OIDC token at AWS STS | None stored | BUILT, not applied in AWS | [`github-oidc.tf`](../terraform/aws/github-oidc.tf) |
| Entra logs → Log Analytics / Sentinel | Diagnostic settings | Not a sign-in | Not applicable | RAN · tenant (E07) | [`modules/entra-diagnostics`](../terraform/modules/entra-diagnostics) |

### Okta apps not yet connected to Entra (the migration backlog)

| App | Protocol in Okta | Wave | Blocker | Source |
|---|---|---|---|---|
| Clinic Billing | SAML 2.0, signed response and assertion, NameID `user.userName` as emailAddress, a `department` attribute | 2 | No billing service provider exists in the lab | [`tracker.md`](../okta-migration/tracker.md), [`clinic-apps.tf`](../terraform/okta/clinic-apps.tf) |
| Clinic Scheduling (legacy) | Bookmark (no SSO) | 2 | The vendor has no SSO; it becomes an Entra linked sign-on tile | [`tracker.md`](../okta-migration/tracker.md) |

## Integration records

Each record follows the [intake form](standards/app-onboarding-intake.md): first the requirements for the app (fields 1 to 12), then the protocol detail. The owners are scenario roles. In the lab, one person plays every role ([`STAND-INS.md`](STAND-INS.md)).

### 1. HR: ServiceNow HR Service Delivery → API-driven inbound provisioning

**Requirements (intake).** Business owner: HR (RACI "Worker record"). Data: PII (name, department, job, manager, dates); birthday and salary are refused to the connector (L11). Sign-in: not an Entra SSO app. Provisioning: API (field 6). Logging: the Entra provisioning log. Rollback: point the connector back at the fallback source (`sync.mjs --source orangehrm`, ADR 0038).

**Protocol detail.**

- **Endpoint.** Microsoft Graph `synchronizationJob: bulkUpload` on the job "Contoso HR Inbound Provisioning" (API2AD). The payload is SCIM bulk; the service answers 202 and processes the records later (Learn, "API-driven inbound provisioning concepts").
- **Who calls it.** HR-SYNC, an app with one federated credential: subject `repo:<owner>/<repo>:ref:refs/heads/hr-feed`. Permission: `SynchronizationData-User.Upload`, or `.OwnedBy` with `hr_sync_upload_scope = "owned"` ([`pipeline-identity/main.tf`](../terraform/modules/pipeline-identity/main.tf)). The lab operator is refused (403) because it lacks that permission (E120).
- **Attribute mapping.** SCIM `externalId`/`employeeNumber`, `department`, `title`, `manager.value`; the custom extension `urn:ietf:params:scim:schemas:extension:contoso:1.0:User` carries `hireDate` → `msDS-cloudExtensionAttribute1` → Cloud Sync → `employeeHireDate` ([`mock-hr/README.md`](../scripts/mock-hr/README.md)). The leave date goes `msDS-cloudExtensionAttribute2` → `EmployeeLeaveDateTime` (E179).
- **Matching rule.** `externalId` = the employee id. `userPrincipalName` and `sAMAccountName` apply only at object creation, so a name change renames nobody. These two settings are tenant steps marked "verify on the app" in that README.
- **Deprovisioning.** A leaver row sends `active:false`. AD disables the account and moves it to `OU=Disabled` (E52, E176).
- **Tested.** Hire, job change and leaver from ServiceNow HR to the feed (L11). The same Entra leg with OrangeHRM as the source: hire to AWS user in 45:51 (E174), job change (E175), leaver (E176). **Evidence:** L11, E174-E177.

### 2. AWS IAM Identity Center: SAML + SCIM

**Requirements (intake).** Business owner: not recorded (a scenario role). Data: internal (the lab account holds a test bucket). Sign-in: SAML (field 4). Local accounts: the AWS root only, not used for administration (ADR 0025). Provisioning: SCIM (field 6). Roles → groups: `App-AWS-IdentityCenter-Users` → `ViewOnlyAccess`; `PIM-AWS-Lab-Admins` → `LabAdministrator`, eligible-only (field 7). Review tier: T2 (the intake form's worked example). NHI: the SCIM token is a long-lived secret outside Entra, in the NHI register with an owner. Rollback: set the flags back to `false`; AWS keeps its users disabled, not deleted.

**Protocol detail.**

| Item | Value | Source |
|---|---|---|
| App | Gallery "AWS IAM Identity Center", `azuread_application_from_template` | `main.tf` |
| Entity ID (Identifier) | The AWS Issuer URL, pattern `https://<region>.signin.aws.amazon.com/platform/saml/<id>`. The live value is tenant data, not in the repo | `aws_saml_entity_id` |
| Reply URL (ACS) | Two hosts for the same id: `https://us-east-1.sso.signin.aws/platform/saml/acs/<id>` and `https://us-east-1.signin.aws/platform/saml/acs/<id>`. They replace the template's wildcard | `aws_saml_acs_urls`, E101 |
| Initiation | SP-initiated from the My Apps tile (Sign-on URL = the AWS access portal URL) | `aws_access_portal_url` |
| NameID | `userprincipalname`. AWS matches it against the SCIM `userName`. Format: not recorded (code says verify on first sign-in) | claims-mapping policy |
| Claims | The basic claim set, plus `https://aws.amazon.com/SAML/Attributes/AccessControl:Department` ← `user.department` (ABAC session tag) | `aws_abac_session_tags` |
| Signing certificate | Minted by Entra; the private key stays in Entra. End date 2027-04-20 ([`lab.tfvars`](../terraform/envs/dev/lab.tfvars)), inside the tenant's 180-day key-credential policy at creation (E22). Activation is a post-apply command. Entra mails 60, 30 and 7 days before expiry (Learn, "Tutorial: Manage federation certificates") | `main.tf`, README "Signing-certificate rotation" |
| Rotation | A coordinated change: activate the new certificate, then upload the new metadata to AWS at once | [`apps/README.md`](../terraform/modules/apps/README.md) |
| Assignment | Required. Two principals, each its own resource: the staff group and the PIM admin group | `main.tf` |
| SCIM mapping | The gallery connector's default mapping; `userName` ← `userPrincipalName`. The full mapping is not recorded in the repo | `main.tf` comments |
| SCIM matching | Not recorded beyond the default `userName` | |
| SCIM deprovisioning | Out of scope (unassigned, removed from the group or disabled) → AWS user `DISABLED` (E52, E99, E101) | |
| SCIM job | Created stopped; started by PR #78 after one provision-on-demand (E23) | |

**Tested.** Provision on demand: import, scope, match, create (E23). A staff sign-in from My Apps with password + authenticator code, ViewOnlyAccess, `AccessDenied` on `GetObject` (E101). A non-member refused at Entra (AADSTS50105, E101). Admin path: PIM activation → SCIM → `LabAdministrator`; access ends with the activation (E96-E99, E127). Leaver: HR to AWS disabled in 9 minutes (E52). **Evidence:** E22, E23, E52, E96-E99, E101.

### 3. ServiceNow: SAML sign-in

**Requirements (intake).** Business owner: not recorded (a scenario role; IAM Operations is the ServiceNow group, E170). Data: internal (tickets). Sign-in: SAML. Local accounts: one account-recovery user, `acr.breakglass`, with a password and an authenticator, in the operator's keychain (E80); field 5 asks for it in PAM, so this is a lab gap. Roles → groups: `App-ServiceNow-Users` only (field 7). Logging: the Entra sign-in log; ServiceNow's own log is not sent to the SIEM (field 11 gap, not recorded as an exception). Rollback: set `glide.authenticate.multisso.enabled` to `false`.

**Protocol detail.**

| Item | Value | Source |
|---|---|---|
| App | Non-gallery SAML app (template `8adf8e6e-67b2-4cf2-a259-e3dc5476c621`). The gallery template id was not published, so it was not guessed | `servicenow.tf` |
| Entity ID | `https://<instance>.service-now.com`, no trailing slash. Added after the service principal is in SAML mode (Learn, "Restrictions on identifier URIs of Microsoft Entra applications") | `servicenow.tf` |
| Reply URL (ACS) | `https://<instance>.service-now.com/navpage.do`, one URL, no wildcard | `servicenow.tf` |
| Initiation | SP-initiated: `.../login_with_sso.do?glide_sso_id=<sys_id>` | `servicenow_sso_sys_id` |
| NameID | `userprincipalname`; format `urn:oasis:names:tc:SAML:1.1:nameid-format:unspecified` (the ServiceNow IdP record asks for it); ServiceNow matches it to `user_name` | `servicenow.tf`, E57 |
| Claims | Basic claim set plus NameID. No transformation | claims-mapping policy |
| Signing certificate | Entra-minted, end date 2027-04-20. Its own date, so a ServiceNow rotation never forces an AWS change. ServiceNow's IdP record links it by thumbprint (E83) | `lab.tfvars`, E83 |
| Logout URL | Not managed (single logout not configured) | `servicenow.tf` |

**Tested.** `test-user-a` opened the one ServiceNow tile in My Apps, signed in through Entra (sign-in log error 0, CA success) and landed in her provisioned account. Non-member `test-user-b` was refused (AADSTS50105). The built-in admin's local UI sign-in was refused with SSO on. **Evidence:** E57, E80, E83.

### 4. ServiceNow: account provisioning

**Requirements (intake).** Provisioning: connector (field 6); the leaver path tested before go-live. Scope: the same group as sign-in, so sign-in and accounts never drift. NHI: the integration user has the `admin` role, because Microsoft's tutorial asks for it, and "web service access only".

**Protocol detail.**

- **App.** Gallery "ServiceNow" (template `0919fd62-4056-4151-83f7-7cfd3fade8e3`, read live 2026-11-05), hidden from My Apps (`HideApp`). Its wildcard reply URL is replaced by the instance URL.
- **Job.** `ServiceNowOutDelta`; credential keys `InstanceName`, `UserName`, `Password` (E81).
- **Attribute mapping.** `user_name` ← `userPrincipalName` (matching priority 1); `active` ← `Switch([IsSoftDeleted], , "False", "1", "True", "0")`; `manager` ← `[manager]` and `u_entra_object_id` ← `[objectId]` added by [`provisioning-mapping.py`](../servicenow/provisioning-mapping.py) (E170).
- **Matching rule.** `user_name` = UPN. The production target is the employee id or the Entra object id; that is DESIGNED ([`mock-hr/README.md`](../scripts/mock-hr/README.md)).
- **Deprovisioning.** Out of scope → `active = false`, `locked_out = true`. Not deleted.

**Tested.** Test Connection 204 (`validateCredentials`). Provision on demand created the group and `test-user-a`. A member disabled in Entra and a member removed from the group were each switched off in ServiceNow within about 10 seconds of an on-demand run. The first cycle created four more users with no errors. **Evidence:** E81, E82, E83, E84.

### 5. ServiceNow: access fulfilment to Entra ID Governance

**Requirements (intake).** Data: internal. NHI (field 10): a certificate, not a secret; no Graph permission; one role, "Access package assignment manager", on one catalog (Clinical). Residual risk: the role covers the whole catalog; it is in the risk register, bounded by incompatible packages and ticket numbers in each justification.

**Protocol detail.** OAuth 2.0 client credentials with a certificate. ServiceNow signs a 5-minute `client_assertion` JWT with a key that never leaves its key store. The token has no `roles` claim. The call is Graph `accessPackageAssignmentRequest` (`adminAdd`, `adminRemove`). Learn, "Create accessPackageAssignmentRequest": the catalog role is less privileged than `EntitlementManagement.ReadWrite.All`.

**Tested.** A nurse asked in the ServiceNow portal, her manager approved, Entra delivered the package in 3:22 and the ticket closed itself (E182). Entra refused an incompatible package (E172). **Evidence:** E170-E172, E182.

### 6. okta-clinic-idp: Entra as the OIDC identity provider for Okta

**Requirements (intake).** Business owner: the clinic (scenario). Sign-in: OIDC. Access: `App-Okta-Federation-Users` only. Conditional Access: the baseline (CA001 applied, E102). NHI: one client secret, 180 days, an exception to the "no new secrets" policy for this one app (E58; secrets register `okta-clinic-idp-client-secret`). Rollback: the Okta routing rule (one change, runbook Phase 1).

**Protocol detail.**

| Item | Value | Source |
|---|---|---|
| Flow | Authorization code with a client secret. Implicit grants off | `okta.tf` |
| Redirect URI | `https://<okta_org_domain>/oauth2/v1/authorize/callback`, one URI, https by construction | `okta.tf` |
| Scopes and consent | `openid`, `profile`, `email`, `User.Read`; admin consent granted after apply, so no user sees a prompt | E58 |
| Endpoints | v1.0: issuer `https://sts.windows.net/<tenant>/`, `/oauth2/authorize`, `/oauth2/token`, `/discovery/keys`. No userinfo (it refuses the v1.0 token) | `okta.tf` locals |
| Token Okta validates | The v1.0 ID token, against the JWKS. Okta reads its `amr` claim ("trust claims") to count Entra's MFA | E102 |
| Extra claim | `email` optional claim: Learn, "ID token claims reference", says email is present by default only for guests | `okta.tf` |
| App credential | Client secret, minted by a human, held only by Okta, never in Terraform state | ADR 0022 |

**Tested.** `test-user-b` typed her address at Okta, was routed to Entra, signed in with password + authenticator code, and Okta accepted Entra's MFA with no Okta factor enrolled. **Evidence:** E58, E102.

### 7. Clinic Lab Results: OIDC, moved from Okta (wave 1)

**Requirements (intake).** Business owner: Clinic lab manager; technical owner: Clinic IT lead (`waves.json`, shown in [`tracker.md`](../okta-migration/tracker.md)). Data: PHI (lab results). Sign-in: OIDC. Local accounts: none. Provisioning: none (the app reads only the ID token). Access: `App-ClinicResults-Users`, assigned membership; the Okta rule "login domain = contosohealthlab.com" is not copied, because after the acquisition it means every hospital user (E115). Conditional Access: CA061, MFA and sign-in every 8 hours, the rule the app had in Okta. NHI: none (public client). Rollback: `cutover.mjs rollback`.

**Protocol detail.**

| Item | Value | Source |
|---|---|---|
| Flow | Authorization code + PKCE (RFC 7636), loopback redirect (RFC 8252). No ROPC, no device code (`fallback_public_client_enabled = false`). Learn, "Microsoft identity platform and OAuth 2.0 authorization code flow": PKCE is recommended for all app types, and public clients must not use secrets or certificates | `clinic_results.tf` |
| Redirect URI | `http://localhost:8471/callback`, the same URI as the Okta app, so the cut-over changes only the IdP | `clinic_results_redirect_uris` |
| Scopes and consent | `openid`, `profile`, `email` (Graph, delegated) plus `Results.Read` on the API. Consent granted after apply; the API pre-authorizes the client | `clinic_results.tf` |
| Tokens the app validates | The ID token: signature against the IdP's keys, issuer, audience, expiry and nonce. A test passes only if an API token (`aud` = Clinic Lab Results API, `scp` = `Results.Read`) also arrived. After the cut-over the app refuses an Okta token | [`okta-migration/README.md`](../okta-migration/README.md), `tests/lib.test.mjs` |
| App credential | None | |
| Assignment | Required on the client and on the API | |

**Tested.** Pre-stage, staging test through Entra, cut-over in 30 s, rollback in 34 s, cut-over back in 26 s, each PASS. CA061 "success" on three sign-ins; one sign-in about one minute after CA061 appeared lists no CA061 entry (cause not verified). **Evidence:** E115, E184.

### 8. Contoso Clinical Portal: OIDC with app roles

**Requirements (intake).** Data: PHI (scenario). Roles → groups: `Clinician` ← All-Nurses; `Pharmacist` ← the pharmacy dispensing group; the same separation-of-duties pair as the access packages (`envs/dev/main.tf`). `Auditor` is defined but not granted in the code.

**Protocol detail.** Single tenant. Web platform, redirect `https://localhost:5001/signin-oidc` (a local sample; the lab hosts no portal). Authorization code; implicit grants off. Access token version 2. Groups claim = groups assigned to the app only. Optional claim `acct` (member or guest). App ID URI `api://<client id>`. Assignment required. The app's own credential: not recorded (the code makes none). Token validation in the app: not recorded (there is no app).

**Tested.** Mocked `terraform test` only ([`apps.tftest.hcl`](../terraform/modules/apps/tests/apps.tftest.hcl)). The object is in the tenant (E22). **Evidence:** E22; E25 (the token capture) is planned in [`evidence-capture-plan.md`](evidence-capture-plan.md), not done.

### 9. guacamole-psm: OIDC for the PAM broker stand-in

**Requirements (intake).** Data: Tier-0 sessions. Access: `PAM-Operators` only. Conditional Access: CA022 (admin strength for the PAM broker) per [`architecture.md`](architecture.md).

**Protocol detail.** Web platform, redirect `http://localhost:8081/guacamole/`. `id_token` implicit grant on, access-token implicit grant off (Guacamole 1.6 uses `response_type=id_token`). Groups claim = app-assigned groups. No secret. The `id_token` grants no API access.

**Tested.** Offline only. ADR 0036 replaced the Guacamole target with Azure Bastion. **Evidence:** none in the tenant.

### 10. Contoso Claims Viewer: SAML, moved from AD FS

**Requirements (intake).** Business owner: not recorded (a scenario role). Data: PII (UPN, mail, department, employee id). Sign-in: SAML. Roles → groups: `GRP-ClaimsViewer-Clinicians` → `ClaimsViewer.Clinician`, `GRP-ClaimsViewer-Admins` → `ClaimsViewer.Admin`, the same AD groups as the AD FS rules. Rollback: `cutover.sh adfs` (the relying party stays until decommission).

**Protocol detail.**

| Item | Value | Source |
|---|---|---|
| Entity ID | `urn:contoso:claims-viewer` (same as the AD FS relying party) | `claims_viewer.tf` |
| Reply URL (ACS) | `https://localhost:8443/simplesaml/module.php/saml/sp/saml2-acs.php/default-sp` (same as AD FS) | `claims_viewer.tf` |
| Initiation | SP-initiated from `https://localhost:8443/` | `claims_viewer.tf` |
| NameID | `userprincipalname`, format unspecified (the app's `NameIDPolicy`) | AD FS rule 2 |
| Claims | `upn`, `emailaddress`, `givenname`, `surname`, `urn:contoso:claims:department`, `urn:contoso:claims:employeeid`; `urn:contoso:claims:shortname` by `ExtractMailPrefix(userprincipalname)` (was the AD FS regex rule 4); role from app roles. Basic claim set off | `claims_viewer.tf` |
| Why its own certificate | Learn, "Claims customization": the restricted `upn` and `role` claim types "aren't restricted if you have a custom signing key". `acceptMappedClaims` is not used | `claims_viewer.tf` |
| Signing certificate | Entra-minted, end date 2027-04-20 | `lab.tfvars` |

**Tested.** `compare_claims.py` 7/7 unit tests; `claims_viewer.tftest.hcl` 4/4; the app container sent an unauthenticated request to Entra's SAML endpoint with the right issuer, reply URL and `NameIDPolicy` (HTTP 303). No Entra sign-in. AD FS side: 5 sign-ins with "before" claims, `signatureValid: true` (E140). **Evidence:** E140, L10.

## What the repo does not record

- The live Entity IDs, ACS ids, client ids and certificate thumbprints. They are tenant data, kept out of the public repo on purpose (`terraform.tfvars`, `TF_VAR_`).
- The AWS SCIM attribute mapping beyond `userName` ← UPN, and its matching attribute.
- The NameID format AWS received on a real sign-in.
- Named business owners per app. The roles are scenario roles; one person plays them.
- The Clinical Portal's credential, its token validation, and any user sign-in (E25 was never captured).
- Any SAML signing-certificate rotation that ran.
- ServiceNow app audit logs in the SIEM.

# High-Level Design (HLD): Contoso Health identity platform

| | |
|---|---|
| Scope | Contoso Health, a made-up 5,000-user hospital (lab scenario) |
| Status | v1.0, 2026-12-05. Describes what the code builds; status per element is from the capture log |
| Requirements | [BRD](brd.md) (BR-01 to BR-24) |
| Detail | [Systems connected to Entra ID](integrations.md) · [architecture map](architecture.md) · [ADRs](adr/README.md) · [delivery](delivery.md) |

**Verdict.** Microsoft Entra ID is the one identity plane. HR feeds it through Active Directory. It signs staff in to every app with SAML 2.0 or OpenID Connect, creates their app accounts with SCIM or a connector, and gives admin rights only for a set time through PIM. Every change is Terraform through a pull request. The design has 20 elements (H-01 to H-20), each traced to the BRD.

## 1. Context view

Who and what is outside the platform, and the direction of each flow.

```mermaid
flowchart LR
  HRSYS["ServiceNow HR Service Delivery<br/>(HR system of record)"]
  GH["GitHub<br/>(code, pull requests, Actions)"]
  STAFF["Staff and clinicians"]
  ADMINS["Admins"]
  CLINIC["Acquired clinic users"]
  subgraph PLATFORM["Contoso Health identity platform"]
    ENTRA["Microsoft Entra ID"]
  end
  AWS["AWS IAM Identity Center"]
  SNOW["ServiceNow ITSM"]
  OKTA["Okta clinic org"]
  CLINICAPP["Clinic Lab Results"]
  SIEM["Microsoft Sentinel and Splunk"]
  AUDIT["Internal audit"]

  HRSYS -- "worker records (SCIM bulkUpload)" --> ENTRA
  GH -- "Terraform apply (OIDC workload sign-in)" --> ENTRA
  STAFF -- "sign-in, MFA, passkey" --> ENTRA
  ADMINS -- "PIM activation" --> ENTRA
  CLINIC -- "sign-in through Okta routing" --> OKTA
  OKTA -- "OIDC authorization code" --> ENTRA
  ENTRA -- "SAML 2.0 + SCIM 2.0" --> AWS
  ENTRA -- "SAML 2.0 + connector" --> SNOW
  SNOW -- "access package requests (app-only, certificate)" --> ENTRA
  ENTRA -- "OIDC + PKCE" --> CLINICAPP
  ENTRA -- "sign-in and audit logs" --> SIEM
  SIEM -- "evidence pack" --> AUDIT
```

## 2. Component view

The components inside the platform, grouped by layer. Each box names its HLD element.

```mermaid
flowchart TB
  subgraph SOURCE["Source layer"]
    H01["H-01 HR connector<br/>lab/hris"]
    H02["H-02 API-driven inbound provisioning<br/>to AD"]
    H03["H-03 AD DS on DC01<br/>+ Cloud Sync"]
  end
  subgraph CORE["Entra ID core"]
    H04["H-04 Groups and dynamic rules"]
    H05["H-05 Entitlement management<br/>access packages, SoD, reviews"]
    H06["H-06 Lifecycle Workflows<br/>joiner, leaver"]
    H07["H-07 Conditional Access<br/>CA001-CA061"]
    H08["H-08 Authentication methods<br/>passkeys, TAP"]
    H09["H-09 PIM for Groups<br/>tiers, approval"]
    H10["H-10 Break-glass accounts"]
  end
  subgraph APPS["Application layer"]
    H11["H-11 SAML apps<br/>AWS, ServiceNow, Claims Viewer"]
    H12["H-12 OIDC apps<br/>okta-clinic-idp, Clinic Lab Results,<br/>Clinical Portal, guacamole-psm"]
    H13["H-13 Outbound provisioning<br/>SCIM to AWS, connector to ServiceNow"]
    H14["H-14 ServiceNow fulfilment app<br/>certificate, catalog role"]
  end
  subgraph PRIV["Privileged layer"]
    H15["H-15 Key Vault, Bastion recording,<br/>Windows LAPS"]
  end
  subgraph OPS["Operations layer"]
    H16["H-16 Sentinel rules, playbooks,<br/>Splunk"]
    H17["H-17 Evidence pack,<br/>WORM store"]
    H18["H-18 Pipeline: PLAN, APPLY,<br/>federated credentials"]
    H19["H-19 NHI inventory and<br/>app management policy"]
  end
  H20["H-20 Migration tooling<br/>lab/okta-migration, lab/adfs"]

  H01 --> H02 --> H03 --> H04
  H04 --> H05
  H04 --> H06
  H05 --> H11
  H05 --> H12
  H05 --> H13
  H14 --> H05
  H07 --> H11
  H07 --> H12
  H09 --> H13
  H18 --> CORE
  H18 --> APPS
  CORE --> H16
  H16 --> H17
  H20 --> H12
  H20 --> H11
```

## 3. Identity flows

### 3.1 Hire, job change and leaver

```mermaid
sequenceDiagram
  autonumber
  participant HR as ServiceNow HR
  participant C as Connector (svc.hr-feed)
  participant GH as hr-feed outbox + HR-SYNC
  participant P as Entra provisioning
  participant AD as AD (DC01)
  participant CS as Cloud Sync
  participant E as Entra ID
  participant APP as AWS and ServiceNow
  HR->>C: HR profile and primary job saved
  C->>GH: commit changed worker row (every 60 s)
  GH->>P: bulkUpload, SCIM (GitHub OIDC, no secret)
  P->>AD: create, update or disable (active:false)
  AD->>CS: change
  CS->>E: user created, updated or disabled
  E->>E: dynamic groups, auto-assigned package, Lifecycle Workflow
  E->>APP: SCIM / connector: create or switch off
```

Hire: E174 (OrangeHRM source). Job change: E175. Leaver: E52, E176, E187. ServiceNow HR leg: L11. Mover rules: BR-02.

### 3.2 Sign-in: SAML 2.0, SP-initiated (AWS, ServiceNow)

```mermaid
sequenceDiagram
  autonumber
  participant U as User browser
  participant SP as App (service provider)
  participant E as Entra ID
  U->>SP: open the app (My Apps tile = Sign-on URL)
  SP->>U: redirect with AuthnRequest (Issuer = Entity ID, ACS URL)
  U->>E: AuthnRequest
  E->>E: assignment required? Conditional Access, MFA
  E->>U: signed SAML response, NameID = UPN
  U->>SP: POST to the listed ACS URL only
  SP->>SP: check signature against Entra metadata, match NameID to the account
```

An ACS URL that is not listed fails with AADSTS50011 (E101). An unassigned user fails with AADSTS50105 (E83, E101).

### 3.3 Sign-in: OpenID Connect, authorization code + PKCE (Clinic Lab Results)

```mermaid
sequenceDiagram
  autonumber
  participant U as Clinician browser
  participant A as Clinic Lab Results (public client)
  participant E as Entra ID
  participant API as Clinic Lab Results API
  A->>U: redirect to /authorize (code_challenge, nonce, openid + Results.Read)
  U->>E: sign in, CA061 is evaluated for the API
  E->>U: code to http://localhost:8471/callback
  U->>A: code
  A->>E: /token with code_verifier (no secret)
  E->>A: ID token + access token (aud = API, scp = Results.Read)
  A->>A: check ID token signature, issuer, audience, expiry, nonce
```

Measured: E184.

### 3.4 Privileged access

```mermaid
sequenceDiagram
  autonumber
  participant ADM as Admin (eligible only)
  participant PIM as Entra PIM for Groups
  participant G as PIM group
  participant AWS as AWS IAM Identity Center
  ADM->>PIM: activate, with reason (passkey, MFA)
  PIM->>G: add member for 1 to 8 hours (Tier 0: approval)
  G->>AWS: SCIM adds the user to the admin group
  ADM->>AWS: SAML sign-in, LabAdministrator
  PIM->>G: activation ends, member removed
  G->>AWS: SCIM disables the user
```

Measured: E96-E99, E104, E127.

### 3.5 Detection and response

```mermaid
sequenceDiagram
  autonumber
  participant E as Entra and DC01 logs
  participant S as Sentinel (rules as code)
  participant PB as Playbooks (Logic Apps)
  participant T as Teams approver
  participant SN as ServiceNow
  E->>S: SigninLogs, AuditLogs, SecurityEvent
  S->>S: rule fires, incident
  S->>PB: automation rule
  PB->>SN: incident ticket
  PB->>T: card: Contain or Reject
  T->>PB: Contain (listed approver only)
  PB->>E: revoke sessions, confirm compromised, disable cloud-only user
```

Measured: E40b, E41, E41a.

### 3.6 Change through the pipeline

```mermaid
sequenceDiagram
  autonumber
  participant ENG as Engineer
  participant GH as GitHub pull request
  participant PLAN as PLAN identity (read-only)
  participant OWN as Code owner
  participant APPLY as APPLY identity (prod environment)
  participant E as Entra and Azure
  ENG->>GH: branch, commit, PR
  GH->>PLAN: plan + Checkov + TruffleHog + mocked tests (OIDC)
  PLAN->>GH: plan comment
  OWN->>GH: approve
  GH->>APPLY: deploy job (OIDC, subject environment:prod)
  APPLY->>E: terraform apply
```

Measured: E01, E02, E03. Detail: [`lab/pipelines`](../pipelines/README.md).

## 4. Trust boundaries

```mermaid
flowchart LR
  subgraph TB1["Boundary 1: Entra tenant (Tier 0)"]
    ENTRA["Entra ID, PIM, CA"]
    BG["Break-glass accounts"]
  end
  subgraph TB2["Boundary 2: on-premises AD (Tier 0)"]
    DC["DC01, Cloud Sync agent, AD FS"]
  end
  subgraph TB3["Boundary 3: SaaS and cloud apps"]
    AWS["AWS"]
    SNOW["ServiceNow"]
    OKTA["Okta"]
  end
  subgraph TB4["Boundary 4: delivery"]
    GH["GitHub Actions"]
  end
  subgraph TB5["Boundary 5: HR"]
    HR["ServiceNow HR"]
  end
  HR -- "least-data view, machine user" --> GH
  GH -- "federated credential, subject-pinned" --> ENTRA
  ENTRA -- "signed assertions and tokens" --> TB3
  ENTRA -- "SCIM token / integration user from Key Vault" --> TB3
  DC -- "Cloud Sync, gMSA" --> ENTRA
  SNOW -- "certificate, one catalog role" --> ENTRA
```

| Boundary | What crosses it | Control | Decision |
|---|---|---|---|
| HR → delivery | 8 HR fields per worker | One view, a machine role; birthday and salary refused (L11) | ADR 0038 |
| Delivery → Entra | A Terraform apply; an HR upload | Federated credential pinned to repo and environment or branch; no secret (E03) | ADR 0004, 0005 |
| Entra → apps | Signed SAML assertions and OIDC tokens | Assignment required; one listed reply URL per app; no wildcard | ADR 0022, 0025 |
| Entra → apps (accounts) | SCIM and connector calls | Token and password from Key Vault, written once, then ignored by Terraform | modules/apps README |
| ServiceNow → Entra | Access package requests | Certificate, no Graph permission, one catalog role | `servicenow_fulfilment.tf` |
| AD → Entra | Users and groups | Cloud Sync agent with a gMSA; no standing hybrid admin (E90) | ADR 0001 |
| Okta → Entra (coexistence) | Clinic sign-ins | Entra is the IdP; one client secret held by Okta | ADR 0022 |

## 5. Design decisions

| Choice | Chosen | Rejected | ADR |
|---|---|---|---|
| AD to Entra sync | Cloud Sync | Connect Sync | [0001](adr/0001-cloud-sync-vs-connect-sync.md) |
| HR to AD | API-driven inbound provisioning | Workday gallery connector | [0006](adr/0006-api-driven-inbound-provisioning-vs-workday-connector.md) |
| HR system in the lab | ServiceNow HR Service Delivery | OrangeHRM, a home-made form, Workday tenant | [0038](adr/0038-servicenow-hr-service-delivery-as-the-hr-system.md) |
| Privileged access | PIM for Groups, expiring eligibility | Direct role eligibility, standing roles | [0002](adr/0002-pim-for-groups-vs-direct-role-eligibility.md), [0020](adr/0020-pim-activation-design.md) |
| Break-glass | Two accounts out of every policy, alarmed | One account; no exclusion | [0003](adr/0003-ca-exclusions-and-break-glass.md) |
| Passwordless | Passkey profiles; phone methods retired | SMS and voice kept | [0016](adr/0016-passkey-profiles-and-phone-method-retirement.md) |
| Pipeline sign-in | Workload identity federation | Client secret in GitHub | [0004](adr/0004-pipeline-workload-identity-federation.md) |
| AWS admin | PIM group → SCIM → permission set | Root, IAM users | [0025](adr/0025-aws-admin-just-in-time-through-entra.md) |
| Okta move | Coexistence as code, app by app | Big-bang cut-over; Okta federating Entra | [0022](adr/0022-okta-coexistence-as-code.md) |
| AD FS | Move apps one by one, then remove AD FS | Keep AD FS | [0009](adr/0009-adfs-to-entra-id-retirement-path.md) |
| PAM | Microsoft-native (Key Vault, Bastion, LAPS, PIM) | CyberArk, Vault stand-ins | [0036](adr/0036-microsoft-native-pam.md) |
| Review policy | Risk tiers; no removal on silence for birthright clinical | One policy for all | [0012](adr/0012-access-review-no-response-and-clinical-lockout.md) |
| Containment | Approval in Teams before any action | Fully automatic | [0017](adr/0017-approval-gated-identity-containment.md) |
| Shared clinical stations | Per-person key, CA060 | Shared account | [0014](adr/0014-shared-clinical-workstation-authentication.md) |
| Leaver packages | Logic App with an app-only permission | Manual removal | [0029](adr/0029-leaver-removes-birthright-packages-through-a-logic-app.md), [0037](adr/0037-leaver-logic-app-needs-an-app-only-graph-permission.md) |

The SAML and OIDC choices per app (gallery or non-gallery, public or confidential client) are in the [integration records](integrations.md#integration-records).

## 6. Non-functional design

| Area | Design | Evidence or limit |
|---|---|---|
| Availability and recovery | Two break-glass accounts outside every policy, with a 90-day drill. Every app change is a flag in code; rollback = set the flag back by PR. Migrations keep the old IdP: Okta app hidden but assigned; AD FS relying party kept until the quiet-period gate | E49; E184 (rollback 34 s); [`lab/adfs`](../adfs/README.md) step 9 |
| Conditional Access recovery | Report-only first; one policy per PR; a restore drill script | `Invoke-CaRestoreDrill.ps1` BUILT, not drawn ([`architecture.md`](architecture.md)) |
| Security | Assignment required on every app; no wildcard reply URL; certificates over secrets; one secret under an exception; Tier-0 Graph permissions need a risk acceptance | [`integrations.md`](integrations.md); ADR 0005; E21, E58 |
| Audit | Entra logs to Log Analytics; hashed evidence pack to a write-once store; capture log append-only | E07, E74; [`evidence/README.md`](../evidence/README.md) |
| Cost | Microsoft licensing per capability in [`ciso-brief.md`](ciso-brief.md); walk-down budget about $30 | [`RUN-PLAN.md`](../../demo/walkdown/RUN-PLAN.md) |
| Performance (measured) | HR to AWS user 45:51 (E174); leaver HR to AWS 9 min (E52); ServiceNow request to delivery 3:22 (E182) | Cloud Sync cycle about 20 min dominates |
| Lab limits | One tenant; trials ended 2026-11-26; one operator; no real users; free-tier Okta and ServiceNow; Azure subscription disabled after the trial | [`STAND-INS.md`](STAND-INS.md); [`risk-register.md`](risk-register.md) R07, R08 |

## 7. Trace: HLD element to BRD requirement

| Element | What | BRD | Status |
|---|---|---|---|
| H-01 | HR connector, one least-data view | BR-01, BR-02, BR-03 | RAN · ServiceNow (L11) |
| H-02 | API-driven inbound provisioning to AD | BR-01, BR-03 | RAN · tenant (E174) |
| H-03 | AD DS + Cloud Sync | BR-01, BR-03 | RAN · tenant (E52) |
| H-04 | Groups and dynamic rules | BR-01, BR-02, BR-19 | RAN · tenant (E175) |
| H-05 | Entitlement management, SoD, reviews | BR-02, BR-04, BR-05, BR-06 | RAN · tenant (E92, E39c, E110) |
| H-06 | Lifecycle Workflows | BR-01, BR-03 | RAN · tenant (E91, E187) |
| H-07 | Conditional Access as code | BR-07, BR-08, BR-09, BR-18 | RAN · tenant (E11b, E184) |
| H-08 | Authentication methods, passkeys, TAP | BR-08 | RAN · tenant for admins (E11c) |
| H-09 | PIM for Groups | BR-11 | RAN · tenant (E104, E96-E99) |
| H-10 | Break-glass | BR-10 | RAN · tenant (E49) |
| H-11 | SAML apps | BR-13, BR-20 | AWS, ServiceNow RAN · tenant (E22, E83); Claims Viewer BUILT (L10) |
| H-12 | OIDC apps | BR-13, BR-17, BR-18 | okta-clinic-idp, Clinic Lab Results RAN · tenant (E102, E184); Clinical Portal, guacamole-psm BUILT |
| H-13 | Outbound provisioning | BR-03, BR-14 | RAN · tenant (E23, E82-E84) |
| H-14 | ServiceNow fulfilment app | BR-04, BR-15 | RAN · tenant (E182) |
| H-15 | Key Vault, Bastion recording, LAPS | BR-12 | RAN · tenant (E133, E186) |
| H-16 | Detection and response | BR-23 | RAN · tenant (E40b, E41) |
| H-17 | Evidence pack, WORM store | BR-24 | RAN · tenant (E74) |
| H-18 | Pipeline identities | BR-09, BR-16, BR-22 | RAN · tenant (E01, E03) |
| H-19 | NHI inventory, app management policy | BR-16 | RAN · tenant (E21, E70a) |
| H-20 | Migration tooling and UAT | BR-17 to BR-21 | Okta wave 1 RAN · tenant (E184); AD FS BUILT |

# Business Requirements Document (BRD): Contoso Health identity platform

| | |
|---|---|
| Scope | Contoso Health, a made-up 5,000-user hospital (lab scenario). Not a real employer |
| Status | v1.0, 2026-12-05. Written after the first tenant run (2026-10-26 to 2026-11-26, capture log E08) |
| Author and every role | The repository maintainer. In the lab one person plays every role ([`STAND-INS.md`](STAND-INS.md)) |
| Related | [HLD](hld.md) · [systems connected to Entra ID](integrations.md) · [delivery](delivery.md) · [UAT](uat/README.md) · [project coordination](project-coordination.md) |

**Verdict.** The lab states 24 business requirements in five sets. 17 are met with tenant evidence. 5 are met in part. 2 are open. Each requirement names where it came from: the scenario, a law or standard, the lab's intake form, or a problem found while building. Nobody was interviewed. No real person signed anything.

## 1. Purpose and business problem

The hospital needs one identity platform that gives the right access on day one, removes it on the last day, and proves both to an auditor.

The scenario names the problems ([`ciso-brief.md`](ciso-brief.md), "The problem"; [`target-state.md`](target-state.md), "Scenario baseline"):

- Admin rights are granted and never expire.
- Leavers depend on tickets.
- Clinicians collect access as they move between units.
- An acquired clinic runs a separate Okta tenant.
- One app still signs in through AD FS.
- SaaS (ServiceNow) and cloud (AWS) access is managed app by app.

## 2. Scope

**In scope.**

- Workforce identity from HR to Active Directory to Entra ID (joiner, mover, leaver).
- Two security product roll-outs: phishing-resistant sign-in with Conditional Access, and privileged access with PIM.
- Single sign-on and provisioning for AWS IAM Identity Center and ServiceNow.
- Two enterprise application migrations: the clinic's three Okta apps, and one AD FS app.
- Access governance, detection, audit evidence, and change through a pipeline.

**Out of scope.** Global Secure Access, Verified ID, CIEM ([ADR 0011](adr/0011-out-of-scope-global-secure-access-verified-id-ciem.md)). Patients and other external users. Physical security. A HIPAA risk analysis of all ePHI systems ([`compliance-crosswalk.md`](compliance-crosswalk.md), "Known gaps").

## 3. Stakeholders and what each one needs

These are roles in the scenario, taken from [`standards/raci.md`](standards/raci.md) and the Okta tracker. They are not real people.

| Role | Needs | Requirements |
|---|---|---|
| CISO | No standing admin; a phishing-resistant path for admins; risk acceptance in writing; one-page status | BR-07 to BR-12, BR-22 |
| HR (People Operations) | HR is the only place a hire, move or leave is typed. No second system to update | BR-01 to BR-03 |
| Nurse manager (Clinical Operations) | A nurse works on day one; a float nurse gets ICU access fast; nobody is locked out mid-shift | BR-02, BR-04, BR-06 |
| Service desk | Few password calls; a safe way to reset MFA; tickets carry the reason for every admin action | BR-08, BR-10, BR-15 |
| IT operations / IAM Engineering | Every change in code, reviewed, with no stored pipeline secret; one way to onboard an app | BR-13, BR-14, BR-16, BR-21 |
| Security operations (SOC) | Identity alarms that fire, and a contain action with a human approval | BR-23 |
| Internal audit | Evidence that a reviewer can check without screenshots; access reviews; separation of duties | BR-05, BR-06, BR-24 |
| App owners (AWS, ServiceNow) | SSO, accounts created and removed for them, an owner sign-off before go-live | BR-13 to BR-16 |
| Owners of the acquired clinic's apps (lab manager, revenue-cycle manager, operations manager) | Their apps keep working through the move; a way back if the move fails; they test before cut-over | BR-17 to BR-20 |

## 4. How the requirements were gathered

**What really happened.** Contoso Health is made up. Nobody was interviewed and no workshop took place. Each requirement has one or more of these sources, named in its row:

| Code | Source | Example |
|---|---|---|
| **S** | The scenario documents | [`ciso-brief.md`](ciso-brief.md), [`target-state.md`](target-state.md), [`okta-migration-runbook.md`](okta-migration-runbook.md) |
| **L** | A named law or standard, cited by section through [`compliance-crosswalk.md`](compliance-crosswalk.md) | HIPAA Security Rule 45 CFR §164.312(d); NIST SP 800-53 Rev 5 AC-2; NIST SP 800-63B-4 and 800-63C-4 |
| **M** | Microsoft's documented guidance, by page title | "Manage emergency access accounts in Microsoft Entra ID"; the SMS and voice retirement dates in [`passwordless-rollout-plan.md`](passwordless-rollout-plan.md) |
| **I** | The lab's own standards and intake form | [`standards/app-onboarding-intake.md`](standards/app-onboarding-intake.md), [`standards/iam-standard.md`](standards/iam-standard.md) §3 targets |
| **F** | A problem found while building | [`field-notes.md`](field-notes.md), or a fix named in a capture-log row |

### The instruments

**(a) Enterprise application migrations and new apps: the intake form.** Each app gets the 12 fields of [`app-onboarding-intake.md`](standards/app-onboarding-intake.md): owners, data class, sign-in protocol, local accounts, provisioning, roles to groups, review tier, Conditional Access, non-human identities, logging, rollback. The filled records are in [`integrations.md`](integrations.md), "Integration records". In the walk-down the owner fills the form again as a Jira ticket for each app (tickets `I03`, `I04`, `I22`, `I23` in [`jira-tickets.csv`](../../demo/walkdown/jira-tickets.csv)).

**(b) Security product roll-outs: a question list per role.** The roll-outs are phishing-resistant sign-in with Conditional Access, and privileged access with PIM. The list below is the instrument. In the lab, the answers came from the documents named in the last column, not from people.

| Role | Questions | Where the lab's answer is |
|---|---|---|
| CISO | Which admins must use a phishing-resistant method, and by when? Which risk do you accept until then? Who approves a Tier-0 activation? | [`passwordless-rollout-plan.md`](passwordless-rollout-plan.md) "Decision"; [ADR 0005](adr/0005-risk-acceptance-apply-identity-tier0.md); [ADR 0020](adr/0020-pim-activation-design.md) |
| Nurse manager | Which units share workstations? Can a nurse carry a key on shift? What happens if a nurse is blocked at 3 a.m.? | [ADR 0014](adr/0014-shared-clinical-workstation-authentication.md); [`passwordless-rollout-plan.md`](passwordless-rollout-plan.md) "Phases" |
| Service desk | How do you check a caller before you issue a Temporary Access Pass? How many MFA resets a week? | [`runbooks/help-desk-identity-verification.md`](runbooks/help-desk-identity-verification.md); the reset count is not recorded |
| IT operations | Which admin roles exist, who holds them, for how long? Which legacy sign-ins must keep working? | [ADR 0002](adr/0002-pim-for-groups-vs-direct-role-eligibility.md); [`standards/privileged-access-standard.md`](standards/privileged-access-standard.md) |
| Internal audit | What proves MFA is enforced and admins are eligible only? How long must the evidence stay? | [`compliance-crosswalk.md`](compliance-crosswalk.md) §2, §3, §10; [ADR 0035](adr/0035-log-retention.md) |
| Vendors (product fit) | Does the product need an agent, a vault, a licence per user? | [`vendor-evaluation.md`](vendor-evaluation.md), [ADR 0036](adr/0036-microsoft-native-pam.md) |

**In a real project.** The same two instruments apply. For each app I would interview the business owner (who uses it, what data, what happens if it is down) and the technical owner (protocol, certificates, local accounts, how accounts are made today), with the intake form as the agenda. For a product roll-out I would run the question list above with each role, one session each, and with a sample of end users per persona (an ICU nurse, a pharmacist, a service-desk analyst). I would write each answer as a requirement with a source line naming the person and the date, and get each owner to sign the BRD section that is theirs. None of that happened in this lab.

## 5. Business requirements

**Priority:** M = must, S = should. **Status:** Met = the acceptance criterion is met with tenant evidence; Part = some of it; Open = not met. Chapter numbers are the [README](../../README.md) chapters. Tests are paths in this repo.

### Set A. Identity lifecycle

| ID | Requirement | P | Source | Acceptance criterion | Chapter · decision · test · evidence | Status |
|---|---|---|---|---|---|---|
| BR-01 | A hire typed in HR creates the AD and Entra accounts with no IT ticket and no password set by a person | M | S (ciso-brief); L HIPAA §164.308(a)(3)(ii)(B), NIST AC-2; I iam-standard §3 | The hire reaches Entra and the birthright package with no hand step; the record shows each timestamp | Ch 1, 2, 3 · [ADR 0006](adr/0006-api-driven-inbound-provisioning-vs-workday-connector.md), [0038](adr/0038-servicenow-hr-service-delivery-as-the-hr-system.md) · `lab/scripts/powershell/tests/HrFeedPipeline.Tests.ps1`, `lab/hris/connector/tests/` · E174, L11 | Part: met with the earlier HR source (E174); ServiceNow HR to Entra not run (L11) |
| BR-02 | A mover loses old requested access within 24 h and birthright clinical access after a 72-hour grace | M | I iam-standard §3; L HIPAA §164.308(a)(4)(ii)(C), NIST PS-5; S (clinicians collect access) | Old group and package gone; new package delivered by its rule | Ch 5 · [ADR 0012](adr/0012-access-review-no-response-and-clinical-lockout.md) · `03-Mover.Tests.ps1` · E52, E175 | Met |
| BR-03 | A planned leaver is disabled within 60 min of the HR termination; SaaS accounts within 4 h | M | I iam-standard §3; L HIPAA §164.308(a)(3)(ii)(C), NIST PS-4 | Timed run: AD, Entra, AWS and ServiceNow disabled inside the targets | Ch 6 · [ADR 0029](adr/0029-leaver-removes-birthright-packages-through-a-logic-app.md), [0037](adr/0037-leaver-logic-app-needs-an-app-only-graph-permission.md) · `04-Leaver.Tests.ps1`, `leaver_extension.tftest.hcl` · E52 (AD 7 s, Entra under 3 min, AWS 9 min), E83, E187 | Met |
| BR-04 | A worker requests extra access with a reason; the manager approves; access expires | M | I iam-standard §3 (approval in 2 business days, request expires after 14 days, 180-day expiry); S (float nurses) | Request, approval and delivery in the audit log; end date 180 days out | Ch 4 · ADR 0012 · `entitlement/tests/governance.tftest.hcl`, `apps/tests/servicenow_fulfilment.tftest.hcl` · E92, E182 | Met |
| BR-05 | An incompatible pair of packages cannot be held together | M | L NIST AC-5, HIPAA §164.308(a)(4)(ii)(B); I raci "SoD rules" | Entra refuses the second package | Ch 13 · `lab/iga/sod-rules.json` · `Set-IncompatibleAccessPackages.Tests.ps1` · E39c, E172 | Met (preventive) |
| BR-06 | Access is reviewed by risk tier; birthright clinical access is never removed on reviewer silence | M | S (lock-out risk); L HIPAA §164.308(a)(4)(ii)(C), NIST AC-2(j) | Every tier configured in the tenant | Ch 13 · ADR 0012 · `governance.tftest.hcl` · E110 | Part: tiers on (E110); no completed tenant campaign recorded (the midPoint harness ran, L01) |

### Set B. Security product roll-out (duty: phishing-resistant sign-in, Conditional Access, PIM)

| ID | Requirement | P | Source | Acceptance criterion | Chapter · decision · test · evidence | Status |
|---|---|---|---|---|---|---|
| BR-07 | Every workforce sign-in needs MFA | M | L HIPAA §164.312(d), NIST IA-2(1)/(2) | 100% of users under an enforced MFA policy | Ch 7 · [ADR 0003](adr/0003-ca-exclusions-and-break-glass.md) · `conditional-access/tests/ca009_ca010_baseline.tftest.hcl` · E11b (0% → 100%), E72 | Met |
| BR-08 | Admins sign in with a phishing-resistant method; the workforce follows by persona, pilot first | M | L NIST SP 800-63B-4 AAL3 (crosswalk §17); M SMS and voice retirement (passwordless plan) | Admin passkeys registered and used; CA002 and CA021 enforced; workforce phases pass their exit criteria | Ch 7, 9 · [ADR 0016](adr/0016-passkey-profiles-and-phone-method-retirement.md) · `ca008_phishing_resistant.tftest.hcl`, `ca002_ca020_ca021_admins.tftest.hcl`, `Set-AuthenticationMethodsPolicy.Tests.ps1` · E11c, E11d, E104 | Part: admin passkeys work (E11c, E104); CA002 and CA021 stayed report-only (chapter 7: 12 policies, 10 enforced); workforce phases not run |
| BR-09 | Conditional Access changes start report-only and graduate one policy per reviewed change | M | I [`conditional-access-design-principles.md`](standards/conditional-access-design-principles.md); I raci (CISO accountable for graduation) | Each policy lands report-only; graduation is its own PR | Ch 7, 19 · ADR 0003 · `conditional-access/tests/` · chapter 7 | Met |
| BR-10 | Two break-glass accounts sit outside every policy, alarm on use, and are drilled | M | M "Manage emergency access accounts in Microsoft Entra ID"; S | Drill: every policy excludes them, passkey sign-in works, an incident opens | Ch 8 · ADR 0003 · `Invoke-BreakGlassDrill.Tests.ps1` · E49 (11/11 policies exclude them, incident in 10.2 min), E49a | Met |
| BR-11 | No human holds a standing admin role; elevation is time-bound with MFA and a reason; Tier 0 needs approval | M | S (rights never expire); L NIST AC-6, AC-2(7), HIPAA §164.308(a)(4) | Admins eligible only; activation logged with reason and end time | Ch 9, 12 · [ADR 0002](adr/0002-pim-for-groups-vs-direct-role-eligibility.md), [0020](adr/0020-pim-activation-design.md), [0025](adr/0025-aws-admin-just-in-time-through-entra.md) · `pim/tests/pim.tftest.hcl`, `Set-PimGroupEligibility.Tests.ps1` · E11b, E104, E96-E99 | Met |
| BR-12 | Privileged sessions are recorded and Tier-0 credentials are vaulted | S | L HIPAA §164.312(b); NIST AC-6 | A recorded session plays back; no password in Terraform state | Ch 10 · [ADR 0036](adr/0036-microsoft-native-pam.md) · `keyvault/tests/` · E133, E186 | Met |

### Set C. Application integrations

| ID | Requirement | P | Source | Acceptance criterion | Chapter · decision · test · evidence | Status |
|---|---|---|---|---|---|---|
| BR-13 | Each app signs in through Entra with SAML 2.0 or OpenID Connect; assignment required; one group per app | M | I intake fields 4, 7; L NIST SP 800-63C-4 FAL2 (crosswalk §17), HIPAA §164.312(a)(1) | A member signs in from My Apps; a non-member is refused at Entra | Ch 3, 4 · [ADR 0022](adr/0022-okta-coexistence-as-code.md), ADR 0025 · `apps/tests/apps.tftest.hcl`, `servicenow.tftest.hcl` · E101, E83 (AADSTS50105 for non-members) | Part: met for AWS, ServiceNow, Okta, Clinic Lab Results; Clinical Portal and guacamole-psm not signed in to |
| BR-14 | App accounts are created and switched off by provisioning from the same group; the leaver path is tested before go-live | M | I intake field 6; I iam-standard §3 (SaaS within 4 h) | Provision on demand creates the user; out of scope switches it off | Ch 3, 6 · `apps.tftest.hcl`, `servicenow.tftest.hcl` · E23, E82-E84, E52 | Met |
| BR-15 | A manager's approval in ServiceNow grants the Entra access package, with no Graph permission on the ServiceNow side | S | S (ServiceNow is where staff ask); I intake field 10 | Request closes itself after Entra delivers; the token has no roles claim | Ch 4 · `servicenow_fulfilment.tftest.hcl` · E170, E182 | Met |
| BR-16 | Integration credentials: federated first, then a certificate; a secret is an exception with an owner and an expiry | M | I intake field 10, [`nhi-standard.md`](standards/nhi-standard.md) N2; M "Workload identity federation"; L NIST IA-5(7) | Inventory shows an owner and expiry per credential; the only secret is under an exception | Ch 14, 21 · [ADR 0004](adr/0004-pipeline-workload-identity-federation.md), [0018](adr/0018-nhi-ownership-and-agent-identity-sponsorship.md), [0024](adr/0024-lab-operator-workload-identity.md) · `pipeline-identity/tests/` · E03, E21, E58, E70a | Met |

### Set D. Enterprise application migrations

| ID | Requirement | P | Source | Acceptance criterion | Chapter · decision · test · evidence | Status |
|---|---|---|---|---|---|---|
| BR-17 | The clinic's users sign in to Okta through Entra during coexistence, so Conditional Access applies from day one | M | S (okta-migration-runbook Phase 1) | A clinic user signs in at Okta through Entra; Okta accepts Entra's MFA | Ch 23 · ADR 0022 · `apps/tests/okta.tftest.hcl` · E58, E102 | Met |
| BR-18 | Each clinic app moves alone, with the same redirect URI and the same sign-in rule (MFA, 8-hour re-auth), and a timed rollback | M | S (runbook Phase 2); F (Conditional Access cannot target a public client: `clinic_results.tf` header) | Cut-over, rollback and cut-over back each PASS through the app's own token check | Ch 23 · ADR 0022 · `okta-migration/tests/lib.test.mjs`, `clinic_results.tftest.hcl`, `ca061_clinic_results.tftest.hcl` · E115, E184 | Part: wave 1 (Clinic Lab Results) met; wave 2 (Clinic Billing, Clinic Scheduling) not started |
| BR-19 | Okta groups become assigned groups or access packages, never 1:1 copies | M | S (runbook Phase 3); F (the Okta rule means every hospital user, E115) | No dynamic copy of `Clinic-Staff` exists | Ch 23 · [`tracker.md`](../okta-migration/tracker.md) · E115 | Met |
| BR-20 | The AD FS app moves to Entra with the same claims, a one-command rollback, then AD FS is removed | S | S; M "AD FS application migration" report (lab/adfs README step 6) | `compare_claims.py` prints `"same": true`; rollback works; the quiet-period gate passes | Ch 22 · [ADR 0009](adr/0009-adfs-to-entra-id-retirement-path.md), [0031](adr/0031-connect-health-registration-without-a-person.md) · `lab/adfs/compare/tests/test_compare_claims.py`, `claims_viewer.tftest.hcl`, `QuietGate.Tests.ps1` · E140, L10 | Open: AD FS side ran (E140); the Entra app and cut-over not run |
| BR-21 | The app owner tests and signs off before each cut-over ticket closes | M | S (runbook Phase 2 "owner sign-off", tracker "Next"); I intake go-live checklist ("SSO tested by a non-admin test user") | A UAT script per app with a result per case and a signature | Ch 22, 23 · [`uat/`](uat/README.md) · E102, E184 (cases run by the operator) | Open: scripts exist; no owner sign-off (there are no real owners) |

### Set E. Delivery, detection and audit

| ID | Requirement | P | Source | Acceptance criterion | Chapter · decision · test · evidence | Status |
|---|---|---|---|---|---|---|
| BR-22 | Every identity change is code: plan on a pull request, a human gate, apply with no stored secret | M | S target principles 3 and 5; L crosswalk §9 | A PR plan comment from PLAN; APPLY refused outside the `prod` environment | Ch 19, 20, 21 · ADR 0004, [0005](adr/0005-risk-acceptance-apply-identity-tier0.md) · `PipelineWorkflows.Tests.ps1`, `pipeline-identity/tests/plan_roles.tftest.hcl` · E01, E02, E03 | Met |
| BR-23 | Sign-in and audit logs reach the SIEM; identity alarms open incidents and notify | M | L HIPAA §164.312(b), §164.308(a)(1)(ii)(D); I intake field 11 | A real event raises an incident and a ServiceNow ticket with no hand step | Ch 16, 17, 18, 24 · [ADR 0017](adr/0017-approval-gated-identity-containment.md), [0023](adr/0023-defender-for-identity-native-ad-detection.md) · `monitoring/tests/` · E07, E15, E40b, E41 | Met |
| BR-24 | Audit evidence is hashed and kept in a write-once store | M | S target principle 6; L HIPAA §164.316(b)(2)(i) | One run files every record; hashes read back | Ch 15 · [ADR 0035](adr/0035-log-retention.md) · `Export-EvidencePack.Tests.ps1`, `evidence-store/tests/worm.tftest.hcl` · E74, E75 | Met |

**Count.** 24 requirements: 17 Met, 5 Part (BR-01, BR-06, BR-08, BR-13, BR-18), 2 Open (BR-20, BR-21).

## 6. Assumptions and constraints

- **Trial licences.** Microsoft 365 E5, Entra ID Governance and Intune trials, 25 licences each, 2026-10-26 to 2026-11-26 (E08). After that the tenant features stop.
- **One operator.** One person builds, approves and tests. Separation of duties between requester and approver is simulated with test accounts ([`raci.md`](standards/raci.md), "Notes and lab gaps").
- **Lab budget.** About $30 for Azure and AWS together for the walk-down ([`RUN-PLAN.md`](../../demo/walkdown/RUN-PLAN.md), "Money guard"). The AWS account is on the paid plan with no credit.
- **Free tiers.** Okta Integrator Free; ServiceNow personal developer instances, which sleep and are reclaimed (field note 13).
- **No real users or data.** Test users and synthetic HR records only.
- **Stand-ins.** Listed in [`STAND-INS.md`](STAND-INS.md); ServiceNow HR stands in for Workday (ADR 0038).

## 7. Risks

The identity risks are in [`risk-register.md`](risk-register.md) (R01 to R19). The project risks of the migrations are in [`project-coordination.md`](project-coordination.md), "RAID".

## 8. Open requirements

| Item | What is missing | Where it is tracked |
|---|---|---|
| BR-01 | ServiceNow HR to Entra, end to end | Walk-down chapter 1 |
| BR-06 | A completed review campaign in the tenant | Walk-down chapter 13 |
| BR-08 | CA002 and CA021 enforced; workforce passkey phases | [`passwordless-rollout-plan.md`](passwordless-rollout-plan.md) |
| BR-13 | A user sign-in to the Clinical Portal (E25) and to guacamole-psm | [`evidence-capture-plan.md`](evidence-capture-plan.md) |
| BR-18 | Wave 2: Clinic Billing has no service provider in the lab; Clinic Scheduling has no SSO | [`tracker.md`](../okta-migration/tracker.md) |
| BR-20 | The Claims Viewer cut-over and the AD FS removal | Walk-down chapter 22 |
| BR-21 | App-owner sign-off on each UAT script | [`uat/`](uat/README.md) |
| Design | Downstream apps match on UPN; the target is the employee id or object id | [`mock-hr/README.md`](../scripts/mock-hr/README.md) |

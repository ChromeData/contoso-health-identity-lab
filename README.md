# Contoso Health Identity Lab

**IAM and PAM lab · Microsoft Entra ID · identity as code**

Michael Williams · Microsoft SC-300 · CyberArk Guardian, Sentry, Defender

I built an identity platform for a fictional hospital with 5,000 employees. It ran in a real
Microsoft Entra tenant from 2026-10-26 to 2026-11-26, when the trials ended. All of it is code, and
the code, the tests and the evidence are here. The clips follow one new employee, Sam Rivera, from
hire to departure. **In the first measured leaver run, for nurse Dana Okafor, Active Directory
disabled the account 7 seconds after the HR send and Entra in less than 3 minutes.** That run sent a
hand-edited HR file. With a real HR system (OrangeHRM), AD took 39 seconds from HR's click and Entra
10 minutes (capture log E52, E176).

I built it with an AI coding assistant (Claude Code). The assistant wrote most of the code and the
documents, at my direction. I set the goals, made each design decision and approved the result. I did not
review every line. [How this lab was built](lab/docs/platform-details.md#how-this-lab-was-built).

**Today nothing runs.** The trials and the Azure subscription stopped on 2026-11-26. Each result has a date
in the [capture log](lab/evidence/capture-log.csv). I plan to build the lab again on camera:
[the walk-down](demo/walkdown/README.md).

The 35 chapters of the core run each have a page, with links to the code, the test, the evidence
and the decision behind it. Chapters 1 to 24 show the first run, each with a short clip.
**Chapters 25 to 35 are prepared, not run:** built and tested with mocks for the second run.

| Part | Chapter | Summary |
|---|---|---|
| Identity lifecycle | [1. HR hires an employee](demo/chapters/01-hr-hires-an-employee.md) | HR adds Sam. No person sets a password. |
| Identity lifecycle | [2. One account in two directories](demo/chapters/02-one-account-in-two-directories.md) | Active Directory gets the account first, then Entra ID. |
| Identity lifecycle | [3. Access on day one](demo/chapters/03-access-on-day-one.md) | Sam gets access from his job title. |
| Identity lifecycle | [4. Request more access](demo/chapters/04-request-more-access.md) | A nurse asks, her manager approves, Entra gives the access. |
| Identity lifecycle | [5. The employee changes jobs](demo/chapters/05-the-employee-changes-jobs.md) | HR moves a nurse to a new department. The access follows. |
| Identity lifecycle | [6. The employee leaves](demo/chapters/06-the-employee-leaves.md) | Four systems disable the account with no ticket. |
| Sign-in security | [7. Conditional Access and MFA](demo/chapters/07-conditional-access-and-mfa.md) | Twelve sign-in policies as code. Ten are enforced. |
| Sign-in security | [8. Break-glass accounts](demo/chapters/08-break-glass-accounts.md) | Two emergency accounts, out of all policies, with an alarm. |
| Sign-in security | [26. A passkey on a phone](demo/chapters/26-a-passkey-on-a-phone.md) | Prepared, not run: admins finish the phishing-resistant sign-in with a phone passkey. |
| Sign-in security | [27. Safe account recovery](demo/chapters/27-safe-account-recovery.md) | Prepared, not run: a lost sign-in comes back only after a verified callback. |
| Sign-in security | [32. Device health as a gate](demo/chapters/32-device-health-as-a-gate.md) | Prepared, not run: admin roles only from a managed, compliant device. |
| Privileged access | [9. Temporary admin rights](demo/chapters/09-temporary-admin-rights.md) | An admin activates a role for a limited time. |
| Privileged access | [10. Admin passwords and recorded sessions](demo/chapters/10-admin-passwords-and-recorded-sessions.md) | Secrets in a vault, sessions on record. |
| Privileged access | [11. Harden Active Directory](demo/chapters/11-harden-active-directory.md) | Admin tiers on the domain controller. |
| Privileged access | [12. Admin access in AWS and Azure](demo/chapters/12-admin-access-in-aws-and-azure.md) | Temporary server access and a narrow role. |
| Privileged access | [31. A real PAM vault](demo/chapters/31-a-real-pam-vault.md) | Prepared, not run: Delinea Secret Server, signed in through Entra. |
| Governance and audit | [13. Access governance](demo/chapters/13-access-governance.md) | Reviews, expiry, and blocked combinations. |
| Governance and audit | [14. Service accounts and robots](demo/chapters/14-service-accounts-and-robots.md) | An inventory of the non-human identities, with findings. |
| Governance and audit | [15. Audit evidence](demo/chapters/15-audit-evidence.md) | Seven records go to a write-once store. |
| Governance and audit | [28. Guest and partner access](demo/chapters/28-guest-and-partner-access.md) | Prepared, not run: one partner tenant in, every other organisation out. |
| Detect and respond | [16. Detection in Sentinel](demo/chapters/16-detection-in-sentinel.md) | A rule in code opens an incident. |
| Detect and respond | [17. Detection in Splunk](demo/chapters/17-detection-in-splunk.md) | The same rules, tested in a second SIEM. |
| Detect and respond | [18. Contain a compromised account](demo/chapters/18-contain-a-compromised-account.md) | A person approves in Teams. A playbook contains the account. |
| Detect and respond | [24. Prove the alarms work](demo/chapters/24-prove-the-alarms-work.md) | Six rules never fired. Tests found one broken rule. |
| Platform as code | [19. Change access with code](demo/chapters/19-change-access-with-code.md) | A Terraform change goes from commit to pull request to plan. |
| Platform as code | [20. Checks on the code](demo/chapters/20-checks-on-the-code.md) | Scanners that must fail on a bad file. |
| Platform as code | [21. The lab in VS Code and GitHub](demo/chapters/21-the-lab-in-vs-code-and-github.md) | The code, the pipeline, and the approval. |
| Platform as code | [33. Cost guardrails as code](demo/chapters/33-cost-guardrails-as-code.md) | Prepared, not run: the $30 guard as budgets and a report, in code. |
| Platform as code | [34. Policy guardrails on](demo/chapters/34-policy-guardrails-on.md) | Prepared, not run: Azure Policy in Audit, a fix by pull request, then one Deny. |
| Platform as code | [35. Tenant settings as tests](demo/chapters/35-tenant-settings-as-tests.md) | Prepared, not run: Maester and the lab's own checks catch a drift. |
| Migrations | [22. Move an app from AD FS](demo/chapters/22-move-an-app-from-ad-fs.md) | One app's move to Entra is built and tested. The cut-over did not run. |
| Migrations | [23. Move the clinic from Okta](demo/chapters/23-move-the-clinic-from-okta.md) | A clinic's three Okta apps: one moved to Entra, two are blocked. |
| Apps and agents | [25. Identity for AI agents](demo/chapters/25-identity-for-ai-agents.md) | Prepared, not run: an AI agent gets one read permission and an end date. |
| Apps and agents | [29. Access between applications](demo/chapters/29-access-between-applications.md) | Prepared, not run: an app calls an API with no user. |
| Apps and agents | [30. OpenID Connect: Grafana and AWS](demo/chapters/30-openid-connect-grafana-and-aws.md) | Prepared, not run: a person into Grafana, a workload into AWS. |

Chapters 24 to 35 were added after the others. Each one sits in its part, and the old numbers did not change, so old links still work.

Optional, not in the core run: [the backlog](demo/walkdown/backlog/README.md), 25 chapters on networking, identity depth and cloud platforms. Prepared, not run.

Design decisions and risks: [75 decision records](lab/docs/adr/README.md) · [threat model](lab/docs/threat-model.md) · [risk register](lab/docs/risk-register.md) · [field notes](lab/docs/field-notes.md)

Requirements and design: [BRD](lab/docs/brd.md) · [HLD](lab/docs/hld.md) · [Systems connected to Entra ID](lab/docs/integrations.md)

Protocols: SAML 2.0 (AWS, ServiceNow) · OpenID Connect (Okta, Clinic Lab Results) · SCIM 2.0 (AWS, and the HR feed to Entra) · prepared, not run: OAuth 2.0 client credentials (29), OpenID Connect (Grafana, GitHub to AWS; 30), SAML 2.0 (Delinea; 31)

## Browse the code

| Where | What you find |
|---|---|
| [Terraform modules](lab/terraform/README.md#modules) | 14 modules. Each has a README with a usage example and lists of its inputs and outputs. |
| Terraform sources | Where the Terraform code comes from. The page arrives with the Terraform pull request on Day 0. |
| [Terraform examples](lab/terraform/examples/README.md) | 3 small examples. Each one runs with no sign-in. |
| [Tests](lab/terraform/docs/tests.md) | 50 Terraform test files with mocked providers, and 54 PowerShell test files. |
| [Pipeline](lab/pipelines/README.md) | A plan on each pull request, a human approval, then an apply with no stored secret. |
| [Detections](lab/kql/README.md) | 45 alarm rules, one file each. Fewer ran in Sentinel: its README has the counts. |
| [Decisions](lab/docs/adr/README.md) | 75 decision records. |
| [All folders](lab/README.md) | One line for each folder of the lab. |
| [Changelog](CHANGELOG.md) | What changed, by version. |

---

Results, limits, and evidence: [`lab/docs/platform-details.md`](lab/docs/platform-details.md).
How the clips are made: [`demo/README.md`](demo/README.md).

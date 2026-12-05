# The walk-down: rebuild and run the lab yourself, on camera

The first run of this lab ended with the trials on 2026-11-26. The walk-down is the second run: you build the whole lab again in a new tenant, top to bottom, and explain each chapter in your own voice. Nothing that costs money or starts a clock happens before you are ready.

## Read in this order

1. [RUN-PLAN.md](RUN-PLAN.md): what to finish first, the Day 0 order, the 30-day schedule, the $30 money guard, and why Option A.
2. [21. The lab in VS Code and GitHub](21-the-lab-in-vs-code-and-github.md) and [19. Change access with code](19-change-access-with-code.md): the bootstrap and the pull-request flow (P1 to P11). Every other runbook points to it.
3. The other runbooks, in the order of the schedule in RUN-PLAN (not in chapter order).
4. [BUILD-ON-THIS-PC.md](BUILD-ON-THIS-PC.md): the tools, the secrets, the rehearsal, and what still needs a sign-in. Everything runs on this PC.
5. [RELINK-OKTA-AWS.md](RELINK-OKTA-AWS.md): how the Okta and AWS roots get their lost state back.

[`jira-tickets.csv`](jira-tickets.csv) holds the 72 tickets of the core run (one per chapter 1 to 35, 24 "Before" tasks, 5 day tasks: Day 0, Day 1, the budgets, the Delinea sign-up and the tear-down, and 8 app tickets: intake, UAT and the two protocol demos). The backlog has its own file, [`backlog/jira-tickets-backlog.csv`](backlog/jira-tickets-backlog.csv) (28 tickets). Import it into Jira project `KAN`. Open the chapter's ticket before you start its runbook.

## Each runbook has the same parts

Ticket · Must already exist · Steps (`[PC]` in Windows, `[PC, WSL]` in the WSL clone; **LIVE**, or **RECORD** = show the earlier record) · Say this (each fact with its source: an ADR number, a field note number or a capture-log row) · If it goes wrong · Undo.

## What you need before Day 0

- The two training packs finished: you explain P1 to P11 with no notes.
- The tools installed and the offline rehearsal passed (B12, B15); the 72 core tickets in Jira; ServiceNow `dev467702` awake with the HR module.
- 0 open pull requests; the Day 0 branch `kan-d0-free-tier` ready, not pushed.
- `contosohealthlab.com` removed from the old tenant.
- A camera, OBS Studio and a 2-minute test recording you watched back.
- The AWS and Azure bills read (B7); a card; about $30 for Azure and AWS together.

| # | Runbook | # | Runbook | # | Runbook |
|---|---|---|---|---|---|
| 1 | [HR hires an employee](01-hr-hires-an-employee.md) | 13 | [Access governance](13-access-governance.md) | 25 | [Identity for AI agents](25-identity-for-ai-agents.md) |
| 2 | [One account in two directories](02-one-account-in-two-directories.md) | 14 | [Service accounts and robots](14-service-accounts-and-robots.md) | 26 | [A passkey on a phone finishes the phishing-resistant sign-in](26-a-passkey-on-a-phone.md) |
| 3 | [Access on day one](03-access-on-day-one.md) | 15 | [Audit evidence](15-audit-evidence.md) | 27 | [Safe account recovery at the help desk](27-safe-account-recovery.md) |
| 4 | [Request more access](04-request-more-access.md) | 16 | [Detection in Sentinel](16-detection-in-sentinel.md) | 28 | [Guest and partner access](28-guest-and-partner-access.md) |
| 5 | [The employee changes jobs](05-the-employee-changes-jobs.md) | 17 | [Detection in Splunk](17-detection-in-splunk.md) | 29 | [Access between applications (no user)](29-access-between-applications.md) |
| 6 | [The employee leaves](06-the-employee-leaves.md) | 18 | [Contain a compromised account](18-contain-a-compromised-account.md) | 30 | [OpenID Connect: a person into Grafana, a workload into AWS](30-openid-connect-grafana-and-aws.md) |
| 7 | [Conditional Access and MFA](07-conditional-access-and-mfa.md) | 19 | [Change access with code](19-change-access-with-code.md) | 31 | [A real PAM vault, signed in through Entra](31-a-real-pam-vault.md) |
| 8 | [Break-glass accounts](08-break-glass-accounts.md) | 20 | [Checks on the code](20-checks-on-the-code.md) | 32 | [Device health as a gate](32-device-health-as-a-gate.md) |
| 9 | [Temporary admin rights](09-temporary-admin-rights.md) | 21 | [The lab in VS Code and GitHub](21-the-lab-in-vs-code-and-github.md) | 33 | [Cost guardrails as code](33-cost-guardrails-as-code.md) |
| 10 | [Admin passwords and recorded sessions](10-admin-passwords-and-recorded-sessions.md) | 22 | [Move an app from AD FS](22-move-an-app-from-ad-fs.md) | 34 | [Policy guardrails on](34-policy-guardrails-on.md) |
| 11 | [Harden Active Directory](11-harden-active-directory.md) | 23 | [Move the clinic from Okta](23-move-the-clinic-from-okta.md) | 35 | [The tenant's settings as tests](35-the-tenants-settings-as-tests.md) |
| 12 | [Admin access in AWS and Azure](12-admin-access-in-aws-and-azure.md) | 24 | [Prove the alarms work](24-prove-the-alarms-work.md) |  |  |

**Two pull requests.** This branch has the runbooks, scripts, rules and tests. The Terraform of the review fixes and of chapters 25 to 35 and the backlog (every new module, root and flag, such as `enable_dc_run_command_alert_mail`) arrives with the Terraform pull request on Day 0 ([RUN-PLAN](RUN-PLAN.md), Day 0 line 6). A runbook step that names a new flag or module needs that pull request first.

Chapters 1 to 35 are the **core run**. Chapters 1 to 24 have clips from the first run. Chapters 25 to 35 are prepared, not run: built and tested with mocks. The 25 optional chapters (networking N01 to N08, identity depth D01 to D09, cloud platform C01 to C08) are the **backlog**: [backlog/README.md](backlog/README.md). They are not in the 30-day plan.

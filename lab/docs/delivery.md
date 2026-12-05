# Delivery: from a requirement to evidence

**Verdict.** Each BRD requirement becomes a Jira ticket with a "Done when" line. An engineer delivers it as a pull request. The pipeline plans and checks it, a human approves, the APPLY identity applies it, and a capture-log row records the result. This page shows that chain and maps each requirement to its ticket and to the pull request or chapter that delivered it.

Related: [BRD](brd.md) · [HLD](hld.md) · [project coordination](project-coordination.md) · [UAT](uat/README.md).

## The chain

| Step | What happens | Where it is defined |
|---|---|---|
| 1. Requirement | A numbered line in the [BRD](brd.md) with its source and acceptance criterion | `lab/docs/brd.md` |
| 2. Ticket | A Jira ticket: Summary, Request, **Done when** (the acceptance criterion), Plan (the runbook) | [`jira-tickets.csv`](../../demo/walkdown/jira-tickets.csv), imported to Jira project `KAN` |
| 3. Pull request | A branch named after the ticket (`kan-<chapter>-<topic>`), one change per PR | [Walk-down runbook 19](../../demo/walkdown/19-change-access-with-code.md), P1 to P11 |
| 4. Plan and checks | PLAN identity plans over OIDC; Checkov, TruffleHog, mocked `terraform test`, Pester; a plain-English plan comment | [`lab/pipelines`](../pipelines/README.md) |
| 5. Approval | The code owner approves on GitHub; the lab bot merges; the `prod` environment gate | [`3-why-a-public-repo.md`](../pipelines/docs/3-why-a-public-repo.md) |
| 6. Apply | APPLY identity applies (subject `environment:prod`); post-apply scripts for what Terraform cannot express | [`lab/pipelines`](../pipelines/README.md); [`change-record-outside-the-gate.md`](change-record-outside-the-gate.md) for the exceptions |
| 7. Test | The test in the ticket; for an app migration, the app-owner UAT script | [`uat/`](uat/README.md) |
| 8. Evidence | An append-only row in the capture log; a hashed record in `lab/evidence/` | [`capture-log.csv`](../evidence/capture-log.csv), [`evidence-capture-plan.md`](evidence-capture-plan.md) |

A change that skipped the gate is written down in [`change-record-outside-the-gate.md`](change-record-outside-the-gate.md).

## Trace: requirement to ticket to delivery

Ticket keys are the `Chapter` column of [`jira-tickets.csv`](../../demo/walkdown/jira-tickets.csv) (Jira gives the `KAN-n` number on import). Pull request numbers come from the capture-log row named. "Not recorded" means the capture log names no pull request for it.

| BRD | Ticket(s) | Delivered by (first run) | Evidence |
|---|---|---|---|
| BR-01 | 01, 02 | PR #224 (HR form, superseded); ServiceNow HR: branch `feat/servicenow-hr-source` (PR 311, open) | E121, E174, L11 |
| BR-02 | 05 | Not recorded; correction PR #256 | E175 |
| BR-03 | 06 | PR #281 | E52, E187 |
| BR-04 | 04 | Not recorded (round-2 apply run 42519889983) | E92, E182 |
| BR-05 | 13 | Not recorded | E39c, E172 |
| BR-06 | 13 | PR #175 | E110 |
| BR-07 | 07 | Not recorded | E11b |
| BR-08 | 07, 09 | PR #149 (passkey re-key) | E11c, E11e, E104 |
| BR-09 | 07 | Chapter 7 | Chapter 7 |
| BR-10 | 08 | PR #170, #176 | E49, E49c |
| BR-11 | 09, 12 | PR #132 | E96-E99, E104 |
| BR-12 | 10 | Not recorded | E133, E186 |
| BR-13 | 03, 04, 23, I03, I04, I23, O23, S04 | PR #46, #59 (AWS); #61, #73 (ServiceNow); #136 (ACS fix) | E22, E57, E83, E101 |
| BR-14 | 03, 04 | PR #78 (AWS job on); #138, #154 (ServiceNow) | E23, E82-E84 |
| BR-15 | 04 | Not recorded (round-2 apply) | E182 |
| BR-16 | 14, 21 | PR #187 (NHI owners) | E21, E58, E70a |
| BR-17 | 23 | PR #65, #68; fixes #140, #152, #159, #162 | E58, E102 |
| BR-18 | 23, I23, U23 | PR #219, #264, #277 | E184 |
| BR-19 | 23 | PR #219 | E115 |
| BR-20 | 22, I22, U22 | Not applied | E140, L10 |
| BR-21 | U22, U23 | This document set | None yet |
| BR-22 | 19, 20, 21 | PR #6 | E01, E02, E03 |
| BR-23 | 16, 17, 18, 24 | PR #17, #18; #138 (automation rule) | E15, E40b, E41 |
| BR-24 | 15 | PR #129 | E74 |

## Who does what

The roles are in [`standards/raci.md`](standards/raci.md). For an app, "SSO / SCIM app onboarding": IAM Engineering is responsible and the app owner is accountable. The project steps around a migration (cut-over plan, RAID, status) are in [`project-coordination.md`](project-coordination.md).

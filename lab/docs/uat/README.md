# Application-owner test plan (UAT) for the migrations

**Verdict.** Four test scripts, one per migrated app. Each one has cases an app owner runs with no admin rights. Results are filled only where the capture log shows the case ran. Every other result reads "to run in the walk-down". No sign-off block is signed: Contoso Health is made up, so there are no real app owners. In the lab one person plays every role, on camera ([`STAND-INS.md`](../STAND-INS.md)).

Related: [BRD](../brd.md) BR-18, BR-20, BR-21 · [project coordination](../project-coordination.md) · [integration records](../integrations.md#integration-records) · [Okta migration runbook](../okta-migration-runbook.md) · [`lab/adfs`](../../adfs/README.md).

## Scripts

| App | From → to | Protocol | Script | Cases with a recorded result |
|---|---|---|---|---|
| Clinic Lab Results | Okta → Entra (wave 1) | OIDC, authorization code + PKCE | [clinic-lab-results.md](clinic-lab-results.md) | 6 of 9 (E184) |
| Clinic Billing | Okta → Entra (wave 2) | SAML 2.0 | [clinic-billing.md](clinic-billing.md) | 0 of 8 (no service provider in the lab) |
| Clinic Scheduling (legacy) | Okta bookmark → Entra linked tile (wave 2) | None (bookmark) | [clinic-scheduling.md](clinic-scheduling.md) | 0 of 5 |
| Contoso Claims Viewer | AD FS → Entra | SAML 2.0 | [claims-viewer.md](claims-viewer.md) | 0 of 9 (the cut-over did not run) |

## Rules for every script

1. The app owner runs the cases. IAM Engineering prepares the test users and stands by. The app owner needs no admin role.
2. Use two test users: one **assigned** (in the app's group) and one **not assigned**.
3. Record a result per case: **PASS**, **FAIL** or **NOT RUN**. A FAIL gets a defect id (`D-<app>-<n>`) and a Jira bug linked to the UAT ticket.
4. Record the evidence: a capture-log id, or a screenshot path attached to the UAT ticket.
5. The cut-over ticket closes only after the UAT ticket shows every mandatory case PASS and the sign-off block is complete.
6. A rollback case is mandatory. If it fails, the cut-over does not go ahead.

## Exit criteria

- Every mandatory case PASS.
- No open defect of severity High.
- The rollback case PASS in the same window as the cut-over.
- Sign-off by the app's business owner.

**State today:** no script meets the exit criteria, because no sign-off exists. Clinic Lab Results met every case that ran (E184).

## Walk-down

The walk-down runbooks open one UAT ticket per migrated app: `U23` in [runbook 23](../../../demo/walkdown/23-move-the-clinic-from-okta.md) and `U22` in [runbook 22](../../../demo/walkdown/22-move-an-app-from-ad-fs.md). The owner runs the script as the app owner role, records each result, and only then closes the cut-over ticket.

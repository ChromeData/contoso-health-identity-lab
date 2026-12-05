# UAT script: Clinic Scheduling (legacy) (Okta bookmark → Entra linked tile, wave 2)

| | |
|---|---|
| App | Clinic Scheduling (legacy) |
| Protocol | None. In Okta it is a bookmark app; the vendor offers no SSO. In Entra it becomes a linked sign-on tile ([`tracker.md`](../../okta-migration/tracker.md)) |
| Business owner (scenario role) | Clinic operations manager |
| Status | Not built in Entra. The Okta runbook Phase 2 names this app for the lab demo of steps 1, 3 and 5 |
| Walk-down tickets | None yet |

A linked tile is not single sign-on. The app keeps its own password. This script checks only that the right people see the tile. The intake form treats an app with no SSO as an exception with an end date ([`app-onboarding-intake.md`](../standards/app-onboarding-intake.md), field 4).

## Preconditions

- [ ] The Entra linked sign-on app exists, assigned to a group of clinic staff (not a copy of the Okta `Clinic-Staff` rule).
- [ ] The exception for "no SSO" is on the [exception register](../standards/exception-process.md) with an end date.
- [ ] Test user A is in the group. Test user B is not.

## Cases

| # | Case | Steps (app owner, no admin rights) | Expected result | Result | Evidence | Defect |
|---|---|---|---|---|---|---|
| 1 | The tile shows for assigned staff | Sign in to My Apps as test user A | The Clinic Scheduling tile is there and opens the app's own sign-in page | To run in the walk-down | | |
| 2 | The tile is hidden for others | Sign in to My Apps as test user B | No tile | To run in the walk-down | | |
| 3 | The Okta tile is retired | Sign in to the Okta dashboard as test user A | No Clinic Scheduling tile | To run in the walk-down | | |
| 4 | Rollback | IAM makes the Okta tile visible again | The Okta tile is back | To run in the walk-down | | |
| 5 | Local accounts reviewed | The app owner lists the app's local accounts | Each one matches a current worker | To run in the walk-down | | |

Mandatory: 1, 2, 4.

## Sign-off

There are no real app owners in this lab. The owner plays the business owner on camera. This block stays empty until someone signs it.

| Role | Name | Decision (accept / reject) | Date | Signature |
|---|---|---|---|---|
| Business owner (Clinic operations manager) | | | | |
| IAM Engineering | | | | |

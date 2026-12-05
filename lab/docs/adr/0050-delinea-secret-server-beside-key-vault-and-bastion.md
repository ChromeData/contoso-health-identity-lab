# ADR 0050: A real PAM vault for human admin passwords: Delinea Secret Server beside Key Vault and Bastion

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** Accepted (lab), 2026-12-05. BUILT and tested with mocks, not run: the Entra SAML app (`modules/pam-vault-sso`, 10 mocked runs), the audit feed (`lab/pam/secret-server/ss_audit_feed.py`, 17 offline tests) and the alarm (`lab/kql/pam-vault-emergency-access.kql`, 6 harness cases checked offline, not run on an engine; deployed by `modules/identity-additions-detections` behind `enable_pam_vault_emergency_rule`, off). The Delinea trial is not started. **Partly supersedes [ADR 0036](0036-microsoft-native-pam.md):** its rows "Domain privileged and service accounts" and "Lost: exclusive check-out".
- **Date:** 2026-12-05
- **Risk owner:** Identity platform owner (in the lab, the repository maintainer)
- **Next review:** the last day of the Delinea trial, or earlier on a revisit trigger
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

ADR 0036 moved the lab to Microsoft products for PAM. It left two gaps, and it said so:

1. **No password vault for domain admin accounts.** Microsoft has no product that keeps, rotates and checks out an AD account's password (a "CPM"). Windows LAPS covers local accounts only.
2. **No exclusive check-out.** PIM gives time-bound role access, but one person cannot hold one shared account alone while others wait.

The rule `tier0-logon-without-checkout.kql` lost its data source for the same reason: it pairs each Tier-0 logon on DC01 with a vault check-out, and no vault was left.

ADR 0036 rejected a PAM vendor because the lab had no licence and no money. Two facts have changed:

- Delinea offers a 30-day Secret Server trial for 10 users, with no purchase (Delinea trial page, read 2026-12-05).
- The hospital's auditors ask who used a Domain Admin password, when, and with whose approval. PIM and Key Vault cannot answer that for a shared AD account.

Lab constraint: $30 for the whole run (RUN-PLAN), so only a product with a free trial fits.

## Options considered

| Option | For | Against |
|---|---|---|
| 1. Keep ADR 0036 as it is | $0, nothing new | The two gaps stay. The Tier-0 logon rule stays without data. |
| 2. **Delinea Secret Server trial, beside Key Vault and Bastion** | Self-service, 30 days, 10 users. Vault, rotation, discovery, approval workflow and API are on the trial page. SAML sign-in from Entra is documented by both Microsoft and Delinea | A 30-day clock. Some features are not confirmed in the trial (session recording). Needs a Distributed Engine near AD. |
| 3. CyberArk (now Idira) Privilege Cloud | A leading PAM product; the same vault, CPM and PSM model | No self-service trial (checked 2026-12-03). Access depends on a sales contact. |
| 4. Bring back the HashiCorp Vault stand-in (ADR 0007) | Runs on a laptop, no clock | A stand-in: not a product the hospital could buy and get support for. The lab uses real enterprise products where a free path exists. |

## Decision

**Option 2.** Delinea Secret Server keeps the passwords that **people** use for Tier-0 and local admin work. The other two stay in their jobs:

| Job | Product | Why there |
|---|---|---|
| Passwords of AD Tier-0 accounts (`tier0-admin-01/02`), checked out one person at a time, with approval, rotated on check-in | **Delinea Secret Server** (new) | The two ADR 0036 gaps |
| The vault's own emergency path | **Unlimited Vault Access** (Delinea), held by one local vault account, not by Entra SSO | The vault must open when Entra or the approvers fail |
| Secrets for programs: the pipeline, Terraform's ephemeral read, Kubernetes CSI | **Azure Key Vault** (unchanged) | Workload identity and RBAC; no person in the loop |
| The network path to DC01 and its Azure-native recording | **Azure Bastion** (unchanged, one hour on Day 10 and one on Day 11) | DC01 has no public IP (ADR 0013 amendment) |
| Just-in-time Entra and Azure roles | **PIM** (unchanged) | ADR 0020 |
| Local admin passwords on Windows clients | **Windows LAPS** (unchanged) | Built into Windows; the vault adds nothing for 1 client |

**Sign-in.** People sign in to the vault through Entra with SAML 2.0 (`modules/pam-vault-sso`): a non-gallery enterprise app, assignment required, four app roles (`Vault.User`, `.Approver`, `.Admin`, `.Auditor`), each given to one group. Break-Glass-Admins can never be one of those groups (a plan-time precondition). The integration record is in [runbook 31](../../../demo/walkdown/31-a-real-pam-vault.md).

**Audit and alarm.** `ss_audit_feed.py` sends the vault's audit rows to the existing table `VaultCheckout_CL`. That brings `tier0-logon-without-checkout.kql` back with no change to its query, and feeds a new rule, `pam-vault-emergency-access.kql`, which alerts on every use of Unlimited Vault Access.

**Distributed Engine.** Secret Server Cloud reaches on-premises systems through a Distributed Engine on a Windows Server 2019 or later host (Delinea system requirements). The lab has one Windows Server: DC01. The engine goes there for the trial. Production puts it on a member server.

## Consequences

- **The trial clock rules the schedule.** The vault's AD work needs DC01, which exists only on Days 2 to 11 of the run. RUN-PLAN-additions puts the trial sign-up on Day 5, the SSO work on Day 6, and the AD work on Days 10 and 11. The AD FS chapter (first on the drop list) gives up Day 11.
- **The engine on DC01 breaks the tier model.** An engine is software from the internet on a Tier-0 host. Accepted for 30 days in a lab; recorded as a risk with this ADR as its owner. Delinea's guidance asks for 4 cores and 4 GB; DC01 has 2 vCPU and 4 GiB. Not confirmed that it works.
- **DC01 deallocates at 19:00 every night.** Heartbeats fail while it is off. Expected; do not chase them.
- **Session launch to DC01 is not on the $0 plan.** The PC has no network path to DC01 (Bastion only). The vault's launcher needs one. Owners: the networking chapter (VPN). Until then the check-out is shown, then the logon goes through Bastion with the checked-out password.
- **Session recording does not run in this plan.** The vault records only the sessions it launches, and session launch has no network path (the line above). Delinea also calls basic and advanced recording "licensed features": a second reason, to check on trial day 1.
- **Group mapping may need a hand step.** The azuread provider cannot set a groups claim on a template-made app. The module sends app roles. Whether the Delinea Platform maps the role claim is not confirmed.
- **Names not confirmed in public docs** are marked "check" in the runbook and in `feed-config.json` (`"confirmed": false`).

## If the hospital chooses CyberArk (Idira) instead

| This plan (Delinea) | CyberArk / Idira Privilege Cloud |
|---|---|
| Folder, secret, secret template | Safe, account, platform |
| Distributed Engine | Connector server (CPM and PSM components) |
| Heartbeat, Remote Password Changing | CPM verify, change, reconcile (`Invoke-PASCPMOperation`) |
| Require Check Out, change on check-in | Exclusive accounts, one-time passwords (not confirmed in public docs) |
| Require Approval for Access | Dual control (`New-PASRequest`, `Approve-PASRequest`) |
| Unlimited Vault Access | Master policy exception, plus a "break-glass" safe with dual control |
| SAML from Entra to `*.delinea.app` | SAML from Entra to Identity Administration (CyberArk Identity) |
| `ss_audit_feed.py` to `VaultCheckout_CL` | The SIEM integration (syslog) or the Audit API; same table, a new mapping file |

The Entra module changes only in its URLs and claims. The feed changes only in `feed-config.json`. The two rules do not change.

## Amendment (2026-12-05, second review)

A second review of runbook 31 found four gaps before any run. Changed, not run:

1. **The reconcile account.** With `VaultAccounts=tier0-only`, `02-Configure-Domain.ps1` made `tier0-admin-01/02` with passwords stored nowhere, and no account that could reset them. The vault could neither import nor rotate them. The mode now also makes the vault's reconcile account `svc-vault-rotator`: Reset Password, `pwdLastSet` and `lockoutTime` on AdminSDHolder only, password in Key Vault only (the name is the one the DC's Key Vault ABAC condition allows). It is Tier 0. Rotating it needs a second reset path: not in this run.
2. **One Bastion hour on Day 11, not Day 10.** Chapter 10's Bastion hour could not also hold the engine install, the import and the rotation. The AD part of the vault moves to Day 11. The reconcile secret and the Tier-0 secrets are made before Bastion is up; the Bastion hour holds the engine install, the rotation, the check-out logon and the uncovered logon. That hour was already in the money sum as a worst case; it is now planned. Runbook 31 says what to skip if the hour runs short. The total stays $29.56.
3. **The emergency alarm had no deployment.** `modules/identity-additions-detections` now deploys `pam-vault-emergency-access.kql` behind `enable_pam_vault_emergency_rule`, after the feed's first rows and with `vault_feed_v2_columns` (the rule reads `Ticket`).
4. **One person approves their own request in the lab.** "Approval by a second person" above means the approver account. In production the approver group holds other people.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| Sign-in to the vault through Entra | Entra sign-in log, app "Contoso PAM Vault" | 1 success for a role member; 1 `AADSTS50105` for a non-member |
| Rotation | Vault audit and secret history | password changed by the vault, heartbeat green after |
| Check-out with approval | Vault audit | request, approval by the approver account, check-out, check-in, password changed. In the lab one person holds both accounts; in production the approver group holds other people |
| Tier-0 logon covered | `tier0-logon-without-checkout.kql` | 0 rows for a logon inside a check-out; 1 row for a logon outside one |
| Emergency mode alarm | `pam-vault-emergency-access.kql` | 1 incident per switch-on |

Results are filled in only after a real run.

## Revisit trigger

- The trial ends, or Delinea's trial terms change.
- A CyberArk (Idira) vault becomes available.
- The networking chapter gives the PC a path to the lab network.

## Evidence

None yet. Offline: `terraform test` in `modules/pam-vault-sso` (10 passed, 2026-12-05); `python3 -I -m unittest discover -s lab/pam/secret-server/tests` (17 passed); `harness.py check` (362 cases over 30 rules, OK, on the vault branch; 453 cases over 45 rules, OK, on the merged branch after the second review, 2026-12-05).

## Sources (checked 2026-12-05)

1. Delinea, Secret Server free trial (30 days, 10 users; vault, discovery, password changing, approval workflows, API): https://delinea.com/secret-server-free-trial
2. Delinea Platform, Entra ID SAML/OIDC Federation (reply and logout URLs, claims): https://docs.delinea.com/online-help/delinea-platform/federation/entra.htm
3. Delinea, Configuring SAML SSO with Entra ID (12.3.x): https://docs.delinea.com/online-help/secret-server/authentication/saml/config-saml-sso-entra-id/index.htm
4. Microsoft Learn, Secret Server (On-Premises) SSO tutorial (reply URL pattern, updated 2026-06-15): https://learn.microsoft.com/en-us/entra/identity/saas-apps/secretserver-on-premises-tutorial
5. Delinea, System Requirements (Distributed Engine host): https://docs.delinea.com/online-help/secret-server/setup/system-requirements/index.htm
6. Delinea, Session Recording Overview (licensed features): https://docs.delinea.com/online-help/secret-server/session-recording/index.htm
7. Delinea, Unlimited Vault Access: https://docs.delinea.com/online-help/secret-server/admin/uva-mode/index.htm
8. Palo Alto Networks, Idira (the CyberArk rebrand, May 2026): https://www.paloaltonetworks.com/idira/idc-marketscape-worldwide-integrated-solutions

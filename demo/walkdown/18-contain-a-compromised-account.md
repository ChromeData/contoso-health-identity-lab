# 18. Contain a compromised account

Day 14 · 2 h · cost: cents (Logic App runs)

## Ticket (open it first)

- **Summary:** Ch18: a named approver in Teams approves; a playbook revokes sessions and disables the account
- **Priority:** High
- **Request:** When a High identity incident opens, ask a listed approver in Teams. Only after the approval: revoke the sessions, confirm the user compromised, disable a cloud-only account, and flag an account from AD for a person. A non-approver's answer must be ignored. Run the AD disable once.
- **Done when:** The drill shows: non-approver ignored, a Reject changes nothing, a Contain disables the throwaway user; and the AD disable of one synced test worker ran and was undone (step 7, Day 10).

## Must already exist

Chapter 16 (Sentinel on, ITDR rules on). A Teams team and channel for the SOC, and the group `ITDR-Containment-Approvers` with you in it. An owner-opened operator write session (the drill script needs Owner on `rg-identity-lab`). For step 7: DC01 running and one synced test worker from chapter 1.

## Steps

1. [PC] `lab/scripts/monitoring/Deploy-ContainmentPlaybook.ps1` (dry run, then real). It prints the playbook id. Set repo Variable `TF_CONTAINMENT_PLAYBOOK_ID`. **LIVE (no camera)**
2. [PC] Authorize the Teams connection: `lab/scripts/monitoring/authorize-teams-connection.mjs` ([`lab/scripts/monitoring/README.md`](../../lab/scripts/monitoring/README.md), "Containment playbook"). **LIVE**
3. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-18-containment`: `enable_itdr_containment = true`. **LIVE**
4. [PC, WSL] `lab/scripts/operator/op bash lab/scripts/demo/containment-drill.sh arm` ([`lab/scripts/demo/README.md`](../../lab/scripts/demo/README.md)). → It makes a throwaway cloud-only user, raises one High incident about it, starts the playbook and prints `DRILL_INCIDENT=<n>`. The card waits in Teams. **LIVE**
5. [PC] Teams: answer Contain as a non-approver, then Reject as an approver, then Contain as an approver. → The incident comments record each answer. **LIVE**
6. [PC] Entra > Users > the throwaway user. → Account disabled; Audit logs show the playbook's actions. **LIVE**
7. [PC, WSL] **Day 10, while DC01 runs**, the AD half once: `lab/scripts/operator/op pwsh lab/scripts/monitoring/Invoke-AdContainment.ps1 -SamAccountName <synced test worker> -IncidentNumber <any test incident> -WhatIf`, then without `-WhatIf`, then with `-Restore`. → AD disabled, Entra disabled after the next Cloud Sync cycle, then enabled again. **NOT REHEARSED**

## Say this (in your own words)

- Containment runs only after a person approves in Teams. The playbook disables a cloud-only account. Almost all staff come from Active Directory: for them it revokes the sessions and flags the account, and a person runs the AD disable. Until then, an attacker who added their own MFA method can still pass. The cloud block group is designed, not built. (ADR 0017)
- In the first drill a non-approver's Contain was ignored, a Reject did nothing, and an approver's Contain revoked the sessions, confirmed the compromise and disabled the user, with no directory role on the playbook. (E41)
- The playbooks were deployed with ServiceNow as the ticket system and a Teams channel for the SOC. (E40)

## If it goes wrong

- The card never comes: the Teams connection is not authorized, or the approver is not in the channel.
- The playbook gets 403: its managed identity lacks the Graph permissions. Re-run step 1.

## Undo

`containment-drill.sh disarm`. PR `enable_itdr_containment = false`.

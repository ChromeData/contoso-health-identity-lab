# 18. Contain a compromised account

Day 14 · 2 h · cost: cents (Logic App runs)

## Ticket (open it first)

- **Summary:** Ch18: a named approver in Teams approves; a playbook revokes sessions and disables the account
- **Priority:** High
- **Request:** When a High identity incident opens, ask a listed approver in Teams. Only after the approval: revoke the sessions, confirm the user compromised, disable the account. A non-approver's answer must be ignored.
- **Done when:** The drill shows: non-approver ignored, a Reject changes nothing, a Contain disables the throwaway user.

## Must already exist

Chapter 16 (Sentinel on, ITDR rules on). A Teams team and channel for the SOC, and the group `ITDR-Containment-Approvers` with you in it. A throwaway cloud-only test user.

## Steps

1. [Mac or PC] `lab/scripts/monitoring/Deploy-ContainmentPlaybook.ps1` (dry run, then real). It prints the playbook id. Set repo Variable `TF_CONTAINMENT_PLAYBOOK_ID`. **LIVE (no camera)**
2. [PC] Authorize the Teams connection: `lab/scripts/monitoring/authorize-teams-connection.mjs` ([`lab/scripts/monitoring/README.md`](../../lab/scripts/monitoring/README.md), "Containment playbook"). **LIVE**
3. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-18-containment`: `enable_itdr_containment = true`. **LIVE**
4. [PC] Make the throwaway user High risk (Graph `confirmCompromised`, test account only), and start the playbook from the incident. **LIVE**
5. [PC] Teams: answer Contain as a non-approver, then Reject as an approver, then Contain as an approver. → The incident comments record each answer. **LIVE**
6. [PC] Entra > Users > the throwaway user. → Account disabled; Audit logs show the playbook's actions. **LIVE**

## Say this (in your own words)

- Containment runs only after a person approves in Teams; a confirmed compromise gets a block. (ADR 0017)
- In the first drill a non-approver's Contain was ignored, a Reject did nothing, and an approver's Contain revoked the sessions, confirmed the compromise and disabled the user, with no directory role on the playbook. (E41)
- The playbooks were deployed with ServiceNow as the ticket system and a Teams channel for the SOC. (E40)

## If it goes wrong

- The card never comes: the Teams connection is not authorized, or the approver is not in the channel.
- The playbook gets 403: its managed identity lacks the Graph permissions. Re-run step 1.

## Undo

Delete the throwaway user. PR `enable_itdr_containment = false`.

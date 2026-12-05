# 12. Admin access in AWS and Azure

Day 13 · 2 h 15 min · cost: real AWS money (Paid plan, $0 credit): 4 interface endpoints at $0.01 an hour each plus a `t4g.micro`, about $0.15 for 2 hours; destroy them the same day. Azure $0

## Ticket (open it first)

- **Summary:** Ch12: AWS admin through a 2-hour PIM activation; Session Manager shell; a narrow Azure operator role
- **Priority:** Medium
- **Request:** People administer AWS only through a 2-hour PIM-AWS-Lab-Admins activation, never as root, and reach a server only through a logged Session Manager shell. Apply the operator's deny on server shells and on audit changes (guardrails v3 and v4), and prove it. In Azure, an admin borrows a narrow VM operator role through PIM.
- **Done when:** An activation gives AWS access, a Session Manager session is logged, the operator's own shell attempt gets "explicit deny", and the access is gone after the window.

## Must already exist

Chapter 3 (AWS app, SCIM job running, `enable_pim_aws_admin`). Task B7 (AWS bill read; the account is on the Paid plan, $0 credit, so the instance costs real money). Task B17 (root MFA), or say on camera that root has none. The `idlab-labadmin` profile in WSL `~/.aws/config` ([`lab/terraform/aws/README.md`](../../lab/terraform/aws/README.md), "AWS admin without root"); it works only during step 1's activation.

## Steps

1. [PC] As `adm-labops`: PIM > My roles > Groups > PIM-AWS-Lab-Admins > Activate, with a reason. → Active for 2 hours. **LIVE**
2. [PC] Wait for SCIM (Entra > the AWS app > Provisioning logs: the member added). Then My Apps > AWS. → The LabAdministrator permission set. **LIVE**
3. [PC, WSL] Session Manager apply: [`lab/terraform/aws/README.md`](../../lab/terraform/aws/README.md), "Session Manager", steps 2 and 3. The same plan updates the operator's `guardrails` policy in place (v3 and v4). → A shell on the instance, no SSH port. **LIVE**
4. [PC, WSL] As the operator: `lab/scripts/operator/op aws iam get-role-policy --role-name contoso-lab-operator --policy-name guardrails --query 'PolicyDocument.Statement[].Sid'`. → The list has `NoAuditTampering`, `NoServerShell` and `NoSessionLogTampering`. Then `lab/scripts/operator/op aws ssm start-session --target <instance id>`. → AccessDenied, "explicit deny". **LIVE**
5. [PC] AWS console > Systems Manager > Session Manager > Session history. → The session, logged under the Entra person's name. **LIVE**
6. [PC, WSL] The same README, step 4: the clean-up plan. → "19 to destroy" and nothing else. **LIVE**
7. [PC] Azure: show `lab/terraform/envs/bootstrap/least-privilege.tf`. → **RECORD:** [`lab/evidence/azure-least-privilege/20261107T0230Z/`](../../lab/evidence/azure-least-privilege/20261107T0230Z/).

## Say this (in your own words)

- For people, AWS administration is a 2-hour PIM-for-Groups activation in Entra: SCIM copies the group to IAM Identity Center, which gives the LabAdministrator permission set. Root is not used, and root has no MFA until I add a hardware key (task B17). (ADR 0025)
- In the first run my own automation role still had standing admin and opened a server shell with no activation. Today I applied its deny. It still keeps AdministratorAccess minus IAM, Identity Center, server shells and audit changes, so it can still stop or change the server itself. (E126, ADR 0030)
- `adm-labops` is an automation account that my helper scripts drive. It activates AWS admin with no approval, because I am the only real person here, and borrows the narrow Azure VM operator role through PIM: start, stop and read, no run command. (ADR 0025, E153)

## If it goes wrong

- No access after the activation: SCIM copies the member on its cycle. Use provision on demand for the user.
- `aws sso login --profile idlab-labadmin` fails: the activation is not active yet, or SCIM has not run.
- The operator's shell opens in step 4: the guardrails update did not apply. STOP and apply `-target=aws_iam_role_policy.entra_operator_guardrails` with `idlab-labadmin`.
- The clean-up plan shows anything but 19 destroys: STOP. Never destroy the guardrails policy (README step 4).

## Undo

The activation ends by itself after 2 hours. Step 6 removes the Session Manager resources. The guardrails stay.

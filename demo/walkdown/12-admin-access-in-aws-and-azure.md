# 12. Admin access in AWS and Azure

Day 13 · 2 h · cost: real AWS money (Paid plan, $0 credit): 4 interface endpoints at $0.01 an hour each plus a `t4g.micro`, about $0.15 for 2 hours; destroy them the same day. Azure $0

## Ticket (open it first)

- **Summary:** Ch12: AWS admin through a 2-hour PIM activation; Session Manager shell; a narrow Azure operator role
- **Priority:** Medium
- **Request:** AWS admins use no root and no standing role: they activate PIM-AWS-Lab-Admins for 2 hours, and the only way to a server is a logged Session Manager shell. In Azure, the operator holds a narrow role only.
- **Done when:** An activation gives AWS access, a Session Manager session is logged, and the access is gone after the window.

## Must already exist

Chapter 3 (AWS app, SCIM job running, `enable_pim_aws_admin`). Task B7 (AWS bill read; the account is on the Paid plan, $0 credit, so the instance costs real money). `aws sso login --profile idlab-admin` works in WSL.

## Steps

1. [PC] As `adm-labops`: PIM > My roles > Groups > PIM-AWS-Lab-Admins > Activate, with a reason. → Active for 2 hours. **LIVE**
2. [PC] Wait for SCIM (Entra > the AWS app > Provisioning logs: the member added). Then My Apps > AWS. → The LabAdministrator permission set. **LIVE**
3. [PC, WSL] Session Manager apply: [`lab/terraform/aws/README.md`](../../lab/terraform/aws/README.md), "Session Manager", steps 2 and 3. → A shell on the instance, no SSH port. **LIVE**
4. [PC] AWS console > Systems Manager > Session Manager > Session history. → The session, logged. **LIVE**
5. [PC, WSL] The same README, step 4: the clean-up plan. → "19 to destroy" and nothing else. **LIVE**
6. [PC] Azure: show `lab/terraform/envs/bootstrap/least-privilege.tf`. → **RECORD:** [`lab/evidence/azure-least-privilege/20261107T0230Z/`](../../lab/evidence/azure-least-privilege/20261107T0230Z/).

## Say this (in your own words)

- AWS administration is a 2-hour PIM-for-Groups activation in Entra: the group goes by SCIM to IAM Identity Center, which gives the LabAdministrator permission set. The root user is not used. (ADR 0025)
- Code review found that the operator could make a second role with full admin and escape its own Deny rules. Now an account-wide Deny stops every IAM write. (field note 8)
- The operator is denied IAM and Identity Center writes, so it cannot mint another admin path. (ADR 0025)

## If it goes wrong

- No access after the activation: SCIM copies the member on its cycle. Use provision on demand for the user.
- The clean-up plan shows anything but 19 destroys: STOP. Never destroy the guardrails policy (README step 4).

## Undo

The activation ends by itself after 2 hours. Step 5 removes the Session Manager resources.

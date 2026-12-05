# D03. Linux in the same identity system

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Backlog · 2 h · cost: about $0.11 for a 3-hour session; $0.17/day while stopped (disk and IP) until the undo PR · no DC01 · **the one public management port in the lab**: SSH from the operator's own address, while this VM exists (ADR 0072 amendment)

## Ticket (open it first)

- **Summary:** D03: SSH to a Linux server with Entra ID; sudo only after a PIM activation
- **Priority:** Medium
- **Request:** No copied SSH keys on servers. Staff sign in with their Entra account; sudo only through PIM; every sign-in in the logs; an alarm if anyone uses a local account.
- **Done when:** A user signs in without sudo, activates PIM and gets sudo, and a local-account sign-in raises the alarm.

## Must already exist

Chapter 7 part 1, chapter 9 (PIM working), chapter 16 (workspace and rules). Azure CLI with the `ssh` extension (`az extension add --name ssh`). Your current public IP in the pipeline config vault (`tf-operator-ip-ranges`, a JSON list of /32 entries): port 22 is opened to its first entry. Check it with your own IP (`curl -4 ifconfig.me`); to change it, `printf '%s' '["<your IP>/32"]' | lab/scripts/operator/set-pipeline-config.sh <vault> tf-operator-ip-ranges` (stdin only, never committed). Not on an N02 day: N02 empties that list.

## Steps

1. [PC, WSL] Make the bootstrap key: `ssh-keygen -t ed25519 -f /tmp/lnx -N ""`. Keep `/tmp/lnx` (the private half) until step 9; it never leaves the PC. **LIVE**
2. [PC] PR flow, branch `kan-d03-linux`. In `lab/terraform/envs/dev/lab.tfvars`: `enable_linux_entra_vm = true` and `linux_admin_ssh_public_key = "<the one line of /tmp/lnx.pub>"` (a public key is not secret). There is no IP to set: the plan takes the first entry of `operator_ip_ranges` from the pipeline config vault, so the address never appears in the repository or in the plan comment. → The plan adds the VM, the extension, the NSG rule (its source shows as sensitive), Linux-Users (standing User Login) and PIM-Linux-Admins (eligible Admin Login). **LIVE**
3. [PC] Add a test user to Linux-Users and to PIM-Linux-Admins. **LIVE**
4. [PC] As the test user: `az login`, then `az ssh vm -n vm-lnx01 -g rg-identity-lab`. → A shell. `whoami` shows the UPN. **LIVE**
5. [VM] `sudo -l`. → Refused. **LIVE**
6. [PC] Entra admin center > ID Governance > Privileged Identity Management > My roles > Azure resources > Virtual Machine Administrator Login (vm-lnx01) > Activate, reason = ticket. → Active. Sign out of the VM and in again. (check on the day: wait time) **LIVE**
7. [VM] `sudo apt-get update`. → Works. Log Analytics: `Syslog | where ProcessName == "sudo"` shows the UPN and the command. **LIVE**
8. [PC, WSL] Local account test: `ssh -i /tmp/lnx lnxbreakglass@<vm ip>`, then exit. → Within 15 minutes `linux-local-account-signin.kql` returns a High row. **LIVE**
9. [PC, WSL] `shred -u /tmp/lnx /tmp/lnx.pub`. → No local key exists any more. **LIVE**

## Say this (in your own words)

- Owner or Contributor on the VM does not give a login; only the two VM login roles do, and the admin one is PIM-eligible only. (Learn, "Sign in to a Linux VM with Entra ID"; ADR 0072)
- `az ssh vm` gets a short-lived OpenSSH certificate from Entra, so no key is copied to the server. (same Learn page)
- AD join with SSSD also works, but every login then depends on the DC and gets no Conditional Access or PIM. (ADR 0072)
- This VM is the lab's one public management port: SSH from my own address only, for the hours the VM exists. The Tier-0 servers have none. (ADR 0072 amendment, ADR 0065)

## If it goes wrong

- "Azure role not assigned": the activation has not reached the VM yet, or the user is not in the group. Wait 5 minutes, sign in again.
- Extension exit code 22: the managed identity is off. The module turns it on; re-apply.
- `az ssh vm` times out: your public IP changed. Write the new /32 to `tf-operator-ip-ranges` (Must already exist), then re-run the last apply (Actions > terraform-apply > Re-run).
- No Syslog rows: the agent takes up to 15 minutes after the first apply.

## Undo

PIM > deactivate. PR: `enable_linux_entra_vm = false` and clear `linux_admin_ssh_public_key` (deletes the VM, disk, IP, NSG, VNet, both groups and the eligibility). Nothing bills after that.

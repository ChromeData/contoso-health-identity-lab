# ADR 0072: Linux servers sign in with Entra ID; sudo only through PIM

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT. `modules/linux-entra-vm` (mocked tests 7/7), wired in `envs/dev/additions-iddepth.tf` behind `enable_linux_entra_vm` (root test 3/3; 4/4 after the amendment below), `lab/kql/linux-local-account-signin.kql` (harness cases; KqlLite 7/7). Never applied. Backlog chapter D03.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario. Not a real employer.

## Context

Hospitals run Linux: PACS and imaging servers, interface engines, lab
systems. On most of them, SSH keys are copied by hand, never expire and
outlive the people who hold them. The lab so far has only Windows and SaaS.

Microsoft (Learn, "Sign in to a Linux virtual machine in Azure by using
Microsoft Entra ID and OpenSSH", updated 2026-11-10):
- the `AADSSHLoginForLinux` extension plus a system-assigned managed
  identity; `az ssh vm` gets a short-lived OpenSSH certificate from Entra;
- two Azure roles: Virtual Machine Administrator Login (sudo) and Virtual
  Machine User Login (no sudo); Owner or Contributor alone gives no login;
- Conditional Access applies to the app "Azure Linux VM Sign-In";
- at least 1 GB of memory, or the extension install fails.

## Options considered

1. **Entra ID login with Azure RBAC, admin role through PIM (chosen).**
2. **Join Linux to Active Directory with SSSD and realmd.** Kerberos and
   AD groups, sudo rules from AD groups. Works on-premises without Azure.
   But it ties every Linux login to DC01's availability, keeps passwords
   and keytabs, and gets none of Conditional Access, PIM or the Entra
   sign-in log. The right choice for Linux that is not in Azure or Arc.
3. **Local accounts with SSH keys in a vault.** What ADR 0036 retired for
   Windows. Key sprawl with extra steps.

## Decision

1. One Ubuntu 24.04 VM, `Standard_B2ats_v2` (2 vCPU, 1 GiB: the smallest
   size that meets the 1 GB minimum), its own VNet, port 22 only from the
   operator's /32, evening auto-shutdown.
2. `Linux-Users` holds standing Virtual Machine User Login on the VM.
3. `PIM-Linux-Admins` is ELIGIBLE (PIM for Azure resources) for Virtual
   Machine Administrator Login on the VM. Sudo exists only during an
   activation. Terraform makes no standing admin assignment (a test pins it).
4. The bootstrap local account keeps no usable key: its key pair is made for
   the build and the private half is deleted. Any accepted local sign-in
   raises `linux-local-account-signin.kql` (High for the bootstrap account,
   root or a password).
5. Evidence: the auth and authpriv syslog facilities go to the lab workspace
   (Azure Monitor Agent and a data collection rule). sshd logs each sign-in;
   sudo logs each command with the Entra user name.

## Consequences

- **Cost:** B2ats_v2 $0.0094/h, Standard public IP $0.005/h, S4 HDD
  $1.536/month (Azure retail price API, eastus2, read 2026-12-05). A 3-hour
  session costs about $0.11. While stopped: disk and IP still bill, about
  $0.17 a day. The flag off deletes all of it.
- **Activation timing.** A role activated in PIM may take some minutes
  before `az ssh vm` sees it, and an open session may keep sudo after the
  activation ends. verify: both on the day (D03 steps 6 and 8); the sudo
  log records the commands either way.
- **Role scope.** Learn recommends resource-group scope or higher (role
  assignment limits). The lab scopes to one VM on purpose; a fleet uses one
  resource group per tier.
- **Licences:** the extension and Azure RBAC need no Entra licence; PIM for
  Azure resources needs Entra ID P2 (in the Microsoft 365 E5 trial);
  Conditional Access needs P1.
- **Not built:** a Conditional Access policy for "Azure Linux VM Sign-In",
  Azure Arc servers, session recording of the shell.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| A Linux-Users member signs in with `az ssh vm`; `sudo` is refused | terminal, syslog | fill after running |
| After a PIM activation the same user runs `sudo`; syslog shows the UPN | syslog, PIM audit | fill after running |
| A local-account sign-in raises the alarm | `linux-local-account-signin.kql` | fill after running |

## Amendment 2026-12-05: where the SSH source comes from, and the one public port (review 2)

- **The source address comes from the pipeline config vault.** The first
  version read `linux_allowed_ssh_source_ip` from a `TF_VAR_` on the PC.
  The plan and apply run on GitHub, so that value never reached them; the
  only way left was to commit the operator's home address to the public
  repository. The root now passes the first entry of `operator_ip_ranges`
  (pipeline config vault, `sensitive`), the same value that the Key Vault
  firewall and the DC01 rules already use. The module input is sensitive
  too, so the plan comment shows no address. The variable
  `linux_allowed_ssh_source_ip` is gone. The public key is not secret and
  goes in `lab.tfvars` in the chapter's PR.
- **The one public management port, said plainly.** Port 22 on this VM is
  the only management port in the lab that the internet can reach, from
  one /32, while the VM exists. The Tier-0 and Tier-1 servers have none:
  people reach DC01 through Bastion only (ADR 0013 amendment, ADR 0065).
  This VM is a Tier-2 test server in its own VNet with no route to DC01.
  Bastion's native client (`az network bastion ssh --auth-type AAD`) would
  remove the public port, but Bastion lives in `vnet-identity-lab`, which
  this VNet is not peered to, and it adds $0.45 an hour. The chapters say
  "no public management port on Tier 0" (N06), not "anywhere".

## Revisit trigger

- Linux outside Azure (on-premises imaging servers): Azure Arc, or SSSD for
  hosts that cannot be Arc-enabled.

## Evidence

- `lab/terraform/modules/linux-entra-vm/`, `lab/terraform/envs/dev/additions-iddepth.tf`
- `lab/kql/linux-local-account-signin.kql`, `lab/monitoring/kusto-harness/cases/linux-local-account-signin.json`
- Runbook: `demo/walkdown/backlog/D03-linux-in-the-same-identity-system.md`

## Sources (read 2026-12-05)

- https://learn.microsoft.com/en-us/entra/identity/devices/howto-vm-sign-in-azure-ad-linux
- https://prices.azure.com/api/retail/prices (Virtual Machines, Storage, IP Addresses; eastus2)
- https://learn.microsoft.com/en-us/azure/azure-monitor/reference/tables/syslog (columns; updated 2026-07-28)

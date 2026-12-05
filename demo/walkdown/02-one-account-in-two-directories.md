# 2. One account in two directories

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Day 2 (build DC01) and Day 3 (Cloud Sync, record) · 3 h build, 20 min record · cost: DC01 about $0.17 an hour, NAT gateway about $1.10 a day from Day 2

## Ticket (open it first)

- **Summary:** Ch02: build DC01 and sync AD to Entra with Cloud Sync
- **Priority:** Highest
- **Request:** Build the domain controller for `corp.contosohealthlab.com`, install the Cloud Sync agent, and sync one OU to the new tenant.
- **Done when:** A user made in AD shows in Entra with source "Windows Server AD".

## Must already exist

Free tier applied (chapter 21). `contosohealthlab.com` verified in the new tenant (Day 0 line 5). The 48-hour object cap is over (Day 2).

## Steps

1. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-02-dc`: in `lab/terraform/envs/dev/lab.tfvars` set `enable_dc = true` and `enable_dc_run_command_alert_mail = true`. The second flag is a `[tf]` change like the first (a file in `lab/terraform/`: the PR runs the plan, the merge runs an apply). It mails `alert_email` on each Run Command against DC01 ([11](11-harden-active-directory.md) step 5); the plan stops if `alert_email` is empty. → The plan adds `vm-dc01`, its disks, `natgw-vm-dc01`, the shutdown schedule and the Run Command alert with its action group. **LIVE**
2. [PC, WSL] Promote the forest and configure the domain: [`lab/scripts/dc/README.md`](../../lab/scripts/dc/README.md), "Run it": `01-Install-ADDSForest.ps1`, then `02-Configure-Domain.ps1`, through `az vm run-command` / `run-on-dc.py`. Give `02-Configure-Domain.ps1` `--param VaultAccounts=tier0-only` with `run-on-dc.py`, or `"VaultAccounts=tier0-only"` in `--parameters`. It skips the Vault-era accounts (`svc-backup`, the ServiceAccounts OU delegation), as `-SkipVaultAccounts` does (run-command parameters are strings, so the switch itself cannot pass). It makes `tier0-admin-01` and `-02`, which the Delinea vault of [chapter 31](31-a-real-pam-vault.md) takes over and rotates, and the vault's reconcile account `svc-vault-rotator`: Reset Password on AdminSDHolder only, password to Key Vault only. That account is Tier 0. If chapter 31 is dropped, use `VaultAccounts=skip`. → "Forest created", then the OUs and tier groups, the line "Vault stand-in accounts and their AdminSDHolder delegation skipped", the line "PAM vault accounts (chapter 31)" and the line "Reconcile delegation applied (AdminSDHolder)". **LIVE (build, no camera)**
3. [PC, WSL] Install the agent: `run-on-dc.py lab/scripts/dc/04-Install-CloudSyncAgent.ps1`. → The agent registers. Then the AD to Entra configuration, scoped to two OUs only (never `ServiceAccounts` or `PrivilegedAccounts`):
   ```bash
   python3 -I lab/scripts/dc/configure-sync.py cloudsync --domain corp.contosohealthlab.com \
     --ou "OU=Workforce,DC=corp,DC=contosohealthlab,DC=com" \
     --ou "OU=Disabled,DC=corp,DC=contosohealthlab,DC=com"
   ```
   → The configuration, password hash sync, the hire date and leave date mappings, started. The HR to AD half (`configure-sync.py hrapp`) is chapter 1, "Before the hire", step H2. **LIVE (no camera)**
4. [PC] Entra admin center > Identity > Hybrid management > Microsoft Entra Connect > Cloud sync. → The configuration is Healthy; the agent is Active. **LIVE**
5. [PC] Day 3, after chapter 1: Identity > Users > Sam Rivera. → "On-premises sync enabled: Yes". **LIVE**

## Say this (in your own words)

- I chose Cloud Sync, not Connect Sync: a light agent on the DC, with the configuration in the cloud. (ADR 0001)
- The account goes to AD first and to Entra at the next sync cycle. In the OrangeHRM test hire on 2026-11-07, AD had the account 1 min 31 s after HR's last click, and Entra 16 min 36 s after it. (E174)
- A nightly VM shutdown once paused sync for six days: when the agent is offline, Microsoft quarantines the job, and it stays paused until someone clears it. (field note 4)

## If it goes wrong

- Apply fails with "directory object quota limit": the tenant is less than 48 hours old. Wait, then start a new apply run as the bot, `bash lab/scripts/operator/github-bot/bot-gh gh api repos/ChromeData/contoso-health-identity-lab/dispatches -f event_type=apply-main`, and approve it. Do not click Re-run yourself: "Prevent self-review" then stops your approval. (SIGNUP-KIT)
- Cloud sync shows "Quarantine": [PC, WSL] `lab/scripts/demo/preflight.sh` clears it and checks the jobs. (field note 4)
- The agent install fails: DC01 has no outbound path. Check that the NAT gateway exists.

## Undo

PR `enable_dc = false` (Day 11). It deletes DC01 and the NAT gateway. Delete the Cloud sync configuration in the portal.

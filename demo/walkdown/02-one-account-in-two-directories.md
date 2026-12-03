# 2. One account in two directories

Day 2 (build DC01) and Day 3 (Cloud Sync, record) · 3 h build, 20 min record · cost: DC01 about $0.17 an hour, NAT gateway about $1.10 a day from Day 2

## Ticket (open it first)

- **Summary:** Ch02: build DC01 and sync AD to Entra with Cloud Sync
- **Priority:** Highest
- **Request:** Build the domain controller for `corp.contosohealthlab.com`, install the Cloud Sync agent, and sync one OU to the new tenant.
- **Done when:** A user made in AD shows in Entra with source "Windows Server AD".

## Must already exist

Free tier applied (chapter 21). `contosohealthlab.com` verified in the new tenant (Day 0 line 5). The 48-hour object cap is over (Day 2).

## Steps

1. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-02-dc`: in `lab/terraform/envs/dev/lab.tfvars` set `enable_dc = true`. → The plan adds `vm-dc01`, its disks, `natgw-vm-dc01` and the shutdown schedule. **LIVE**
2. [PC, WSL] Promote the forest and configure the domain: [`lab/scripts/dc/README.md`](../../lab/scripts/dc/README.md), "Run it": `01-Install-ADDSForest.ps1`, then `02-Configure-Domain.ps1`, through `az vm run-command` / `run-on-dc.py`. → "Forest created", then the OUs and tier groups. **LIVE (build, no camera)**
3. [PC, WSL] Install the agent: `run-on-dc.py lab/scripts/dc/04-Install-CloudSyncAgent.ps1`, then `python3 -I lab/scripts/dc/configure-sync.py`. → The agent registers. **LIVE (no camera)**
4. [PC] Entra admin center > Identity > Hybrid management > Microsoft Entra Connect > Cloud sync. → The configuration is Healthy; the agent is Active. **LIVE**
5. [PC] Day 3, after chapter 1: Identity > Users > Sam Rivera. → "On-premises sync enabled: Yes". **LIVE**

## Say this (in your own words)

- I chose Cloud Sync, not Connect Sync: a light agent on the DC, with the configuration in the cloud. (ADR 0001)
- The account goes to AD first and to Entra at the next sync cycle. In the first measured leaver, AD acted 7 seconds after HR. (E52)
- A nightly VM shutdown once paused sync for six days: when the agent is offline, Microsoft quarantines the job, and it stays paused until someone clears it. (field note 4)

## If it goes wrong

- Apply fails with "directory object quota limit": the tenant is less than 48 hours old. Wait, then re-run the apply. (SIGNUP-KIT)
- Cloud sync shows "Quarantine": [PC, WSL] `lab/scripts/demo/preflight.sh` clears it and checks the jobs. (field note 4)
- The agent install fails: DC01 has no outbound path. Check that the NAT gateway exists.

## Undo

PR `enable_dc = false` (Day 11). It deletes DC01 and the NAT gateway. Delete the Cloud sync configuration in the portal.

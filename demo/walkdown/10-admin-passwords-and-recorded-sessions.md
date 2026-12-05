# 10. Admin passwords and recorded sessions

Day 10 · 2 h 30 min (Bastion create takes about 11 minutes, delete about 9) · cost: Bastion Premium $0.45 an hour, about 1 hour; DC01 running

## Ticket (open it first)

- **Summary:** Ch10: secrets in Key Vault, no password in state, a recorded admin session through Bastion
- **Priority:** Medium
- **Request:** Show that admin secrets live in Key Vault, that nobody reads a Tier-0 secret without an approved activation, and that Terraform keeps no copy. Then record one session to DC01 through Azure Bastion: a named Tier-0 admin, an approved PIM activation, a named AD account. Delete Bastion the same hour.
- **Done when:** The operator's read of `dc01-admin-password` is refused, Key Vault Secrets Officer has no standing person, the state-leak run passes, the recording of the named session plays back, and Bastion no longer exists.

## Must already exist

- Chapters 2, 9 and 11 (`t0-adm-01` exists; its password is in Credential Manager, `contoso-lab-ad-t0-adm-01`). DC01 started.
- A PR that sets `enable_pim_azure_resources` and `enable_pim_keyvault_officers` to `true`. Apply it as yourself (Owner), not by CI: the APPLY identity cannot write Azure PIM policies ([`modules/pim/README.md`](../../lab/terraform/modules/pim/README.md), "Who may apply what"). **NOT REHEARSED.**
- `adm-ava.lin` is a member of `PIM-Azure-RG-Contributors` and `PIM-KeyVault-Secrets-Officers` (the same README, "Post-apply"). `PIM-Approvers-Tier0` holds a person who is not Ava.
- [PC, WSL] `export LAB_SUBSCRIPTION_ID=<AZURE_SUBSCRIPTION_ID> LAB_TENANT_ID=<new tenant id> LAB_TENANT_DOMAIN=<ONMICROSOFT_DOMAIN>` (values from `lab/setup/handback.env`). Without them, `run.sh` and `capture.sh` refuse the new tenant.
- The owner steps, once: `BASTION_ADMIN_UPN=adm-ava.lin@<ONMICROSOFT_DOMAIN> lab/scripts/operator/op bash lab/bastion/capture.sh owner-steps`. Do what it prints: the reviewer `adm-mei.tanaka` gets three eligible roles, Ava gets eligible Reader on `rg-lab-sandbox`.

## Steps

1. [PC, WSL] No write session open. `lab/scripts/operator/op az keyvault secret show --vault-name kv-idlab-<suffix> -n dc01-admin-password --query id -o tsv`. → 403 `ForbiddenByRbac` (ADR 0030, R4 live proof). Never print a secret value. **LIVE**
2. [PC] As `adm-ava.lin`: PIM > My roles > Azure resources > Key Vault Secrets Officer on `kv-idlab-<suffix>` > Activate, 1 hour, reason and ticket. → Pending approval. As the Tier-0 approver: PIM > Approve requests > Approve. → Active. Then Deactivate. **LIVE**
3. [PC] Remove the standing holder: repo Variable `TF_KV_SECRETS_OFFICER_IDS` = `[]`, and `key_vault_secrets_officer_ids = []` in your `envs/dev/terraform.tfvars`. PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-10-kv-no-standing`. → The plan destroys `module.keyvault.azurerm_role_assignment.kv_secrets_officer[...]` and nothing else. **LIVE**
4. [PC] Azure portal > Key vaults > `kv-idlab-<suffix>` > Access control (IAM) > Role assignments. → No person holds Key Vault Secrets Officer; `PIM-KeyVault-Secrets-Officers` is under Eligible assignments. **LIVE**
5. [PC, WSL] Open the operator write session (`envs/operator`, `operator_write_session`). Then [`lab/secrets/state-leak/README.md`](../../lab/secrets/state-leak/README.md), "Run it". → The secret value is not in the state. **LIVE**
6. [PC, WSL] `lab/scripts/operator/op bash lab/bastion/capture.sh up`. Start a timer. → Bastion Premium created (about 11 minutes). **LIVE**
7. [PC] As `adm-ava.lin`: Azure portal > `vm-dc01` > Connect > Bastion. → 403. PIM > My roles > Azure resources: activate Contributor on `rg-identity-lab` (1 hour, reason and ticket; the Tier-0 approver approves), and Reader on `rg-lab-sandbox`. → Both active. **LIVE**
8. [PC] `vm-dc01` > Connect > Bastion. Username `t0-adm-01`, password from Credential Manager `contoso-lab-ad-t0-adm-01`. Run `whoami & hostname`. → `corp\t0-adm-01` and `DC01`. **LIVE**
9. [PC, WSL] `… capture.sh playback-on`. [PC] As `adm-mei.tanaka`: activate her three roles, then Bastion > Settings > Session recordings > View recording. → The session plays. **LIVE**
10. [PC, WSL] `… capture.sh down`. → Bastion, its IP and the sandbox grants are gone (read back). Stop the timer. Close the write session. **LIVE**

## Say this (in your own words)

- I use Microsoft's own tools for PAM: Key Vault for secrets, Bastion Premium for recorded sessions only while capturing, Windows LAPS, Intune EPM and PIM. In the first run Bastion existed for about 58 minutes, about $0.45. (ADR 0036, E133)
- The first two recorded sessions used the shared built-in `contosoadmin` after a Reader activation with no approval: that gated a portal page, not the domain admin power. This one uses a named admin, an approved Tier-0 activation and a named AD account. I play the admin and the approver, so the approval shows the mechanics, not independence. (E133, E186, ADR 0036)
- Before step 3, my build account held Key Vault Secrets Officer all day. Now nobody does: a person activates it, with approval. (ADR 0036, ADR 0030)
- Two limits stay in this run. Any host in the virtual network can still open RDP and WinRM to DC01: its NSG keeps Azure's default rule AllowVnetInBound. And the alarm `dc-logon-outside-operator-allowlist` stays off (`itdr_exclude_rules`): it now skips the Bastion subnet in the repo, but that fix is not deployed. Backlog chapter [N06](backlog/N06-tier0-admin-path-bastion-only.md) closes the network path, behind a flag that is off, and deploys the alarm for Bastion-only logons. (ADR 0065)

## If it goes wrong

- Windows refuses `t0-adm-01` ("The logon attempt failed"): it is in Protected Users, which refuses NTLM, and the Bastion path has used NTLM (`lab/scripts/dc/hardening/README.md`). Record the refusal and say it. Do not take `t0-adm-01` out of Protected Users. Use `contosoadmin` only as a stated exception.
- The activation stays "Pending approval": the approver must be in `PIM-Approvers-Tier0`, and PIM never lets the requester approve.
- DC01's Bastion page says no access for up to 25 minutes after the activation: wait and reload. (`lab/bastion/README.md`)
- Playback says "Unable to get blob SAS URL": the reviewer needs the storage account key role. (`lab/bastion/README.md`)
- `run.sh` or `capture.sh` says "not the lab subscription/tenant": the three `LAB_*` values are not exported.
- **Bastion still exists at the end of the day: delete it before you stop.** It bills by the hour.

## Undo

`capture.sh down`. Check Azure portal > Bastions: none. Deactivate any activation that is still on.

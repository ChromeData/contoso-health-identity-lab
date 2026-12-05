# 14. Service accounts and robots

Day 5 · 45 min · cost: $0

## Ticket (open it first)

- **Summary:** Ch14: inventory the apps and managed identities and give each app an owner
- **Priority:** Medium
- **Request:** List all app registrations, managed identities and third-party apps in the new tenant, with findings by severity. Record two named owners for each app in scope; the Tier-0 pipeline identities are owned by a role.
- **Done when:** The second inventory run shows 0 identities with no owner.

## Must already exist

Chapters 3 and 4 (the apps exist) and 9 (the `adm-` accounts). The owner register [`lab/iga/nhi-owners.json`](../../lab/iga/nhi-owners.json) names owners by account name, not by object id. It says who answers for each app and why; editing it adds no owner in Entra. The owners in Entra come from three places, set in steps 3 to 6.

## Steps

1. [PC] `lab/scripts/powershell/06-NHI-Inventory.ps1` (first run, no owner register). → Counts by type and findings by severity; some with no owner. **LIVE**
2. [PC] Open the CSV. Pick the ones with no owner. **LIVE**
3. [PC, WSL] Read the object ids of `adm-ava.lin`, `adm-mei.tanaka` and `adm-raj.patel`: `lab/scripts/operator/op az ad user show --id adm-ava.lin@<domain> --query id -o tsv` (the same for the other two). Write them in the ticket, not in the repo. **LIVE (no camera)**
4. [PC, WSL] The apps of `modules/apps` (AWS, ServiceNow, ServiceNow - Provisioning, Clinical Portal, okta-clinic-idp): `printf '%s' '["<ava id>","<mei id>"]' | lab/scripts/operator/set-pipeline-config.sh <pipeline config vault> tf-app-owner-object-ids`. The vault name is the repo Variable `TF_PIPELINE_CONFIG_VAULT`. Then start the apply as the bot: `bash lab/scripts/operator/github-bot/bot-gh gh api repos/ChromeData/contoso-health-identity-lab/dispatches -f event_type=apply-main`. Then the run > Review deployments > Approve (P10 in [19](19-change-access-with-code.md)). → The plan changes only the owners of those apps. **LIVE**
5. [PC, WSL] The HR provisioning app: in `lab/terraform/envs/bootstrap/terraform.tfvars` (gitignored) set `hr_provisioning_owner_object_ids = ["<ava id>", "<raj id>"]`. Then `lab/setup/after-signup.sh --yes --only=B` (it keeps settings added after setup). → Two owners on "Contoso HR Inbound Provisioning". **LIVE (no camera)**
6. [PC, WSL] The Cloud Sync app (`corp.contosohealthlab.com`): the Graph step in `postApplyStep` of `nhi-owners.json`, as the lab operator. `adm-ava.lin` owns the registration and its service principal; `adm-raj.patel` owns the registration only. Example: `lab/scripts/operator/op az rest --method post --url "https://graph.microsoft.com/v1.0/applications/<app object id>/owners/\$ref" --body '{"@odata.id":"https://graph.microsoft.com/v1.0/directoryObjects/<ava id>"}'`. **LIVE (no camera)**
7. [PC] Run it again with `-OwnersRegisterPath lab/iga/nhi-owners.json`. → 0 with no owner. The register row "P2P Server" matches nothing yet: Entra makes that app when the first device joins. In the first run that was the Intune VM, which this run does not build; here the first join is the VM of chapter 32 (Day 12). Give it its two owners then, with step 6. **LIVE**
8. [PC] Change `nhi-owners.json` only if a person or a reason changes (names, never ids). Then PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-14-nhi-owners`. → Docs-only plan: `terraform plan` shows Skipped. **LIVE**
9. [PC] Entra > Enterprise applications > App management policies (or `post-apply/Set-AppGovernancePolicy.ps1` output). → No new secrets, 180-day certificates. **LIVE**

## Say this (in your own words)

- The first inventory found 19 non-human identities and 27 findings; 8 had no accountable person. (E70)
- After the owner work the re-run found 0 without an owner: 8 apps have two named owners, and the 5 Tier-0 pipeline identities have no Entra owner on purpose, a role owns them. Managed identities and vendor apps are out of scope. (E70a, ADR 0018)
- User-type service accounts are not in this inventory: `svc-soc-automation`, `adm-labops`, and the AD accounts `svc-backup` and `svc-vault-rotator`. Nothing rotates the AD two since Vault was retired. (E70, ADR 0036)

## If it goes wrong

- The script lists Microsoft's own apps: they are counted, not listed. That is by design. (E70)
- A docs-only PR is stuck on "Pending": it should not be; the plan job reports Skipped. Re-run the checks.
- The re-run still shows an app with no owner: its owner list lives in another place than you set. `nhi-owners.json`, column `managedBy`, names the place for each app.

## Undo

Nothing to undo: the inventory only reads.

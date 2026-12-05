# lab/bloodhound: a defensive attack-path review of the lab domain

BloodHound Community Edition (SpecterOps, Apache-2.0) on the owner's PC, fed by SharpHound (GPL-3.0) run on DC01.
The purpose is assessment and remediation of the owner's own lab domain: find the shortest paths to Tier 0, classify each one, fix what is unintended, scan again.
Design: [ADR 0078](../docs/adr/0078-ad-attack-path-review-bloodhound.md). Runbook: [D09](../../demo/walkdown/backlog/D09-reviewing-attack-paths-in-active-directory.md).

## Run

```bash
bash lab/bloodhound/up.sh          # start; UI on http://127.0.0.1:8080/ui/login
bash lab/bloodhound/up.sh down     # stop (data kept)
bash lab/bloodhound/up.sh purge    # stop and delete the data
```

- SpecterOps' compose example, pinned to 9.10.1 and checked by SHA-256.
- All ports bind to 127.0.0.1.
- The database passwords come from the lab's secret store (`contoso-lab-bhce-pg`, `contoso-lab-bhce-neo4j`).
- The first start prints the admin password once in the container log. Store it as `contoso-lab-bhce-admin`.

`CONTOSO_BHCE_FAKE_SECRETS=1 CONTOSO_BHCE_HOME=$(mktemp -d) bash lab/bloodhound/up.sh config` checks the compose file with no secrets and starts nothing. It passed on 2026-12-05.

## Collect and fix (on DC01, through Run Command)

| Script | What it does |
|---|---|
| [`transfer.sh`](transfer.sh) | A throwaway private storage account for the zip (`up`, `url`, `get`, `down`): shared key off, firewall Deny with DC01's NAT address and the PC only, a one-hour create-and-write SAS for one blob. Never the WORM evidence store. Test: `bash lab/bloodhound/tests/transfer.test.sh` (stub `az`) |
| [`Invoke-SharpHound.ps1`](../scripts/dc/hardening/Invoke-SharpHound.ps1) | SharpHound v2.18.0 (hash-pinned), DCOnly, uploads the zip to the one-hour URL from `transfer.sh url`, removes its Defender exclusion, leaves nothing on DC01 |
| [`Remove-StaleAttackPaths.ps1`](../scripts/dc/hardening/Remove-StaleAttackPaths.ps1) | A: `svc-vault-rotator` and its Reset Password on AdminSDHolder; absent in the current build (chapter 2), fixed with `Fix=A` only if found. B: `tier0-admin-01/02`, the vault accounts of chapter 31: report only, never changed |

Status: BUILT. Never run against DC01. Amended 2026-12-05 after review 2 ([ADR 0078](../docs/adr/0078-ad-attack-path-review-bloodhound.md), amendment).

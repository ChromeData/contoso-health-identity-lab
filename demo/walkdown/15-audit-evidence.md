# 15. Audit evidence

Day 14 · 1 h · cost: cents (storage)

## Ticket (open it first)

- **Summary:** Ch15: one workflow run files seven evidence records in the write-once store
- **Priority:** Medium
- **Request:** Prove the evidence store cannot lose a record, then file the audit evidence pack from GitHub Actions, each record with a SHA-256 hash that is read back.
- **Done when:** A delete on the store is refused, and the `evidence-pack` run says 7 of 7 records filed.

## Must already exist

The evidence store from the Day 0 free-tier PR (`enable_evidence_store = true`). Repo Variable `EVIDENCE_CLIENT_ID` (bootstrap output). A self-hosted runner label in `EVIDENCE_RUNNER`, or the store firewall refuses `ubuntu-latest` (`lab/pipelines/docs/5-setup-checklist.md`, D).

## Steps

1. [PC, WSL] `lab/setup/tenant-human-steps.sh`. → "granted … (condition: delete denied in 'evidence')". **LIVE (no camera)**
2. [PC, WSL] Upload `canary.txt`, then try to delete it: `az storage blob delete --auth-mode login …`. → The refusal, with its time. **LIVE**
3. [PC] GitHub > Actions > `evidence-pack` > Run workflow > `main`. **LIVE**
4. [PC] The run summary. → "7 of 7 records", each with its hash, read back. **LIVE**
5. [PC] Azure portal > the evidence storage account > Containers > `evidence` > `packs/`. → The new pack folder. **LIVE**

## Say this (in your own words)

- The first WORM proof: the canary upload worked, the delete was refused, and an overwrite only made a second kept version. (E06)
- The first packs filed 6 of 7 records: the PIM activation history needed a write permission to read. I read it from the audit log instead, so the evidence identity stays read-only. (field note 10, E74)
- A read-back that does not finish fails the run as "could not be checked", never "filed". (field note 9)

## If it goes wrong

- The run stops at the store firewall: `EVIDENCE_RUNNER` is not set to a runner on an allowed network.
- "6 of 7": read the manifest; it names the failed record and why. (field note 10)
- Do not lock the store (`evidence_immutability_lock_acknowledged`): a lock cannot be undone and blocks the tear-down.

## Undo

The store stays Unlocked; the tear-down deletes it with `rg-identity-lab`.

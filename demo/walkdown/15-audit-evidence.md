# 15. Audit evidence

Day 14 · 1 h · cost: cents (storage)

## Ticket (open it first)

- **Summary:** Ch15: one workflow run files seven evidence records in the write-once store
- **Priority:** Medium
- **Request:** Prove that an evidence writer cannot delete or overwrite a record, then file the audit evidence pack from GitHub Actions, each record with a SHA-256 hash that is read back. Say plainly that the store's policy stays Unlocked.
- **Done when:** The writer's delete is refused, an overwrite only adds a version, and the `evidence-pack` run says 7 of 7 records filed.

## Must already exist

The evidence store from the Day 0 free-tier PR (`enable_evidence_store = true`). Repo Variable `EVIDENCE_CLIENT_ID` (bootstrap output). A self-hosted runner label in `EVIDENCE_RUNNER`, or the store firewall refuses `ubuntu-latest` (`lab/pipelines/docs/5-setup-checklist.md`, D).

## Steps

1. [PC, WSL] `lab/setup/tenant-human-steps.sh`. → "granted … (condition: delete denied in 'evidence')". **LIVE (no camera)**
2. [PC, WSL] As the writer: upload `canary.txt`, then try to delete it: `az storage blob delete --auth-mode login …`. → The refusal, with its time. This is the writer's role (no delete), not the policy. Upload `canary.txt` again. → A second kept version. **LIVE**
3. [PC, WSL] Optional, the policy itself: give yourself Storage Blob Data Owner on the `evidence` container, try the same delete, then remove the grant. → "BlobImmutableDueToPolicy". **NOT REHEARSED**
4. [PC] GitHub > Actions > `evidence-pack` > Run workflow > `main`. **LIVE**
5. [PC] The run summary. → "7 of 7 records", each with its hash, read back, and "the evidence writers cannot change or delete these files". **LIVE**
6. [PC] Azure portal > the evidence storage account > Containers > `evidence` > `evidence-packs/`. → The new pack folder. **LIVE**

## Say this (in your own words)

- The first proof: the canary upload worked, the delete was refused because the caller had no delete role, and an overwrite only made a second kept version. The policy stays Unlocked in the lab, so an Owner could still shorten it; production locks it. (E06, ADR 0030)
- The first packs filed 6 of 7 records: the PIM activation history needed a write permission to read. I read it from the audit log instead, so the evidence identity stays read-only. (field note 10, E74)
- A read-back that does not finish fails the run as "could not be checked", never "filed". (field note 9)

## If it goes wrong

- The run stops at the store firewall: `EVIDENCE_RUNNER` is not set to a runner on an allowed network.
- "6 of 7": read the manifest; it names the failed record and why. (field note 10)
- Do not lock the store (`evidence_immutability_lock_acknowledged`): a lock cannot be undone and blocks the tear-down.

## Undo

The store stays Unlocked; the tear-down deletes it with `rg-identity-lab`.

# D09. Reviewing the attack paths in Active Directory, as a defender

Backlog · 2 h 30 min · cost: DC01 running, plus a few cents of throwaway storage for the session · needs DC01 · **run it after chapter 31**, and not on the N01 hub day

## Ticket (open it first)

- **Summary:** D09: BloodHound CE review of the lab domain; classify every path to Tier 0; fix what is unintended; re-scan
- **Priority:** High
- **Request:** Find the shortest paths from ordinary accounts to Domain Admins in our own lab domain. For each path, record whether it is by design (the vaulted Tier-0 accounts of chapter 31), a leftover to fix through the hardening scripts, or a risk we accept with a reason. Prove that each fixed path is gone.
- **Done when:** Before and after screenshots of the shortest-path search; a findings table with one row per path and its class; every fixed path absent after the re-scan; the throwaway store and the local zips deleted.

## Must already exist

- Chapter 11 (AD hardening, PingCastle score) and chapter 31 (the Delinea vault holds and rotates `tier0-admin-01` and `-02`). Without chapter 31 those accounts do not exist or are not vaulted, and the review has nothing to say about them.
- DC01 running. Not on the hub day: with N01's firewall in place, DC01's upload is dropped.
- Docker in WSL, 8 GB RAM free on the PC.
- An owner-opened operator write session (ADR 0030): `transfer.sh` makes a resource group and gives the operator a data role on it.
- `LAB_SUFFIX` set in WSL, as for the other lab names.

## Steps

1. [PC, WSL] `bash lab/bloodhound/up.sh`. Open `http://127.0.0.1:8080/ui/login`. First start: read the admin password from the log, sign in, change it, store it as `contoso-lab-bhce-admin`. **LIVE**
2. [PC, WSL] `lab/scripts/operator/op bash lab/bloodhound/transfer.sh up`. → "made stbhxfer<suffix> in rg-d09-transfer", then "container bloodhound: ready". Say: the zip is a map of the whole domain, so it goes to a private store that exists for this session only, never to the 6-year WORM evidence store. **LIVE**
3. [PC, WSL] `run-on-dc.py lab/scripts/dc/hardening/Invoke-SharpHound.ps1` (dry run). → The domain and "DCOnly". **LIVE**
4. [PC, WSL] `lab/scripts/operator/op bash lab/bloodhound/transfer.sh url before.zip | run-on-dc.py lab/scripts/dc/hardening/Invoke-SharpHound.ps1 --param Apply=yes --secret UploadUrl=stdin:UploadUrl`. → "Collector hash OK", "Uploaded", "Defender exclusion removed: yes", "Work folder deleted". **LIVE**
5. [PC, WSL] `lab/scripts/operator/op bash lab/bloodhound/transfer.sh get before.zip ~/d09/before.zip`. BloodHound CE > Administration > File Ingest > upload it. → Ingest complete. **LIVE**
6. [PC] Explore > Cypher > pre-built searches: "Shortest paths to Domain Admins", then the AD CS searches. → Screenshot. **RECORD**
7. [PC, WSL] `run-on-dc.py lab/scripts/dc/hardening/Remove-StaleAttackPaths.ps1` (report only). → "A: svc-vault-rotator does not exist"; one "B:" line for each of `tier0-admin-01` and `-02`: enabled, in Domain Admins, not delegable, password changed N days ago. **LIVE**
8. [PC] Fill the findings table (below) with one row per path from step 6. The paths that end at `tier0-admin-01/02` are by design: no person holds their password; the vault releases it after an approval and changes it at check-in (chapter 31). **RECORD**
9. [PC] For each "fix" row: if it is path A (only on a domain built before chapter 2's `tier0-only` option), run step 7 with `--param Fix=A --param Apply=yes` → PASS for each read-back; wait 5 minutes (SDProp). Any other path: open a ticket and a pull request to the hardening scripts. Do not change AD by hand on camera. If no row is "fix", say so: a clean review is a valid result. **LIVE**
10. [PC, WSL] Only if step 9 changed AD: steps 4 to 6 again with `after.zip`. → The fixed paths are gone. Screenshot. **RECORD**
11. [PC, WSL] `run-on-dc.py lab/scripts/dc/hardening/Invoke-PingCastle.ps1 --param Label=after-d09`. → The score next to chapter 11's. **LIVE**

Findings table (copy it into the ticket):

| Path (start → Domain Admins) | Class: by design / fix / accept | Reason or fix | After the re-scan |
|---|---|---|---|

## Say this (in your own words)

- I collected with SpecterOps' own collector, LDAP to the DC only, in my own lab domain, and removed its antivirus exclusion in the same run. (ADR 0078)
- Two Domain Admin accounts are standing members, but nobody holds their password: the vault rotates it and releases it after an approval. BloodHound shows the path; the control is the vault, not the group. (ADR 0050, ADR 0078 amendment)
- The domain map is sensitive, so it lived for one session in a private store and was deleted after the review. (ADR 0078 amendment)
- PingCastle scores hygiene; BloodHound shows the chains between objects. You need both. (ADR 0078)

## If it goes wrong

- Defender quarantines SharpHound anyway: stop. Record "Defender blocked the collector" as a finding; do not turn Defender off.
- The upload gets HTTP 403: DC01's traffic did not leave from its NAT address (the N01 firewall is on, or the NAT gateway is gone), or the SAS is older than one hour. Run `transfer.sh url` again; never widen the store's firewall.
- `transfer.sh up` stops at "role not active yet": wait a few minutes and run `up` again (it is safe to repeat).
- Ingest fails: the SharpHound and BloodHound versions do not match. Use the collector from the UI's "Download Collectors" page and update the pinned hash in a PR.
- A "B:" line shows a password unchanged for many days: the vault did not rotate it. That is a chapter 31 finding, not a D09 fix.

## Undo

`lab/scripts/operator/op bash lab/bloodhound/transfer.sh down` (deletes the store and every zip in it). `shred -u ~/d09/*.zip` (the local copies). `bash lab/bloodhound/up.sh purge` (deletes the graph data on the PC). A fix made in step 9 stays (it is the point). Stop DC01.

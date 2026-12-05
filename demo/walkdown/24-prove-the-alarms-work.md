# 24. Prove the alarms work

Day 8 (DC01 rows needed) · 1 h 30 min · cost: $0 in the Sentinel trial

## Ticket (open it first)

- **Summary:** Ch24: deploy the fixed Kerberoasting rule and prove it fires on the real log shape
- **Priority:** High
- **Request:** The Kerberoasting rule passed every test and could never fire on real DC01 rows. The fix is in the repo but was never deployed. Deploy it, and prove the quiet rules with tests in the real row shape.
- **Done when:** The rule is enabled in Sentinel, its 15 harness cases pass, and on the real DC01 rows the deployed query reads the tickets and gives no false alert.

## Must already exist

Chapters 2 and 16. DC01 SecurityEvent rows in the workspace: `SecurityEvent | where Computer startswith "DC01" | take 5` has rows.

## Steps

1. [PC] WSL: the harness, offline: [`lab/monitoring/kusto-harness/README.md`](../../lab/monitoring/kusto-harness/README.md) (`run.sh --accept-eula` after you read the licence). → All 15 Kerberoasting cases pass: the 9 in `cases/kerberoast-rc4-service-ticket.json` (4 older cases and 5 in the real DC01 shape) and 6 that the harness imports from `lab/scripts/monitoring/tests/fixtures/itdr-cases.json`. (`harness.py check` lists them; the evidence README's "10 old cases" are 4 + 6.) (The last full run, on the workspace engine, had 1 FAIL and 16 SKIPPED: limits of that path, `lab/kql/README.md`.) **LIVE (offline, can be done before the clock)**
2. [PC] VS Code: [`lab/kql/kerberoast-rc4-service-ticket.kql`](../../lab/kql/kerberoast-rc4-service-ticket.kql): the rule reads each column, and reads `EventData` when the column is empty. **LIVE**
3. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-24-release-dc-rules`: remove `kerberoast_rc4_service_ticket` from `itdr_exclude_rules` if it is still there (the fixed KQL file is already in `main`). Keep `tier0_logon_without_checkout` and `dc_logon_outside_operator_allowlist` excluded: their sources are gone, and when on they alert on every DC logon. → The plan adds the Kerberoasting rule with the fixed query. **LIVE**
4. [PC] Sentinel > Analytics > the Kerberoasting rule. → Enabled. **LIVE**
5. [PC] Sentinel > Logs, read-only: paste the deployed rule's query and set `LookBack = 1d`. → 0 rows: the real tickets are AES tickets for computer accounts, so no false alert. Then put `//` before the `TicketEncryptionType =~ "0x17"` line and the two `endswith "$"` lines, and run it again. → Rows: the rule now reads the real tickets (in the first run: 597 tickets in 10 rows, [`fix-in-repo/`](../../lab/evidence/detection-proof/20261201T051529Z/fix-in-repo/README.md)). **LIVE**
6. [PC] The earlier proof: [`lab/evidence/detection-proof/20261201T051529Z/README.md`](../../lab/evidence/detection-proof/20261201T051529Z/README.md). **RECORD**

No live Kerberoast in this run. The evidence plan's E51b (a roast from a lab test box against planted SPN accounts) never ran: it has no capture-log row, no script plants SPN accounts, and no runbook builds a test box. The proof is the harness (step 1) and the real rows (step 5).

## Say this (in your own words)

- Six Sentinel rules had 0 alerts. Five were proven on test events and stay quiet on the real logs. One, Kerberoasting, was broken on real-shaped rows, and I fixed it. (detection proof, 2026-12-01)
- On the real DC01 rows, the Kerberoasting rule could never fire: in all 597 real service-ticket events the columns it filtered on were empty; the values were only in `EventData`. (field note 11)
- The tests passed because I wrote the test rows from the table reference, not from a real row. Now five cases use the real shape, and the two attack cases fail against the old rule. (field note 11)
- The lesson: write at least one test row from a real row of the log. (field note 11)

## If it goes wrong

- Sentinel refuses the rule ("table has never received data"): DC01 rows have not arrived. Keep it excluded; check the AMA connector.
- Step 5 gives no rows with the filters out: no 4769 rows in the window. Check that DC01 runs and that `SecurityEvent | where EventID == 4769 | take 5` has rows, and look at `EventData`.

## Undo

Nothing to undo. Do not put the key back in `itdr_exclude_rules`: that turns off a live detection.

# 24. Prove the alarms work

Day 8 (DC01 rows needed) · 1 h 30 min · cost: $0 in the Sentinel trial

## Ticket (open it first)

- **Summary:** Ch24: deploy the fixed Kerberoasting rule and prove it fires on the real log shape
- **Priority:** High
- **Request:** The Kerberoasting rule passed every test and could never fire on real DC01 rows. The fix is in the repo but was never deployed. Deploy it, and prove the quiet rules with tests in the real row shape.
- **Done when:** The rule is enabled in Sentinel, its harness cases pass, and a lab Kerberoast from a test box opens an incident.

## Must already exist

Chapters 2 and 16. DC01 SecurityEvent rows in the workspace: `SecurityEvent | where Computer startswith "DC01" | take 5` has rows.

## Steps

1. [PC] WSL: the harness, offline: [`lab/monitoring/kusto-harness/README.md`](../../lab/monitoring/kusto-harness/README.md) (`run.sh --accept-eula` after you read the licence). → All cases pass, including the five in the real shape. **LIVE (offline, can be done before the clock)**
2. [PC] VS Code: [`lab/kql/kerberoast-rc4-service-ticket.kql`](../../lab/kql/kerberoast-rc4-service-ticket.kql): the rule reads each column, and reads `EventData` when the column is empty. **LIVE**
3. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-24-release-dc-rules`: remove `kerberoast_rc4_service_ticket` (and the other DC01 rules with rows) from `itdr_exclude_rules`. → The plan adds the rules. **LIVE**
4. [PC] Sentinel > Analytics > the Kerberoasting rule. → Enabled. **LIVE**
5. [PC, WSL] From a lab test box only, a lab Kerberoast of the planted SPN accounts (evidence plan E51b). → Sentinel > Incidents: the Kerberoasting incident. **LIVE**
6. [PC] The earlier proof: [`lab/evidence/detection-proof/20261201T051529Z/README.md`](../../lab/evidence/detection-proof/20261201T051529Z/README.md). **RECORD**

## Say this (in your own words)

- Six Sentinel rules had 0 alerts. On the real DC01 rows, the Kerberoasting rule could never fire: in all 597 real service-ticket events the columns it filtered on were empty; the values were only in `EventData`. (field note 11)
- The tests passed because I wrote the test rows from the table reference, not from a real row. Now five cases use the real shape, and the two attack cases fail against the old rule. (field note 11)
- The lesson: write at least one test row from a real row of the log. (field note 11)

## If it goes wrong

- Sentinel refuses the rule ("table has never received data"): DC01 rows have not arrived. Keep it excluded; check the AMA connector.
- No incident after the Kerberoast: run the rule's query by hand in Log Analytics over the last hour, and look at `EventData`.

## Undo

Put the key back in `itdr_exclude_rules` by PR.

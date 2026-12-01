# Detection proof: the six rules with 0 alerts (2026-12-01 UTC)

The [Sentinel table in `lab/kql/README.md`](../../../kql/README.md#running-in-sentinel-and-what-has-fired-live-read-2026-11-07-utc)
shows six rules that run but have 0 alerts. This record shows, for each
rule, what makes it fire and what keeps it quiet.

## Labels

- **Live event in the tenant**: a real event, and the real Sentinel rule ran on it.
- **Real rows**: real lab events in loga-idlab. The deployed query ran on
  them read-only, with its look-back set to 31 days. This is not a scheduled
  rule, but in the same days the scheduled rule also raised 0 alerts.
- **Synthetic rows in the harness**: made-up rows. The rule ran on them on
  the Log Analytics query engine (`run-on-workspace.py`). Nothing was written
  to the workspace. No rule was scheduled and no incident was made.
- **Not proven**: the reason is given.

## Result

| Rule | Method | Matching case | Benign case | Date (UTC) |
|---|---|---|---|---|
| Kerberoasting (RC4 service tickets) | Harness; real-shape harness; real rows | Synthetic, current column shape: 4/4 fire. Synthetic, **real DC01 shape: 0/2 fire (FAIL)** | Synthetic: 6/6 quiet. Real rows: 597 real AES tickets for computer accounts, 0 rows | 2026-12-01 |
| DCSync (replication by a non-DC account) | Harness; real rows | Synthetic: 6/6 fire | Synthetic: 6/6 quiet. Real rows: 66 real replication requests by the DC's own account, 0 rows. Without the `$` exclusion the same query gives 1 row (66 requests), so the exclusion is what keeps it quiet | 2026-12-01 |
| Device-code flow sign-in | Harness; real rows | Synthetic: 8/8 fire | Synthetic: 2/2 quiet. Real rows: 30,921 real sign-ins, none with protocol `deviceCode`, 0 rows | 2026-12-01 |
| Legacy authentication attempts | Harness; real rows | Synthetic: 3/3 fire | Synthetic: 2/2 quiet. Real rows: 30,921 real sign-ins, clients `Browser`, `Mobile Apps and Desktop clients`, `Unknown` only, 0 rows | 2026-12-01 |
| Sign-in from a blocked / watched country | Harness; real rows | Synthetic: 6/6 fire | Synthetic: 2/2 quiet. Real rows: 5,081 of 5,088 real sign-ins have a country (2 countries), 0 rows | 2026-12-01 |
| Member added to a privileged group outside PIM | Harness; real rows | Synthetic: 13/13 fire | Synthetic: 8/8 quiet. Real rows: 106 direct adds, all to ordinary groups, and 26 adds to privileged groups written by `MS-PIM` (PIM activations), 0 rows | 2026-12-01 |

All six matching-case results are **synthetic rows in the harness**. None is
a live event in the tenant. Harness total: 66 cases, PASS 66
([`harness-workspace/results.json`](harness-workspace/results.json)).

## Kerberoasting: a defect

The rule cannot fire on the real DC01 data.

- On loga-idlab the 597 real 4769 rows have the columns `ServiceName`,
  `Status`, `TargetUserName` and `IpAddress` **empty** (0 of 597 have a
  value). The values are only in `EventData`
  ([`kerberoast-rc4-service-ticket/real-data.json`](kerberoast-rc4-service-ticket/real-data.json)).
- The rule filters on `Status =~ "0x0"` and reads the other three columns.
  So every real row drops out. With the RC4 and computer-account filters
  taken out, the rule still gives 0 real tickets.
- The harness cases put values in those columns, so they passed. The new
  real-shape cases
  ([`real-shape-cases.json`](kerberoast-rc4-service-ticket/real-shape-cases.json))
  have the values in `EventData` only: 2 positive cases FAIL, 3 negative
  cases PASS ([`real-shape-vs-current-rule/`](kerberoast-rc4-service-ticket/real-shape-vs-current-rule/)).
- A candidate fix
  ([`candidate-fix.kql`](kerberoast-rc4-service-ticket/candidate-fix.kql))
  reads each column, and uses `EventData` when the column is empty. On the
  engine: 15/15 cases PASS (the 10 existing and the 5 real-shape cases,
  [`all-cases-vs-candidate-fix/`](kerberoast-rc4-service-ticket/all-cases-vs-candidate-fix/)).
  On the real rows: it reads all 597 tickets, and gives 0 alerts (all are AES
  tickets for computer accounts).
- Later the same day the fix went into the repo: the rule, its SPL twin,
  and the 5 real-shape cases as permanent harness cases. It is **not**
  deployed, because the Azure subscription is disabled. Full harness
  totals before and after, and a check of the other DC01 rules for the
  same defect (none has it): [`fix-in-repo/`](fix-in-repo/README.md).

## Other checks

- **The deployed queries are the repo files.** Each deployed Sentinel query
  is equal to its `lab/kql` file after the rendered id lists are emptied
  ([`deployed-rule-match.json`](deployed-rule-match.json): hashes and id
  counts only). Schedule settings: [`deployed-rule-settings.json`](deployed-rule-settings.json).
- **Tenant state** ([`tenant-state.json`](tenant-state.json)): the Azure
  subscription is **Disabled**. loga-idlab says `SubscriptionSuspended` and
  takes no data since 2026-11-26. Sentinel and the six rules still exist and
  are enabled, but they get no new rows. The VMs are deallocated.

## Not proven, and why

- **No rule fired on a live event.** The pipeline is down: Entra still
  logs, but the workspace takes no data. A live test now cannot reach
  Sentinel. So no test object was made in the tenant.
- **vm-dc01 was not started.** A disabled subscription is read-only. The
  harness and the real DC01 rows already in the workspace covered the two
  AD rules.
- **Kerberoasting**: the fix is in the repo, but Sentinel still runs the
  old rule. Until the fix is deployed, a real roast on DC01 gives no alert.
- **Scheduling, entity mapping and incidents** were not tested. The harness
  runs the query only.
- The SPL twins did not run in this work.

## How to check this record

- Each `results.json` has a `SHA256SUMS` beside it. The file
  [`SHA256SUMS`](SHA256SUMS) here covers every file in this folder. On a
  Mac: `shasum -a 256 -c SHA256SUMS`. On Linux: `sha256sum -c SHA256SUMS`.
- Per rule: `input-cases.json` (the cases as the harness loads them),
  `harness-output.json` (that rule's part of the run), `real-data.json`
  (counts from real rows; no names, ids or addresses).
- How it ran on Windows: `run-on-workspace.py`, unchanged. Only its
  `op az rest` call was replaced by the same read-only POST to the query
  API, with the operator token from `lab/scripts/operator/op-rest.mjs`.
  The real-row checks are read-only queries made the same way.

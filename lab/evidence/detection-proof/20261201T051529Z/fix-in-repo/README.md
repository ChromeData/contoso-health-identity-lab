# Kerberoasting fix: in the repo, not deployed (2026-12-01 UTC)

The candidate fix from [`../kerberoast-rc4-service-ticket/`](../kerberoast-rc4-service-ticket/)
is now the rule. Commit 023a72e on branch `evidence/detection-proof` changes:

- `lab/kql/kerberoast-rc4-service-ticket.kql`: reads `ServiceName`,
  `Status`, `TargetUserName` and `IpAddress`, and reads `EventData` when the
  column is empty. The header says what changed and why.
- `lab/splunk/detections/kerberoast-rc4-service-ticket.spl` and the
  rendered `savedsearches.conf`: the same logic (`rex` from `EventData`,
  then `if(len(col)>0, col, value from EventData)`).
  `render-savedsearches.sh --check`: OK.
- `lab/monitoring/kusto-harness/cases/kerberoast-rc4-service-ticket.json`:
  the 5 real-shape cases are now permanent (`real-shape-*`). Each row has
  the four columns empty and the values in `EventData` only.

**Not deployed.** The Azure subscription is disabled, so no apply can run.
The rule in Sentinel is still the old one.

## Full harness, before and after

All 29 rules, on the Log Analytics query engine, read-only, synthetic rows
(`run-on-workspace.py`; transport as in [`../README.md`](../README.md)).

| Run | Tree | Cases | PASS | FAIL | ERROR | SKIPPED |
|---|---|---|---|---|---|---|
| [`full-harness-before/`](full-harness-before/) | 77aeaff (old rule, old cases) | 351 | 334 | 1 | 0 | 16 |
| [`full-harness-after/`](full-harness-after/) | 023a72e (fixed rule, 5 new cases) | 356 | 339 | 1 | 0 | 16 |

- Kerberoasting after the fix: 15 of 15 PASS (10 old cases and 5 new).
- The same 16 cases are SKIPPED in both runs. They need a watchlist, a
  table variant or a shim variant, which only the emulator (`run.sh`) can
  give.
- The same 1 case FAILS in both runs:
  `dc-logon-outside-operator-allowlist/watchlist-has-no-rows`. The case
  expects an empty `operator_ips` watchlist. On this path the harness
  shadows the tables, but not `_GetWatchlist`, so the query reads the real
  Sentinel watchlist. That watchlist has 1 row that has not expired (read
  2026-12-01, count only). This is a limit of the workspace path, not a rule
  defect. On the emulator (2026-10-21) this case passed.
- The verdict of `run-on-workspace.py` is FAIL for both runs, because of
  that case. The change from before to after is only: 5 new cases, all PASS.

ITDR Pester suite (`Itdr.Tests.ps1`), on this PC, before and after: 361
passed, 4 failed. The same 4 fail in both, and none is about this rule:
three need PSScriptAnalyzer (not installed here), and one runs the render
check with `/bin/bash`, which this PC does not have (the check passes in
Git Bash).

## On the real rows

[`kerberoast-real-rows-old-vs-fixed.json`](kerberoast-real-rows-old-vs-fixed.json):
the 597 real DC01 4769 rows still in the workspace, read-only.

| Rule | With all filters | With the RC4 and computer-account filters taken out |
|---|---|---|
| Old rule | 0 rows | 0 tickets (the empty `Status` column drops every row) |
| Fixed rule | 0 rows (all 597 are AES tickets for computer accounts) | 597 tickets in 10 rows |

So the fixed rule reads the real rows, and it gives no false alert on them.

## The other DC01 rules: same defect?

[`ad-rules-column-check.json`](ad-rules-column-check.json): per event id,
how many real DC01 rows have each column the rule reads.

| Rule | Event ids (real rows) | Columns it reads | Result |
|---|---|---|---|
| `dcsync-replication-request` | 4662 (69) | `AccessMask`, `Properties`, `SubjectUserName`, `SubjectDomainName`, `SubjectUserSid` | All filled in 69 of 69. Not affected |
| `ad-privileged-group-change` | 4728 (8); 4732 and 4756: no rows | `TargetUserName`, `TargetSid`, `Subject*`, `MemberName`, `MemberSid` | All filled in 8 of 8. Not affected. 4732 / 4756 not seen in real data, so not checked |
| `tier0-logon-without-checkout` | 4624 (13,727), 4672 (12,883) | 4624: `Target*`, `LogonType`, `IpAddress`, `WorkstationName`; 4672: `Subject*` | All filled where the rule reads them. 4672 has `Target*`, `LogonType`, `IpAddress`, `WorkstationName` empty, but that event does not have those fields (also not in `EventData`), and the rule reads `Subject*` for 4672. Not affected |
| `dc-logon-outside-operator-allowlist` | 4624 (13,727), 4625 (3) | `LogonType`, `IpAddress`, `Target*`, `WorkstationName` | All filled. Not affected |

Only 4769 has the defect: its values are in `EventData` and its columns are
empty. No other rule needed a fix or a real-shape case.

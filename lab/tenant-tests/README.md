# lab/tenant-tests: the tenant's settings as tests

**Status: BUILT and tested offline, not run against a tenant.** ([ADR 0054](../docs/adr/0054-tenant-settings-as-tests.md), [runbook 35](../../demo/walkdown/35-the-tenants-settings-as-tests.md))

`.github/workflows/tenant-tests.yml` runs two suites nightly and on demand, read-only, as the PLAN app over GitHub OIDC (no stored secret). A failed test fails the job.

| Suite | What it judges against | Tests |
|---|---|---|
| Maester 3.0.0 (MIT, maester.dev) | A published baseline | MT.1005, MT.1006, MT.1008, MT.1009, MT.1032, MT.1034 (not MT.1021: the lab turns security defaults off on purpose) |
| Contoso intent (`contoso/`) | The lab's own rules | CT.01 break-glass excluded from every policy; CT.02 no standing Global Admin outside break-glass; CT.03 security defaults off and MFA enforced; CT.04 every policy comes from the code |

`config-drift.yml` (ADR 0021) is the third check: it diffs the tenant against the last reviewed export.

| File | What it is |
|---|---|
| `ContosoTenant.psm1` | Reads the tenant (GET only) or a fixture; the four checks |
| `contoso/Contoso.Tenant.Tests.ps1` | The Pester file the workflow runs |
| `maester/maester-config.json` | Maester's settings; the break-glass group id is added at run time from the repo Variable `BREAK_GLASS_GROUP_ID` |
| `fixtures/tenant-good.json`, `tenant-drift.json` | The intended state, and the **deliberate drift**: CA001 lost its break-glass exclusion, a policy made by hand, a new permanent Global Admin |
| `tests/TenantTests.Offline.Tests.ps1` | 17 offline tests (Pester 5.7.1) |

## Run offline

```powershell
Invoke-Pester ./lab/tenant-tests/tests -Output Detailed
```

Result on 2026-12-05: 17 passed on Windows PowerShell 7.7 and on Linux pwsh 7.7 (WSL). The drift fixture fails CT.01, CT.02 and CT.04, and passes CT.03, as designed. Maester's six ids were resolved offline with `Invoke-Maester -TestId ... -DryRun -SkipGraphConnect`: 6 selected.

# ADR 0054: The tenant's settings as tests (Maester plus the lab's own intent checks)

- **Status:** Accepted (lab), 2026-12-05. BUILT and tested offline, not run against a tenant: `lab/tenant-tests` (17 offline Pester tests), `.github/workflows/tenant-tests.yml`.
- **Date:** 2026-12-05
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

ADR 0021's nightly `config-drift` job diffs the tenant against the last reviewed export. It catches change, not wrongness: a bad setting that got into the baseline is "no drift" forever. Two things are missing: a check against a **published** baseline, and the lab's **intent** written as rules.

## Options considered

| Tool | Licence and state (checked 2026-12-05) | For | Against |
|---|---|---|---|
| **Maester** | MIT (GitHub, `maester365/maester`); 3.0.0 on the PowerShell Gallery, 2026-11-30; action `maester365/maester-action` v2.1.0, 2026-12-02 | Pester-based like the lab's own suites; hundreds of Entra tests; runs in GitHub Actions with workload identity federation; read-only Graph permissions | A 3.0 rewrite one week old |
| CISA ScubaGear | Already in the lab (`Invoke-BaselineAssessment.ps1`) | Government baseline | Windows PowerShell 5.1 only; a before/after assessment, not a nightly test |
| Microsoft365DSC | Open source | Full export and compare | Overlaps config-drift; heavy |
| Only config-drift | In the lab | Ran in the first tenant | Blind to a bad baseline |

## Decision

1. **Maester 3.0.0, pinned, six built-in tests** that match controls the lab claims: MT.1005, MT.1006, MT.1008, MT.1009, MT.1032, MT.1034. MT.1021 ("Security Defaults are enabled") is left out on purpose: the lab replaces them with Conditional Access. More tests are added one PR at a time, each with its reason.
2. **Four Contoso intent checks** (CT.01 to CT.04) in plain Pester, with a fixture of the intended state and a **deliberate drift** fixture that must fail three of them.
3. **No third-party action in the identity path.** The workflow installs the pinned modules from the PowerShell Gallery and signs in itself, as `config-drift.yml` does: `azure/login` with the PLAN app over OIDC, a masked Graph token, `Connect-MgGraph -AccessToken`, then `Invoke-Maester -SkipGraphConnect`. The Maester action (v2.1.0, MIT) was the other option; it would need the client id handed to a third-party action.
4. **Read-only.** Every Graph call is a GET; the PLAN app holds read roles only (its validation refuses anything else, `modules/pipeline-identity`).

## Consequences

- **Cost: $0.** GitHub Actions on a public repo; Graph reads.
- **Permissions:** CT.01 to CT.04 need roles the PLAN app has today. Maester's own list is longer (its docs list 27 read permissions, all read; the only write it mentions, `ReportSettings.ReadWrite.All`, is optional and not granted). Tests that lack a permission report as skipped: read the first run, then add read-only roles through `extra_plan_graph_roles` (a person applies bootstrap).
- **Licence of the tenant:** MT.1005 needs Entra ID P1 (Maester catalog); the E5 trial has it.
- **Off until its chapter:** like the drift jobs (B6), the workflow is disabled after merge and enabled on its day.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| A clean run | The workflow summary | Maester 6 passed (or skipped with a stated permission); Contoso 4 of 4 |
| The deliberate drift, live | Remove Break-Glass-Admins from CA001's exclusions in the portal, run the workflow | CT.01 and MT.1005 fail and name CA001; config-drift also reports it at night |
| The way back | The PR flow (never the portal) | Next run green |

## Sources (checked 2026-12-05)

1. Maester repository (MIT): https://github.com/maester365/maester
2. Maester on the PowerShell Gallery (3.0.0, 2026-11-30): https://www.powershellgallery.com/packages/Maester
3. Maester, GitHub Actions monitoring (permissions, workload identity federation): https://maester.dev/docs/monitoring/github
4. Maester test list (MT.1001 to MT.1035 titles): https://maester.dev/docs/tests/maester/
5. maester-action (inputs, v2, MIT): https://github.com/maester365/maester-action

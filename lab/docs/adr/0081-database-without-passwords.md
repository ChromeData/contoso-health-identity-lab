# ADR 0081: The clinic database accepts only Entra sign-ins

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT (2026-12-05): `modules/sql-entra-only` validates and 7 mocked test runs pass; the app's connection-string tests pass (4). Never applied; no database exists.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario. Backlog chapter C02.

## Context

A database password is the most common standing secret in a hospital: in a connection string, a config file, a vault entry someone copies. The lab removes secrets for pipelines (ADR 0004) and pods (ADR 0010) but has no database. An employer asks: "how does your app reach the database, and how does a DBA get in?"

## Options considered

1. **Azure SQL Database with Microsoft Entra-only authentication.** SQL logins, including the server admin, cannot connect. The app uses a managed identity; the admin is an Entra group.
2. **Azure Database for PostgreSQL flexible server with Entra-only authentication.** Same idea; the smallest burstable server bills by the hour (no free tier outside the Azure free account).
3. **Azure SQL with SQL authentication and the password in Key Vault.** A rotating secret is better than a static one, but it is still a secret (C08 covers rotation where a secret cannot be avoided).

## Decision

Option 1, on the **Azure SQL Database free offer**:

- The server's Entra admin is the group **`PIM-SQL-Admins`**: PIM for Groups, no standing member, activation at most 2 hours with MFA, a reason and a ticket. A DBA activates, then signs in with `sqlcmd --authentication-method ActiveDirectoryInteractive`.
- `azuread_authentication_only = true` from creation. Terraform holds no SQL login and no password (the service generates a `CloudSA...` login and discards its password).
- The app `clinic-reports` runs with the user-assigned identity **`id-clinic-reports`**. Its contained user is made `FROM EXTERNAL PROVIDER` and gets `SELECT` on one schema (`reports`), not `db_datareader`.
- One database on the free offer, `freeLimitExhaustionBehavior = AutoPause` (the module refuses `BillOverUsage`). It is created through an ARM template inside Terraform, because azurerm 4.81.0 has no free-offer arguments and azapi is not in the lab's lock file.
- Firewall: the admin's IP as /32. The "Allow Azure services" rule is a separate flag, on only for the app test and off again.

## Consequences

**Positive**
- No password exists for any person or program. The proof is a refused login, not a claim.
- $0 for the database while inside the monthly allowance.

**Negative, said plainly**
- **"Allow Azure services" lets any Azure tenant's resource reach the gateway.** Entra-only sign-in is then the only lock. Production uses a private endpoint (the networking backlog). The flag is off except during C02 step 8.
- **Free offer limits:** 100,000 vCore seconds, 32 GB data and 32 GB backup per database per month; up to 10 free databases per subscription; no SLA; auto-pause after 15 minutes idle (fixed); with AutoPause the database is offline until the 1st of next month once the allowance is used.
- The Learn page warns that an open query tool keeps the database awake and uses vCore seconds. Close SSMS or VS Code connections after recording.
- `EXEC AS` for Entra group members is not supported with Entra-only authentication (Learn limitation).

## How it is measured

| Measure | Source | Target |
|---|---|---|
| A SQL-authentication login is refused | `lab/sql/passwordless/prove-password-refused.sh` | "Login failed". fill after running |
| `SERVERPROPERTY('IsExternalAuthenticationOnly')` | `grant-app.sql` last line | 1. fill after running |
| The DBA without activation cannot sign in; with activation can | C02 steps 5 and 6 | fill after running |
| The app reads 2 rows as `id-clinic-reports` | `app/query.py` in a one-shot container | fill after running |

## Amendment 2026-12-05: the admin's IP never goes in the repository (review 2)

The first version set the SQL firewall from `sql_operator_ip_ranges`, which
the runbook put in `lab.tfvars`: that would publish the operator's home
address in the public repository and in the plan comment. The firewall now
reads `operator_ip_ranges` (pipeline config vault, `sensitive`), one rule
per entry, only while `enable_sql_entra_only` is on. The module's input is
sensitive and its rules use `count` over the list's length, so the plan
shows the number of rules but no address. `sql_operator_ip_ranges` is gone.

## Revisit trigger

- The networking backlog adds a private endpoint for SQL: remove the "Allow Azure services" step.
- The lab gets a PostgreSQL workload: repeat with option 2.

## Evidence

- `lab/terraform/modules/sql-entra-only/`, `lab/sql/passwordless/` (`grant-app.sql`, `app/query.py`, `prove-password-refused.sh`, `tests/`)
- Runbook `demo/walkdown/backlog/C02-databases-without-passwords.md`

## Sources (read 2026-12-05)

- Microsoft Learn, "Build and test apps with the Azure SQL Database free tier" (updated 2026-11-18): the allowances, AutoPause or BillOverUsage ("You can't switch back"), 15-minute fixed auto-pause, the ARM properties `useFreeLimit` and `freeLimitExhaustionBehavior`.
- Microsoft Learn, "Microsoft Entra-Only Authentication - Azure SQL Database & Azure SQL Managed Instance" (updated 2026-10-19): SQL authentication disabled for all logins, the system-generated `CloudSA` admin, `IsExternalAuthenticationOnly`, limitations.
- Azure retail prices API, eastus2, 2026-12-05: General Purpose serverless Gen5 $0.521758 per vCore-hour above the free allowance; Container Instances $0.0405 per vCPU-hour and $0.00445 per GB-hour (the one-shot app test).
- verify: the exact error text of a refused SQL login under Entra-only authentication (the script only looks for "Login failed").

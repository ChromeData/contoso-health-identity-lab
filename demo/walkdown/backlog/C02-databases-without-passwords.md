# C02. A database with no passwords: Entra-only Azure SQL

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Backlog · 1 h 30 min · about $0.01 (free offer + a 5-minute container) · needs the M365 E5 trial (PIM)

## Ticket (open it first)

- **Summary:** C02: the clinic database accepts only Entra sign-ins; the app uses a managed identity, the DBA activates in PIM
- **Priority:** Medium
- **Request:** Build an Azure SQL database on the free offer with Entra-only authentication. The app reads with its managed identity. The admin is a PIM group. Prove that a password login is refused.
- **Done when:** The password login says "Login failed"; the app prints its rows; the DBA is refused before activation and allowed after.

## Must already exist

Day 0 bootstrap (pay-as-you-go subscription). Day 1 (`enable_premium`). Your current public IPv4 (`curl -4 ifconfig.me`) in the pipeline config vault (`tf-operator-ip-ranges`): the SQL firewall admits each entry of that list. Never put the IP in `lab.tfvars`: it is a public repository. Not on an N02 day (N02 empties the list). go-sqlcmd in WSL (`sqlcmd --version` shows v1.x). Your `adm-` account.

## Steps

1. [PC] PR flow ([19](../19-change-access-with-code.md)), branch `kan-c02-sql`: `enable_sql_entra_only = true`, `cloud_name_suffix` = your LAB_SUFFIX, `cloud_group_owner_object_ids`, `sql_eligible_admin_object_ids` = your `adm-` account. No IP: the firewall reads `operator_ip_ranges` from the pipeline config vault. → The plan adds the server (Entra-only), the template deployment of the database, the group and policy, the identity, one firewall rule per operator address (shown as sensitive). **LIVE**
2. [PC] Azure portal > SQL servers > `sql-contoso-clinic-<suffix>` > Settings > Microsoft Entra ID. → Admin `PIM-SQL-Admins`; "Support only Microsoft Entra authentication for this server" is checked. **LIVE**
3. [PC] Azure portal > SQL databases > `clinic-reports` > Overview. → "Free monthly vCore amount" with seconds remaining; Compute + storage: General Purpose serverless, free offer, pause at the limit. **LIVE**
4. [PC, WSL] `bash lab/sql/passwordless/prove-password-refused.sh sql-contoso-clinic-<suffix>.database.windows.net` → "PASS: the server refused the password login". **LIVE**
5. [PC, WSL] As `adm-` with no activation: `sqlcmd -S <fqdn> -d clinic-reports --authentication-method ActiveDirectoryInteractive -Q "SELECT 1"`. → Login failed. **LIVE**
6. [PC] PIM > My roles > Groups > `PIM-SQL-Admins` > Activate (1 hour, reason, ticket). Then the step 5 command with `-i lab/sql/passwordless/grant-app.sql`. → `id-clinic-reports` listed as EXTERNAL_USER; `entra_only` = 1. **LIVE**
7. [PC] PR `sql_allow_azure_services = true` (the app runs in Azure). **LIVE**
8. [PC, WSL] Run the app once inside Azure with its identity: `lab/scripts/operator/op bash lab/sql/passwordless/run-app-in-aci.sh rg-identity-lab-sql <app_identity_id> <sql_app_client_id> <fqdn>`. → Two rows, "2 rows read as the managed identity", "container deleted". (check on the day: mssql-python installs on `python:3.12-slim`) **LIVE**
9. [PC] PR `sql_allow_azure_services = false`. **LIVE**

## Say this (in your own words)

- No password exists for this database, not even for the server admin: the service made one and threw it away. (ADR 0081, Learn "Microsoft Entra-only authentication")
- The app's user was made FROM EXTERNAL PROVIDER and can read one schema. (ADR 0081, `grant-app.sql`)
- The DBA is a PIM group with no standing member, so the database has no standing admin. (ADR 0081)

## How long, what it costs

1 h 30 min. The database is on the free offer: 100,000 vCore seconds, 32 GB data and 32 GB backup a month, AutoPause at the limit, so compute cannot bill. The logical server has no charge of its own. The container in step 8: $0.0405 a vCPU-hour + $0.00445 a GB-hour, about $0.004 for 5 minutes. Idle: nothing bills (the database pauses after 15 minutes idle). Close SSMS or VS Code connections: an open connection keeps it awake and uses the allowance.

## If it goes wrong

- Step 4 says INCONCLUSIVE: the firewall does not hold your current IP. Check `curl -4 ifconfig.me`, write it to `tf-operator-ip-ranges` (`printf '%s' '["<IP>/32"]' | lab/scripts/operator/set-pipeline-config.sh <vault> tf-operator-ip-ranges`), re-run the last apply.
- `CREATE USER ... FROM EXTERNAL PROVIDER` fails: you are not signed in as an activated admin, or the identity name differs. `SELECT SUSER_SNAME()` shows who you are.
- The database is "paused" and the allowance is 0: the month's free seconds are used; it resumes on the 1st. Never switch to "continue with charges": it cannot be switched back.

## Undo and stop all billing

PR `enable_sql_entra_only = false`, apply. Azure portal > Resource groups: `rg-identity-lab-sql` is gone. The free database's region choice stays recorded for the subscription (Learn).

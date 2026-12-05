# lab/sql/passwordless: the clinic database with no passwords

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

The SQL side of [ADR 0081](../../docs/adr/0081-database-without-passwords.md) and runbook [C02](../../../demo/walkdown/backlog/C02-databases-without-passwords.md). The server is `modules/sql-entra-only` (arrives with the Terraform pull request on Day 0).

| File | What |
|---|---|
| `grant-app.sql` | Run by an activated `PIM-SQL-Admins` member: the app's user FROM EXTERNAL PROVIDER, SELECT on one schema, two synthetic rows |
| `app/query.py` | The app: connects with its managed identity (`ActiveDirectoryMSI`), no password |
| `run-app-in-aci.sh` | Runs the app once in Azure with the identity, then deletes the container |
| `prove-password-refused.sh` | One SQL-authentication login with a random password: must be refused |
| `tests/` | `python3 -I -m unittest discover -s lab/sql/passwordless/tests -v` |

**Status:** BUILT. Not run against a server.

"""clinic-reports: read the census with the app's managed identity (C02, ADR 0081).

Runs inside Azure with the user-assigned identity id-clinic-reports attached
(the runbook uses a one-shot Azure Container Instance). There is no password
and no connection-string secret: the driver asks the identity endpoint for an
Entra token for Azure SQL and presents it.

Environment (identifiers only):
  SQL_SERVER        <server>.database.windows.net
  SQL_DATABASE      clinic-reports
  AZURE_CLIENT_ID   the identity's client id (several identities may be attached)

Exit codes: 0 rows read; 3 the database refused the identity; 2 bad input.
"""
import os
import sys


def connection_string(server: str, database: str, client_id: str) -> str:
    """Build the mssql-python connection string. No secret can appear in it."""
    for name, value in (("SQL_SERVER", server), ("SQL_DATABASE", database), ("AZURE_CLIENT_ID", client_id)):
        if not value or ";" in value or "=" in value:
            raise ValueError(f"{name} is empty or holds ';' or '='")
    if not server.endswith(".database.windows.net"):
        raise ValueError("SQL_SERVER must be an Azure SQL host name")
    return (
        f"Server=tcp:{server},1433;Database={database};"
        f"Authentication=ActiveDirectoryMSI;UID={client_id};"
        "Encrypt=yes;TrustServerCertificate=no;Connection Timeout=60"
    )


def main() -> int:
    try:
        cs = connection_string(os.environ.get("SQL_SERVER", ""), os.environ.get("SQL_DATABASE", ""),
                               os.environ.get("AZURE_CLIENT_ID", ""))
    except ValueError as e:
        print(f"query.py: {e}", file=sys.stderr)
        return 2
    import mssql_python  # Microsoft's Python driver; imported late so the tests need no driver

    try:
        with mssql_python.connect(cs) as conn:
            cur = conn.cursor()
            cur.execute("SELECT SUSER_SNAME(), census_date, ward, patients FROM reports.daily_census ORDER BY census_date")
            rows = cur.fetchall()
    except Exception as e:  # the driver raises its own error types
        print(f"query.py: refused: {type(e).__name__}: {e}", file=sys.stderr)
        return 3
    for who, day, ward, n in rows:
        print(f"{who}\t{day}\t{ward}\t{n}")
    print(f"query.py: {len(rows)} rows read as the managed identity")
    return 0


if __name__ == "__main__":
    sys.exit(main())

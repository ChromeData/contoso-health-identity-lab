-- =============================================================================
-- lab/sql/passwordless/grant-app.sql (C02, ADR 0081)
-- Run ONCE in database clinic-reports, signed in as an ACTIVATED member of
-- PIM-SQL-Admins (the server's Entra admin):
--   sqlcmd -S <server_fqdn> -d clinic-reports --authentication-method ActiveDirectoryInteractive -i grant-app.sql
--
-- It makes a contained database user for the managed identity id-clinic-reports
-- (no login, no password) and gives it read access to one schema only.
-- FROM EXTERNAL PROVIDER resolves the name in Entra: the identity must exist.
-- =============================================================================
SET NOCOUNT ON;

IF SCHEMA_ID(N'reports') IS NULL
    EXEC (N'CREATE SCHEMA reports AUTHORIZATION dbo;');

IF OBJECT_ID(N'reports.daily_census') IS NULL
BEGIN
    CREATE TABLE reports.daily_census (
        census_date date        NOT NULL PRIMARY KEY,
        ward        nvarchar(40) NOT NULL,
        patients    int         NOT NULL
    );
    -- Synthetic rows: no patient data, only counts.
    INSERT INTO reports.daily_census (census_date, ward, patients)
    VALUES ('2026-12-01', N'Cardiology', 41), ('2026-12-02', N'Cardiology', 39);
END;

IF DATABASE_PRINCIPAL_ID(N'id-clinic-reports') IS NULL
    CREATE USER [id-clinic-reports] FROM EXTERNAL PROVIDER;

-- Read on ONE schema, not db_datareader on the whole database.
GRANT SELECT ON SCHEMA::reports TO [id-clinic-reports];

-- Proof lines for the recording.
SELECT name, type_desc, authentication_type_desc
FROM sys.database_principals
WHERE name = N'id-clinic-reports';

SELECT SERVERPROPERTY('IsExternalAuthenticationOnly') AS entra_only;  -- 1 = Entra-only

# ServiceNow HR as the HR source: access proof and a hire, job change and leaver (2026-12-03)

**Status:** RAN · ServiceNow (personal developer instance `dev467702`,
release Brazil). The Entra side did NOT run: the lab's tenant trials ended
on 2026-11-26. The connector wrote to a local copy of the feed, and the
real sender printed its payload with `-WhatIf`. Decision: [ADR 0038](../../../docs/adr/0038-servicenow-hr-service-delivery-as-the-hr-system.md).
Capture log: L11.

All people are fictional (the lab roster).

## What is here

| File | What it shows |
|---|---|
| `live-access-test.txt` | `tests/servicenow-live.test.mjs` as `svc.hr-feed`: 5 of 5 pass. ALLOWED: the view gives every worker with the eight HR fields. REFUSED: a birthday (through the view and the HR profile), the salary table (HTTP 403), the compensation and bank tables, the tables behind the view, `sys_user`, `incident`, and any write. |
| `rehearsal-hire-move-leave.txt` | `hr-actions.mjs` (the admin, as HR) and `sync.mjs --source servicenow` (as `svc.hr-feed`) in turn. Go-live: nothing to send, the pre-hire held. A job with no manager: held. The manager saved: one hire sent. The next sync: nothing. A new business title: one mover. An end date today: one leaver. Then the reset, `setup.mjs` with "No change", and the real feed with nothing to send. |
| `sender-whatif-leaver.txt` | `Invoke-InboundProvisioning.ps1 -WhatIf` (the sender `hr-feed.yml` runs) on the feed row the ServiceNow leaver made: the SCIM `bulkUpload` payload, `active: false`. Nothing was sent. |
| `basic-auth-by-identity-type.txt` | REST basic auth as `svc.hr-feed` with one user flag changed at a time: only `identity_type = machine` lets it pass (`human` gets 401). The admin is `unclassified`, which is why its basic auth gets 401. |
| `SHA256SUMS` | Hashes of the files above. |

## How it was made

```powershell
node lab/hris/servicenow/setup.mjs                       # the instance (idempotent)
node --test lab/hris/connector/tests/servicenow-live.test.mjs
node lab/hris/servicenow/hr-actions.mjs hire --id 400104 --job "Cloud Engineer" --dept "Information Technology" --no-manager
node lab/hris/connector/sync.mjs --source servicenow --store file:<a copy of hr_feed.csv>
# ... then hire with --manager 400100, move --job "IAM Engineer", leave --date <today>, reset
```

Local paths are masked as `<scratch>` and `<home>`. No secret is in these
files: the passwords stay in Windows Credential Manager.

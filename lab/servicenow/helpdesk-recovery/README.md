# Help-desk recovery in ServiceNow (chapter 27, ADR 0042)

Status: built and tested with mocks (`tests/recovery.test.mjs`), not installed on the instance.

ServiceNow is where the help desk proves who a caller is before anyone resets a sign-in method. The incident carries the proof; a business rule refuses the state "verified" until every check passes. The TAP itself is issued in Entra by `lab/scripts/powershell/helpdesk/Invoke-RecoveryTap.ps1`, which reads these fields again.

| File | What it is |
|---|---|
| `fields.json` | The incident fields to create (Dictionary), with their exact choice values, and one HR profile field (`u_unit_phone`) |
| `ContosoRecoveryVerification.js` | Script include: the checks of the verification ladder, as code |
| `br_recovery_verified.js` | Business rule (incident, before update): blocks "verified" unless the check passes; blocks "tap_issued" unless verified |

## Install on the developer instance (by hand, about 20 minutes)

1. System Definition > Dictionary: create each field in `fields.json` on `incident`.
2. System Definition > Script Includes > New: name `ContosoRecoveryVerification`, paste the file.
3. System Definition > Business Rules > New: table `incident`, before update, condition from the file header, paste the file.
4. Open a test incident and try to set Recovery state = verified with an empty form. You see "Not verified: ..." and the save is refused.

## Test offline

```
node --test lab/servicenow/helpdesk-recovery/tests/recovery.test.mjs
```

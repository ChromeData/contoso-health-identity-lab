# C08. A secret that rotates itself, and survives a failed rotation

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Backlog · 2 h 30 min · about $0.05 for the session, $0.50 a month while the alert exists · no licence

## Ticket (open it first)

- **Summary:** C08: app-clinic-portal's client secret rotates by an event-driven function; a failed rotation leaves the old secret working
- **Priority:** Medium
- **Request:** Build the rotation (Key Vault near-expiry event, Function, Graph), show a consumer pick up the new version, run one rotation with no person involved, and drill a failed rotation.
- **Done when:** Two versions exist, the consumer signs in with each during the overlap, the event-driven run made a version by itself, and the failure drill kept the old secret working and raised the alarm.

## Must already exist

Day 0 bootstrap. An action group (C06). Azure Functions Core Tools (`func`) in WSL. Your admin object id as the app's human owner.

**With chapter 34:** chapter 34's guardrail in Deny refuses a Key Vault without purge protection. C08's vault has purge protection on (ADR 0087 amendment), so the two can run in either order and at the same time.

## Steps

1. [PC] Open `lab/secrets/rotation/rotator.py`; explain add, write, retire, and the undo on a failed write. Run `python3 -I -m unittest discover -s lab/secrets/rotation/tests -v` → 8 OK. **LIVE**
2. [PC] PR ([19](../19-change-access-with-code.md)), branch `kan-c08-rotation`: `enable_secret_rotation = true`, `cloud_name_suffix`, `cloud_group_owner_object_ids`, `rotation_consumer_principal_ids` = your admin object id. → The app (no password), the vault, the identity and its two grants, storage, plan, function app. **LIVE**
3. [PC, WSL] Deploy the code: `cd lab/secrets/rotation && func azure functionapp publish func-secret-rotator-<suffix> --python` (signed in with your Entra account; no publishing password exists). **LIVE**
4. [PC] Azure portal > Function App > `func-secret-rotator-<suffix>` > Functions > `rotate_now` > Code + Test > Run (POST). → `"ok": true`, a `newKeyId`. Key Vault > Secrets > `clinic-portal-client-secret`: version 1, expiry in 60 days. **LIVE**
5. [PC, WSL] `python3 lab/secrets/rotation/consumer.py --vault <vault_uri> --tenant <tenant> --client-id <app id>` → "secret version <v1>: sign-in OK". Run `rotate_now` again; the consumer again → a new version, sign-in OK. Then `--version <v1>` → still OK (overlap). **LIVE**
6. [PC] Entra admin center > App registrations > `app-clinic-portal` > Certificates & secrets. → Two client secrets, one per version. **LIVE**
7. [PC] PR `enable_rotation_trigger = true`, `enable_rotation_alert = true`. Then set version 2's expiry to 30 days + 5 minutes from now (Key Vault > the version > Expiration date). → Within about 30 minutes, version 3 appears with no click: the event did it. Function > Monitor shows the `near_expiry` run. **LIVE**
8. [PC] Failure drill: Key Vault > Access control (IAM): remove `id-secret-rotator`'s Key Vault Secrets Officer. Run `rotate_now` → HTTP 500, `"error": "set_secret: ..."`; Entra shows no extra secret (the half-made one was removed); the consumer still signs in. Then set the latest version's expiry to 30 days + 5 minutes. → The event fires, the function fails again (Event Grid retries), no new version appears, and about 60 to 75 minutes after the notice the alarm email "a Key Vault secret was not rotated". Put the role back (re-apply the module). **LIVE**

## Say this (in your own words)

- No person touches this secret: Key Vault warns 30 days before expiry and a function makes the next one. (ADR 0087, Learn rotation tutorial)
- The function can change one app only: it owns it, and it has Application.ReadWrite.OwnedBy, not Application.ReadWrite.All. (ADR 0087)
- A failed rotation changes nothing: the new password is removed and the old one keeps working, and an alarm fires. A PAM password manager does the same job for accounts, with verify and reconcile. (ADR 0087)

## How long, what it costs

2 h 30 min. Functions Flex Consumption: the first 100,000 GB-seconds and 250,000 executions a month are free; this uses a few. Event Grid: the first 100,000 operations a month are free. Key Vault: $0.03 per 10,000 operations. The storage account: cents a month. The alert: $0.50 a month. No "always ready" instances, so nothing bills while idle except storage (cents).

## If it goes wrong

- The Event Grid subscription fails to create: the code is not deployed yet (step 3 before step 7).
- `add_password` 403: the identity is not an owner of the app, or the Graph role assignment is minutes old.
- No near-expiry event: the expiry must be more than now and less than 30 days away; events can take minutes.

## Undo and stop all billing

PR every C08 flag `false`, apply. `rg-identity-lab-rotation` is gone. The vault stays soft-deleted for 7 days and cannot be purged (purge protection is on, as chapter 34's guardrail requires); a deleted vault bills nothing, and an apply within those 7 days recovers it. Key Vault > Manage deleted vaults shows `kv-rot-<suffix>` with its purge date.

# ADR 0087: A client secret that rotates itself, and keeps the old one working if rotation fails

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT (2026-12-05): `rotator.py` passes 8 tests with fakes (a mutation run fails 3, as it must); `modules/secret-rotation` passes 6 mocked runs; `keyvault-secret-rotation-missed.kql` has 6 harness cases that pass `harness.py check` offline. Not deployed; no function, vault or app exists.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario. Backlog chapter C08.

## Context

The lab removes secrets where it can (ADRs 0004, 0010, 0081). One kind is left: a third-party portal that can only sign in to Entra with a client secret. Today such a secret is set by hand and forgotten until it expires. The monthly `secret-expiry.yml` workflow warns for the non-Entra register only. The archived GCP rotation lab (PAM-Cloud-Labs `archive/lab-16-gcp-secrets-rotation`) rotated a database password on emulators; this chapter rotates an Entra credential on the real services.

## Options considered

1. **Key Vault SecretNearExpiry event -> Event Grid -> Azure Function** that adds a new password with Graph and writes it as a new version. Microsoft's documented pattern ("Rotation tutorial for resources with two sets of credentials").
2. **A scheduled GitHub workflow** that rotates monthly. Simple, but the pipeline would need Graph write on apps (a Tier-0-class grant in CI, refused by ADR 0024).
3. **A PAM vault's password manager** (CyberArk CPM, Delinea). The real enterprise tool for accounts; core chapter 31 covers a PAM vault (Delinea).

## Decision

Option 1:

- The function's identity owns **one** app (`app-clinic-portal`) and holds Graph `Application.ReadWrite.OwnedBy`: it can change only apps it owns. It holds Key Vault Secrets Officer on **one** vault.
- Order: **add** a new password in Entra; **write** it as a new version (consumers that read by name get it); **retire** older passwords only 24 hours after their replacement was written. If the write fails, the new password is removed again; the old password and version still work. A password Key Vault does not know about is reported, never deleted.
- New passwords live 60 days; Key Vault warns 30 days before expiry, so it rotates about monthly. No person is involved.
- **No secret value in Terraform.** There is no `azuread_application_password` (its value would sit in state); version 1 comes from the function's first on-demand run.
- The alarm: `keyvault-secret-rotation-missed.kql` (Medium: a near-expiry notice with no new version after 60 minutes; High: the secret expired).

**Compared with a PAM vault's password manager, in a few lines.** A CPM changes the password on the target, verifies it, and reconciles when the target and vault disagree; it also checks out passwords to people and records sessions. This function does the change and the "keep the old one until the new one is in place" part for one Entra credential, and nothing for people. A CPM has no overlap window for a single account, so it uses dual accounts for apps that cannot pause; Entra apps hold several passwords at once, so overlap is built in.

## Consequences

**Positive**
- The credential's life is 60 days, not "until someone notices"; a failure leaves service running and raises an alarm.

**Negative, said plainly**
- The function app and the vault have public data planes (Flex Consumption without a VNet). Every call still needs an Entra token with a role. Production: VNet integration and private endpoints (networking backlog).
- `Application.ReadWrite.OwnedBy` plus ownership is the narrowest Graph grant that lets a workload add a password; it still lets the function change everything about that one app.
- A consumer that pins a version, or caches the value for longer than the overlap, breaks at retirement. The 24-hour overlap must exceed the longest cache (App Service Key Vault references refresh every 24 hours; verify on the day).
- Lab vault: 7-day soft delete, no purge protection, so the tear-down can purge it. Production: purge protection on. (Changed by the amendment below: purge protection is on in the lab too.)

## How it is measured

| Measure | Source | Target |
|---|---|---|
| Logic tests (overlap, failed add, failed write, unknown password, no secret in logs) | `lab/secrets/rotation/tests/` | 8/8. 2026-12-05: 8/8 |
| On-demand rotation: new version, consumer signs in, old version still signs in | C08 steps 4-6 | fill after running |
| Event-driven rotation with no person (expiry set to 30 days + 5 minutes) | C08 step 7 | a new version within 30 minutes. fill after running |
| Failed rotation drill (rotator's Key Vault role removed): old secret works, alarm fires | C08 step 8 | fill after running |

## Amendment 2026-12-05: purge protection on, so chapter 34's guardrail allows the vault (review 2)

Core chapter 34 sets the Key Vault guardrail to Deny
(`keyvault_protection_effect`), and that policy refuses a vault without
purge protection. With purge protection off, C08's apply failed while the
Deny was on, and chapter 34's "re-run the last apply: green" failed while
C08's vault existed. `modules/secret-rotation` now sets purge protection
on with 7-day soft delete, as the hospital's own guardrail requires, and
its test asserts it. The cost of that: after the tear-down the vault name
stays reserved for 7 days (a deleted vault bills nothing), and an apply in
that time recovers the vault (the azurerm provider recovers soft-deleted
vaults by default). The runbook no longer purges it.

## Revisit trigger

- The portal supports certificate or federated sign-in: remove the secret, retire the function.
- The lab adds a PAM vault with a password manager: compare on the same account type.

## Evidence

- `lab/secrets/rotation/` (`rotator.py`, `function_app.py`, `consumer.py`, `tests/`), `lab/terraform/modules/secret-rotation/`
- `lab/kql/keyvault-secret-rotation-missed.kql` and its cases
- Runbook `demo/walkdown/backlog/C08-secrets-that-rotate-themselves.md`

## Sources (read 2026-12-05)

- Microsoft Learn, "Rotation tutorial for resources with two sets of credentials" (updated 2026-10-14): "Thirty days before the expiration date of a secret, Key Vault publishes the near-expiry event to Event Grid"; function app with Event Grid and HTTP triggers.
- Azure retail prices API, eastus2, 2026-12-05: Key Vault Standard operations $0.03 per 10,000; Event Grid first 100,000 operations a month $0; Functions Flex Consumption on-demand execution time free for the first 100,000 GB-seconds and executions free for the first 250,000 a month (then $0.000026 per GB-second and $0.40 per million).
- verify: the Key Vault log OperationName values for the Event Grid notifications, and the Flex Consumption `maximum_instance_count` minimum, on the day.

# ADR 0041: A device-bound passkey in Microsoft Authenticator finishes the phishing-resistant admin sign-in

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** Accepted (lab). BUILT: `modules/admin-passkey-gate` (one built-in `terraform_data` that keeps the enforcing change in state, nothing in the tenant, since the amendment below; wired in `envs/dev`; the Authenticator-only check is behind `enable_authenticator_admin_passkeys`, off); `terraform test` 11 of 11 with no provider (2026-12-05). Not run in a tenant: no admin holds an Authenticator passkey yet, CA002 and CA021 are report-only. Results are "fill after running".
- **Date:** 2026-12-05
- **Builds on:** ADR 0003 (break-glass), ADR 0016 (passkey profiles), ADR 0020 (CA021 in three changes)
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

The first run ended with 10 of 12 Conditional Access policies enforced. CA002 (phishing-resistant strength for admins) and CA021 (PIM activation step-up) stayed report-only because the lab had no hardware keys; the admins held software passkeys made by a browser's virtual authenticator (ADR 0016, lab deviation). Keys are outside the lab budget ($30 for the whole run).

Facts (Microsoft Learn, read 2026-12-05):

- Passkeys in Microsoft Authenticator are device-bound and need Android 14+ or iOS 17+. The two Authenticator AAGUIDs are published. With attestation enforced, Authenticator proves the app made the key through Apple App Attest or Google Play Integrity, and the key can then be registered only in the app, not cross-device.
- The built-in "Phishing-resistant MFA" strength includes the FIDO2 (passkey) combination; a custom strength can restrict FIDO2 to named AAGUIDs. Authentication strengths need Entra ID P1.
- Cross-device sign-in (phone near a PC) needs Bluetooth and internet on both devices.

## Options considered

1. **Buy two hardware keys per admin.** Rejected for this run: outside the lab budget ($30 for the whole run, RUN-PLAN). It stays the production choice (Consequences).
2. **Keep the software passkeys and enforce CA002.** Rejected: a key file on one PC is not device-bound hardware and cannot be attested; enforcing on it proves nothing a reviewer would accept.
3. **Allow synced passkeys for admins** (`accept_admin_synced_passkey_risk`). Rejected (ADR 0016): the admin credential would live in a personal cloud keychain.
4. **A device-bound, attested passkey in Microsoft Authenticator on the owner's phone (chosen).** $0, device-bound, attested, accepted by the phishing-resistant strength.

## Decision

1. Each lab admin account (`adm-ava.lin`, `adm-mei.tanaka`, `adm-raj.patel`) registers a passkey in Authenticator on the phone, in the app, with a one-time TAP (CA009, ADR 0016).
2. `admin_fido2_allowed_aaguids` = the two Authenticator AAGUIDs, so CA002's admin strength accepts only Authenticator passkeys. The passkey profiles are not changed (ADR 0016: an AAGUID list on the admin profile would block break-glass). Break-glass is excluded from CA002.
3. The break-glass check (`Invoke-BreakGlassDrill.ps1`) passes, and its date goes in `break_glass_check_passed_on` in its own PR.
4. **One line** in its own PR: `CA002 = "enabled"`. The plan refuses it unless the check is at most 7 days old and `admins_with_passkey_pct = 100`.
5. CA021 follows ADR 0020's three changes, and the gate refuses it before CA002 while this path is on.

## Consequences

- **What it proves:** an admin sign-in now needs a key that cannot be phished: the passkey is bound to the sign-in site, so a relayed (adversary-in-the-middle) sign-in page gets nothing it can use. Password plus push is refused for the admin portals.
- **What a hardware key would add:**
  - A separate device. The phone also runs mail, chat and a browser; lose or wipe it and every lab admin loses sign-in at once (today: a TAP from break-glass, then a new registration).
  - Spares. Two keys per admin in two places; a phone has no spare.
  - Attestation that does not depend on Apple and Google services (Learn: if they are down, attested registration stops), and certified hardware (FIDO certification, often FIPS 140).
  - No Bluetooth or internet for sign-in (USB or NFC), and a credential for break-glass that can live in a safe.
- **One phone, one person.** In the lab one person plays every admin, so one phone holds all three passkeys. In production each admin holds their own.
- **Not run:** nothing here has reached a tenant.
- **verify (first run):** that the admin center's Passkey (FIDO2) admin profile accepts the Authenticator registration with attestation enforced; that the cross-device sign-in works with this PC's Bluetooth.

## How it is measured

Fill after running.

| Measure | Source | Target |
|---|---|---|
| Admins with an Authenticator passkey | `08-Measure-KPIs.ps1` (`phishing_resistant_device_bound_pct`, admins) | 100 % before step 4 |
| Break-glass check | `Invoke-BreakGlassDrill.ps1` output | PASS, at most 7 days before step 4 |
| CA002 result | Sign-in log > Conditional Access tab | Success with passkey; Failure with password and push |

## Revisit trigger

- A hardware key is bought: add its AAGUID to the list and make it the break-glass credential.
- A second person joins the lab: one phone per admin.
- Microsoft changes the Authenticator AAGUIDs or the attestation rules.

## Amendment (2026-12-05, second review)

- **The gate judges the change, not every plan.** It compared the break-glass check date with the plan time on every plan, so about 8 days after enforcement every `envs/dev` plan failed, the tear-down included. `modules/admin-passkey-gate` now keeps the enforcing change in state (one built-in `terraform_data`, nothing in the tenant), and later plans read its stored values. `gate.tftest.hcl` pins it: a plan 10 days after enforcement passes; enforcing again after a step back to report-only needs a fresh check.
- **The 100 % is measured, then typed.** `08-Measure-KPIs.ps1` now reports `admin_phishing_resistant_device_bound_pct` (standing and eligible admins, break-glass apart). The PR carries that value and the drill date, with the KPI output and the drill result in its description. The plan checks only the typed values; the reviewer checks them against the output.
- **Half the gap.** This chapter enforces CA002 only. CA021 stays report-only in this run (decision 5, ADR 0020).

## Evidence

- `lab/terraform/modules/admin-passkey-gate/` and `tests/gate.tftest.hcl`
- `lab/terraform/envs/dev/additions-identity.tf` (the gate is always on in the root)
- `demo/walkdown/26-a-passkey-on-a-phone.md`

## Sources (Microsoft Learn, read 2026-12-05)

- "Enable and support passkeys in Authenticator for Microsoft Entra ID" (updated 2026-12-04): https://learn.microsoft.com/en-us/entra/identity/authentication/how-to-enable-authenticator-passkey (Android 14+ / iOS 17+, AAGUIDs, attestation, Bluetooth)
- "Overview of Conditional Access authentication strengths" (updated 2026-06-26): https://learn.microsoft.com/en-us/entra/identity/authentication/concept-authentication-strengths (Phishing-resistant MFA includes FIDO2; Entra ID P1)
- "Configure a Temporary Access Pass" (updated 2026-12-02): https://learn.microsoft.com/en-us/entra/identity/authentication/howto-authentication-temporary-access-pass ("Using TAP with Microsoft Authenticator": register passkeys from the app)

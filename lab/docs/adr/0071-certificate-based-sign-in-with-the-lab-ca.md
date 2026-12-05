# ADR 0071: Certificate-based sign-in with the lab's own CA

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT. `modules/cba-trust` (mocked tests 4/4), `Set-CertificateBasedAuth.ps1` (Pester), `lab/scripts/dc/cba/Set-CbaOnDc.ps1` (ASCII and dry-run checks), `lab/kql/cba-trust-changed.kql` (harness cases; KqlLite 6/6). Never applied. Backlog chapter D02.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario. Not a real employer.

## Context

Many hospitals already issue smart cards or badges that carry a certificate
(PIV-style, or an AD CS certificate on a card). ADR 0014 chose a FIDO2 key
per clinician for shared workstations and named "a smart-card (certificate)
badge" as the realistic later target. ADR 0033 needs "certificate-based
authentication (multifactor)" as one option for EPCS signing.

The lab has a CA: DC01 runs "Contoso Health Lab Root CA", an Enterprise
Root CA made by `02-Configure-Domain.ps1` for LDAPS. No ADR covers it; this
one does for sign-in. DC01 has no public endpoint (ADR 0013).

Microsoft Entra CBA (Learn, read 2026-12-05):
- "a free feature. You don't need any paid editions of Microsoft Entra ID to use it."
- the CRL must be reachable from the internet; without a CRL URL
  "revocation of user certificates doesn't work, and authentication isn't
  blocked". Only HTTP CDPs; no OCSP, no LDAP. One CDP per CA.
- default protection level single-factor; rules by issuer or policy OID can
  make certificates multifactor. CBA multifactor satisfies the built-in
  "Phishing-resistant MFA" strength.
- default username binding: SAN PrincipalName to `userPrincipalName` (low
  affinity). High affinity: `IssuerAndSerialNumber`, `SKI` or
  `SHA1PublicKey` to `certificateUserIds`.
- not supported: CBA at the Windows lock screen web sign-in.

## Options considered

1. **Entra CBA with the lab CA, PKI-based trust store (chosen).**
2. **Federated CBA through AD FS.** The lab retires AD FS (ADR 0009).
3. **A public PKI vendor.** Cost and an account for a lab.

## Decision

1. **CRL on the internet.** A small storage account serves the CRL over
   plain HTTP (signed file; RFC 5280 warns that HTTPS CDPs can loop).
   `Set-CbaOnDc.ps1` adds that URL to the CA's CDP for new certificates and
   prints the CRL; the operator uploads it. DC01 stays without internet
   storage access.
2. **Issuance.** A template `CH-CBA-Pilot`, duplicated from Smartcard User,
   subject built from AD (UPN in the SAN), issued only with an enrollment
   agent's signature (the badge office enrols on behalf). It is never an
   "enrollee supplies subject" template, so it opens no ESC1 path (ADR 0078).
3. **Trust store.** PKI container "Contoso Health Lab PKI" with the root CA
   and its CRL URL (`Set-CertificateBasedAuth.ps1`, Graph beta).
4. **Method.** X.509 enabled for `CBA-Pilot-SmartCard` only (never All
   users: users in scope with no certificate cannot register MFA). Default
   single-factor; certificates issued by the lab CA count as multifactor.
   Username binding PrincipalName to UPN (low affinity) for the pilot.
5. **Policy.** Custom strength "Lab smart card (certificate MFA)":
   `x509CertificateMultiFactor` from the lab CA only (issuer SKI).
   CA012 requires it for the pilot group on My Apps, report-only.
6. **Alarm.** `cba-trust-changed.kql`: any trust-store or X.509 method
   change is High.

## Consequences

- **Low affinity in the pilot.** One certificate with a matching UPN can
  sign in. Production moves to `IssuerAndSerialNumber` to
  `certificateUserIds`, synced from AD `altSecurityIdentities`. verify:
  whether Cloud Sync (ADR 0001) can sync that attribute; Learn shows
  Connect Sync rules only.
- **Anyone who controls the CA controls every pilot sign-in.** The CA is on
  a Tier-0 DC; that is the lab shortcut. Production: an offline root and an
  issuing CA on its own Tier-0 server.
- **Revocation is CRL-based and periodic.** A revoked card works until
  Entra fetches the new CRL. The lab test measures that time (D02 step 8).
- **Smart card hardware is not in the lab.** The test uses a software
  certificate on chapter 32's device (the Windows 11 VM on the owner's PC),
  or a TPM virtual smart card there. verify on the day.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| Pilot user signs in with the certificate; sign-in log shows MFA by certificate | Sign-in log, "User certificate authentication level" | fill after running |
| After revoke + CRL upload, the same certificate is refused | Sign-in log failure | fill after running (time to refusal) |
| CA012 report-only result for the pilot sign-in | Report-only tab | "Success" |

## Amendment 2026-12-05: what the first runbook missed (review 2)

- **The enrollment agent.** The pilot template needs one authorized
  signature (Certificate Request Agent), so the admin who enrols on behalf
  of the pilot user must first hold an Enrollment Agent certificate. The
  runbook had no step for it. `Set-CbaOnDc.ps1` now also publishes the
  built-in `EnrollmentAgent` template, and runbook D02 step 5 enrols the
  admin first.
- **How fast a revocation works.** Entra keeps a downloaded CRL until it
  expires, and AD CS's default CRL period is one week, so "refused within
  minutes" could not be promised. `Set-CbaOnDc.ps1 CrlPeriodHours=1` sets a
  1-hour CRL before the revocation test; the undo sets 168 hours again. A
  hospital that issues badge certificates sets the period to hours for the
  same reason. The exact Entra cache timing is not confirmed: check on the
  day.
- **The public CRL and the plan rules.** C04's rules PS1 and PS2 refuse
  public storage; the CRL account and container are a reviewed exception
  in `lab/policy/data/standing-access.json` (ADR 0083 amendment).
- **The values reach the pipeline.** The plan runs on GitHub, so
  `cba_crl_storage_account_name` and `cba_lab_ca_ski` go in `lab.tfvars`
  in the chapter's PR (neither is secret), not in a `TF_VAR_` on the PC.
- **Clean-up.** The undo deletes the PFX, the CA certificate file and the
  Enrollment Agent certificate.

## Revisit trigger

- A real smart-card or badge vendor joins the lab (ADR 0014 trigger).
- Cloud Sync supports `altSecurityIdentities` to `certificateUserIds`.

## Evidence

- `lab/terraform/modules/cba-trust/`, `lab/terraform/envs/dev/additions-iddepth.tf`
- `lab/scripts/powershell/cba/Set-CertificateBasedAuth.ps1`, `lab/scripts/dc/cba/Set-CbaOnDc.ps1`
- `lab/kql/cba-trust-changed.kql`, `lab/monitoring/kusto-harness/cases/cba-trust-changed.json`
- Runbook: `demo/walkdown/backlog/D02-certificate-based-sign-in.md`

## Sources (read 2026-12-05)

- https://learn.microsoft.com/en-us/entra/identity/authentication/concept-certificate-based-authentication (free feature; unsupported scenarios)
- https://learn.microsoft.com/en-us/entra/identity/authentication/how-to-certificate-based-authentication (PKI trust store, CRL, steps, Graph bodies; updated 2026-06-15)
- https://learn.microsoft.com/en-us/entra/identity/authentication/concept-certificate-based-authentication-technical-deep-dive (affinity, bindings, strengths, sign-in log fields)

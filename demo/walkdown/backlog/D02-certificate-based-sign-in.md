# D02. Certificate-based sign-in (the smart-card path)

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Backlog · 3 h, plus up to 1 hour of waiting for the revocation test · cost: DC01 running + under $0.01 storage · needs DC01

## Ticket (open it first)

- **Summary:** D02: Entra certificate-based authentication with the lab CA, revocation proven
- **Priority:** Medium
- **Request:** Clinicians with a badge certificate must sign in with it, as MFA. Trust the lab CA in Entra, bind the certificate to the user, require it for a pilot group in report-only, and prove that a revoked certificate stops working.
- **Done when:** The pilot user signs in with the certificate (sign-in log: certificate, multifactor), and after revocation the same certificate is refused (the minutes noted).

## Must already exist

Chapter 2 (DC01, Cloud Sync). Chapter 7 part 1 (enable_premium). A synced pilot user. Chapter 32's Windows 11 VM (VirtualBox on this PC), or this PC's browser, for the test certificate.

**With C04:** the CRL account and its container are public on purpose (RFC 5280: anyone who checks a certificate must read the CRL without a sign-in). C04's rules PS1 and PS2 accept them through the reviewed entry in `lab/policy/data/standing-access.json` (`public_storage_allowlist`). Both chapters can run, in either order.

## Steps

1. [PC, WSL] `run-on-dc.py lab/scripts/dc/cba/Set-CbaOnDc.ps1` (dry run). → The CA name, its SKI and the CA certificate block. Save the block as `lab-root-ca.cer`. **LIVE**
2. [PC] PR flow, branch `kan-d02-cba`. In `lab/terraform/envs/dev/lab.tfvars`: `enable_cba_trust = true`, `cba_crl_storage_account_name = "stcrlidlab<LAB_SUFFIX>"`, `cba_lab_ca_ski = "<SKI from step 1>"`. None of the three is secret (the CRL URL is public by design, and the SKI is in every certificate the CA issues). The plan runs on GitHub, so a `TF_VAR_` set on the PC never reaches it. → The plan adds the CRL account, the strength and CA012 (report-only). **LIVE**
3. [DC01, Bastion] certtmpl.msc > Smartcard User > Duplicate: name `CH-CBA-Pilot`; Subject Name: build from AD, UPN in SAN; Issuance Requirements: 1 authorized signature, application policy Certificate Request Agent; Security: Enroll for the account you use on DC01 only. **LIVE**
4. [PC, WSL] `run-on-dc.py .../Set-CbaOnDc.ps1 --param Apply=yes --param CrlBaseUrl=<crl_url>`. → The internet CDP is added, a CRL is printed, and the templates `CH-CBA-Pilot` and `EnrollmentAgent` are issued by the CA. Save the CRL block as a file. Upload it: `az storage blob upload --auth-mode login --account-name <crl account> -c crl -n "<CA name>.crl" -f <file>` (give yourself Storage Blob Data Contributor on the account first). → `curl -I` on the URL gives 200. **LIVE**
5. [DC01, Bastion] certmgr.msc > Personal > All Tasks > Request New Certificate > **Enrollment Agent** > Enroll. → An Enrollment Agent certificate in Personal. Then Personal > All Tasks > Advanced Operations > Enroll On Behalf Of: signing certificate = that Enrollment Agent certificate, template `CH-CBA-Pilot`, the pilot user. Export it as a PFX with a strong password. Note its serial number. **LIVE**
6. [PC] `Set-CertificateBasedAuth.ps1 -CaCertificatePath lab-root-ca.cer -CrlUrl <url> -PilotGroupId <CBA-Pilot-SmartCard>` (plan), then `-Apply`. → Entra ID > Authentication methods > Certificate-based authentication: enabled for the pilot group. **LIVE**
7. [Device] Import the PFX. Sign in to `https://myapps.microsoft.com` as the pilot user > "Use a certificate or smart card". → Signed in. Sign-in log > Authentication Details: certificate, "multiFactorAuthentication"; CA012 report-only: Success. **LIVE**
8. [PC, WSL] Shorten the CRL first, so Entra's cached copy expires soon: `run-on-dc.py .../Set-CbaOnDc.ps1 --param Apply=yes --param CrlPeriodHours=1`, upload that CRL. Wait until the CRL that Entra fetched in step 7 has expired (its "Next update", up to one week with the default period; to avoid the wait, run this step before step 7). Then revoke: `--param Apply=yes --param RevokeSerial=<serial>`, upload the new CRL. Sign in again every 5 minutes. → Refused, within about one CRL period (1 hour); note the minutes. **LIVE**

## Say this (in your own words)

- Entra CBA is free, and a certificate counts as phishing-resistant MFA when a rule makes it multifactor. (Learn, "Microsoft Entra CBA Overview", read 2026-12-05)
- Without a CRL URL that Entra can reach, a revoked certificate still works. That is why the CRL is on the internet, and why the plan rules allow that one account by name. (Learn, "Set up Microsoft Entra CBA"; ADR 0083 amendment)
- Entra keeps a CRL until it expires, so the CRL period is how fast a revocation takes effect. A hospital sets it to hours, not a week. (ADR 0071 amendment)
- Every CA in the trust store can sign in as any matching user, so a trust-store change raises a High alert. (ADR 0071, `cba-trust-changed.kql`)

## If it goes wrong

- Step 5 has no "Enrollment Agent" template: step 4 did not publish it. Run step 4 again; read the "Template EnrollmentAgent" line.
- Step 7 "certificate validation failed": the CRL URL is wrong or not uploaded, or the uploaded CRL expired (with a 1-hour period, upload each new CRL at once). Check `curl -I`; the sign-in log names the CRL error.
- Step 7 picks no certificate: close the browser (it caches the choice), open a new one.
- Step 8 still signs in after an hour: Entra still holds the CRL fetched before the period was shortened. Read its "Next update" (`certutil -dump <file>.crl`) and wait until then. The CRL timing is not confirmed: check on the day.
- New CAs take up to 10 minutes to reach issuer hints. Wait, then retry.
- Locked-out pilot user: remove the user from CBA-Pilot-SmartCard; the TAP flow restores MFA (ADR 0016).

## Undo

PR: `enable_cba_trust = false` and clear `cba_crl_storage_account_name` and `cba_lab_ca_ski` (deletes the CRL account, the strength, CA012). Entra ID > Authentication methods > Certificate-based authentication > Disable. Public key infrastructure > delete "Contoso Health Lab PKI". On DC01: `Set-CbaOnDc.ps1 --param Apply=yes --param CrlPeriodHours=168` (the default week again), remove the internet CDP entry if DC01 stays, delete the Enrollment Agent certificate from Personal. On the PC and the device: delete the PFX and `lab-root-ca.cer`, and remove the imported certificate (certmgr.msc > Personal). Stop DC01 (RUN-PLAN).

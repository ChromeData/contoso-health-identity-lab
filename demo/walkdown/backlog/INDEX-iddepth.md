# Backlog index: identity depth (D01 to D09)

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Nine optional chapters. None is in the timed core run. Each has a decision record (ADR 0070 to 0078), code behind a flag that is off, tests, and a runbook. Prices and licences were read on 2026-12-05 (sources in each ADR).
Status words are the lab's own (ADR README, rules 1 and 3). "BUILT" means offline checks pass and nothing was applied.

Chapters that need **DC01** (it bills only while it runs; do them on the RUN-PLAN DC days): **D02, D04, D08 (drill 3), D09**.
Chapters that need a **Windows device**: **D04, D06**. This backlog builds none: both use chapter 32's device, the Windows 11 evaluation VM in VirtualBox on the PC (Entra joined, Intune compliant). It is outside the lab network, so it cannot reach DC01.

**Run together:** D06 with chapter 32 (same device). D08 after core chapter 35 (its CA drill is chapter 35's). D09 after core chapter 31 (the vaulted Tier-0 accounts).

| # | What it shows | Why the hospital needs it | Cost for one session; bills while idle | Licence; trial covers it? | Hours | Must exist first | Status |
|---|---|---|---|---|---|---|---|
| [D01](D01-customer-identity.md) | A separate External ID tenant for patients: email one-time passcode sign-up, a custom attribute, branding, an OIDC sample app | Patients must sign up for the portal without becoming staff | $0 (first 50,000 MAU free); nothing idle | External ID, MAU-billed with a linked subscription; free at this size | 2.5 | Azure subscription | BUILT (Terraform 7/7, unit 9/9, Pester) |
| [D02](D02-certificate-based-sign-in.md) | Entra certificate-based sign-in with the lab's AD CS: trust store, CRL on the internet (a reviewed exception to C04's rules), binding, a certificate-MFA strength, a revocation test with a 1-hour CRL | Clinicians use badge certificates (smart cards) at shared stations | DC01 hours + under $0.01 storage; CRL account ~$0 idle | CBA is free (Learn); CA012 needs P1: E5 trial | 3 + up to 1 h of waiting | DC01, chapter 2, a synced pilot user | BUILT (Terraform 4/4, KqlLite 6/6, Pester) |
| [D03](D03-linux-in-the-same-identity-system.md) | SSH to Ubuntu with Entra ID, sudo only through PIM, sudo in the logs, an alarm on a local account; SSSD compared; port 22 from the operator IP in the pipeline config vault | The hospital runs Linux servers; copied SSH keys are a standing credential | ~$0.11 for 3 h (B2ats_v2 $0.0094/h + IP $0.005/h + disk); stopped: ~$0.17/day | Extension: none; PIM for Azure resources: P2, E5 trial | 2 | Chapters 7, 9, 16; your IP in `tf-operator-ip-ranges` | BUILT (Terraform 7/7 + root 4/4, KqlLite 7/7) |
| [D04](D04-windows-sign-in-without-passwords.md) | Windows Hello for Business with cloud Kerberos trust: PIN sign-in shown; the ticket to an on-premises share explained, not shown | Staff on assigned devices stop typing passwords | DC01 hours; the device $0 | Intune for the policy: E5 trial; WHfB itself no premium (verify) | 2 | DC01, chapter 32's device, Intune | BUILT (Pester); low value: half of the proof is explained |
| [D05](D05-your-own-provisioning-endpoint.md) | A real SCIM 2.0 service (Microsoft's reference code) on Container Apps, provisioned as a non-gallery app: mappings, matching, scoping, create/update/disable | In-house apps (the shift rota) need joiner, mover and leaver like the bought ones | $0 if deleted the same day: one replica runs all the time, so the free grant lasts about 8 days a month | Provisioning: Entra ID P1/P2 (verify edition): E5 trial | 2.5 | Chapter 7, a GHCR account | BUILT (Terraform 3/3; the container smoke test was reported 10/10 on 2026-12-05, no record kept) |
| [D06](D06-tokens-that-are-harder-to-steal.md) | Token protection (existing CA011, report-only) with its sign-in log fields; a timed CAE test: a disabled user refused within 15 minutes | A stolen token must be worth less than a stolen password | $0 | Token protection: P1; CAE critical events: any tenant | 1.5 | Chapter 32 and its device, a mailbox | BUILT (Pester); reuses CA011 |
| [D07](D07-third-party-app-permissions.md) | Review of every existing app grant with an action, an alarm on user consent to a first-day app (a verified-publisher app), the admin-consent request flow, app governance if licensed | Consent phishing bypasses MFA; auditors ask for app permission reviews | $0 | None for the script and rule; app governance needs Defender for Cloud Apps (check the E5 trial on the day) | 2 | Chapters 14, 16 | BUILT (Pester; rule cases emulator-only) |
| [D08](D08-recovering-identity-after-a-disaster.md) | Three timed drills: Entra soft-delete restore, a deleted CA policy restored, an AD Recycle Bin restore; an alarm on hard deletes; what a forest recovery needs | After an incident the hospital must put identity back, with measured times | $0 + DC01 hours for drill 3 | None | 2.5 | Chapters 7, 16, 19, 35; DC01 | BUILT (Pester; rule cases emulator-only) |
| [D09](D09-reviewing-attack-paths-in-active-directory.md) | BloodHound CE review of the lab domain (SharpHound DCOnly), every path to Tier 0 classified (vaulted by design, fixed, or accepted), re-scan | AD attack paths are the core of Tier-0 work | DC01 hours; cents of throwaway storage for the session; $0 tools | None (BloodHound CE Apache-2.0, SharpHound GPL-3.0) | 2.5 | Chapters 11 and 31, DC01, Docker; not on the N01 hub day | BUILT (compose check passed; transfer.sh stub test; scripts dry-run checked) |

**Merge and split.** The nine topics stayed nine chapters: each has its own system and its own proof. D06 does not build a new token-protection policy: it reuses the lab's CA011 pilot and adds the evidence and the CAE test. D08 points to core chapter 35 for a changed CA policy and keeps the deleted-policy restore. D07 builds on the existing consent policy and consent rule. The reviewer suggested merging D06 into chapter 32 and D08's CA drill into chapter 35; they are linked instead (above).

## Ranking (value to the hospital's identity and privileged-access programme)

1. **D09 AD attack paths.** Tier-0 path analysis and remediation is the heart of privileged access, and it reads the lab's own vault design.
2. **D03 Linux with Entra and PIM.** No SSH keys, sudo just in time; real cloud infrastructure as code.
3. **D05 Own SCIM endpoint.** Shows the provisioning internals and container hosting.
4. **D08 Recovery drills.** "How do we recover?" with three measured answers.
5. **D02 Certificate-based sign-in.** Hospital-specific and rarer than passkeys; PKI depth.
6. **D07 App permissions.** High value and cheap; partly covered by the core lab already.
7. **D06 Tokens.** Important, but the proof is a report-only log field and a timer.
8. **D01 Customer identity.** A different product line; good breadth, less privileged access.
9. **D04 Windows Hello.** Valuable, but half of its proof cannot be shown with chapter 32's device.

## Test commands (offline)

```bash
# Terraform (WSL, Terraform 1.16.5), each: init -backend=false, validate, test
for d in modules/cba-trust modules/linux-entra-vm modules/scim-endpoint external-id envs/dev; do
  terraform -chdir=lab/terraform/$d init -backend=false && terraform -chdir=lab/terraform/$d validate && terraform -chdir=lab/terraform/$d test
done   # envs/dev with -var-file=lab.tfvars, as CI does
python3 -I lab/monitoring/kusto-harness/harness.py check
python3 -I -m unittest discover -s lab/external-id/portal-app/tests -v
pwsh -c 'Invoke-Pester lab/scripts/powershell/tests/IdDepthScripts.Tests.ps1, lab/scripts/powershell/tests/IdDepthRules.Tests.ps1'
bash lab/bloodhound/tests/transfer.test.sh      # D09's throwaway store, stub az
bash lab/scim-endpoint/smoke-test.sh --clean     # needs Docker; operator-run; keep its output in lab/scim-endpoint/findings/
```

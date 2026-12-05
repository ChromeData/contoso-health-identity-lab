# ADR 0073: Windows sign-in without passwords (Windows Hello for Business, cloud Kerberos trust)

- **Status:** BUILT. `lab/scripts/powershell/whfb/Set-WhfbCloudTrustPolicy.ps1` (Pester), `lab/scripts/dc/whfb/Test-EntraKerberosServer.ps1` (read-only, ASCII check). Never applied. Depends on a Windows device this chapter does not build. Backlog chapter D04.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario. Not a real employer.

## Context

Staff on assigned Windows devices still type a password at the lock screen.
The password is the phishable part. Windows Hello for Business (WHfB)
replaces it with a key bound to the device's TPM, unlocked by a PIN or a
face. The hard part in a hybrid hospital is the file shares and old apps
that still need a Kerberos ticket from AD.

Learn ("Windows Hello for Business cloud Kerberos trust deployment guide",
updated 2026-10-08):
- join types: Microsoft Entra join and Microsoft Entra hybrid join;
- Microsoft Entra Kerberos makes an `AzureADKerberos` object in AD that
  "appears as a read only domain controller (RODC) object" and is "only
  used by Microsoft Entra ID to generate TGTs" (partial TGTs that the DC
  exchanges for full ones);
- its Password Replication Policy blocks privileged accounts by default,
  and relaxing it is "not recommended";
- Intune settings: Use Windows Hello For Business, Use Cloud Trust For On
  Prem Auth, Require Security Device (or the PassportForWork CSP);
- certificate trust, if enabled, wins over cloud Kerberos trust;
- not supported: RDP/VDI with supplied credentials, Run as, a first
  hybrid-join sign-in without line of sight to a DC.

## Options considered

1. **Cloud Kerberos trust (chosen).** No PKI for users, no key sync wait;
   Microsoft's recommended model for new deployments.
2. **Key trust.** Needs DC certificates and key write-back; first sign-in
   waits for sync.
3. **Certificate trust.** Needs AD FS and a user certificate per device.
   The lab retires AD FS (ADR 0009).
4. **FIDO2 security key at the lock screen.** ADR 0014's answer for SHARED
   workstations. WHfB is per user, per device: it fits ASSIGNED devices.

## Decision

1. Microsoft Entra Kerberos on DC01 with `Set-AzureADKerberosServer`
   (AzureADHybridAuthenticationManagement module). It needs an interactive
   Entra sign-in and a Domain Admin, so the owner runs it in a Bastion
   session (runbook D04 step 3). `Test-EntraKerberosServer.ps1` then proves
   the object exists and still denies privileged groups.
2. One Intune custom profile with the three documented CSP settings,
   assigned to the pilot device group only (`Set-WhfbCloudTrustPolicy.ps1`).
3. The device: the one the device-compliance chapter chooses (the lab's
   `intune-vm` module or a Windows evaluation VM on the owner's PC). This
   chapter does not build a second device. If that device is Entra-joined
   and not domain-joined, the on-premises proof is a Kerberos ticket for a
   share on DC01 (`klist` shows a TGT from the domain after a PIN sign-in).
4. The hybrid-join variant is described, not built: the lab has no hybrid
   join (Cloud Sync, ADR 0001, does not do device write-back).

## Consequences

- **Licences:** WHfB itself needs no Entra premium licence; Intune policy
  delivery needs Intune (Microsoft 365 E5 trial); MFA at enrolment uses the
  methods the tenant already has. verify: Learn's WHfB licensing table on
  the day.
- **Cost:** $0 for this chapter; DC01 must run for steps 3 and 6 (DC01's
  own cost, RUN-PLAN DC days), and the Windows device costs whatever its
  chapter states.
- **Admins cannot use it to reach AD.** By design (RODC password
  replication policy). Tier-0 admins keep the Bastion path (ADR 0036).
- **Not built:** biometrics, PIN reset service, multi-factor unlock.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| PIN sign-in on the pilot device; `dsregcmd /status` shows `NgcSet : YES` | device | fill after running |
| `klist` shows a ticket for the DC01 share after the PIN sign-in | device | fill after running |
| `Test-EntraKerberosServer.ps1` all PASS | DC01 | 4/4 |

## Amendment 2026-12-05: the device is decided, and the on-premises ticket is explained, not shown (review 2)

- **The device.** Chapter 32 decided it: the Windows 11 evaluation VM in
  VirtualBox on the owner's PC, Entra joined and Intune enrolled. "Another
  chapter decides" is no longer open.
- **What that device cannot show.** It is on the internet, not in the lab
  network, so it has no line of sight to DC01. The second half of the
  proof (a PIN sign-in, then `klist` shows a ticket for a share on DC01)
  cannot run on it. The `intune-vm` alternative is reachable only through
  Bastion RDP, and Learn lists RDP as not supported for the Windows Hello
  sign-in.
- **Decision.** D04 is "PIN sign-in, and the on-premises ticket
  explained": the Kerberos server object is created and checked on DC01
  (`Test-EntraKerberosServer.ps1`), the PIN sign-in is shown, and the
  partial-ticket exchange is explained with Learn's diagram. Bringing up
  N05's VPN on that device would give it a path to DC01, but the Azure VPN
  Client and the cloud Kerberos ticket together were not tested: an
  option for the owner, not the plan.
- **Value.** With half of its proof explained rather than shown, D04 is in
  the backlog README's "do last" list.

## Revisit trigger

- The lab gets a hybrid-joined device, or shared devices move to WHfB.

## Evidence

- `lab/scripts/powershell/whfb/Set-WhfbCloudTrustPolicy.ps1`
- `lab/scripts/dc/whfb/Test-EntraKerberosServer.ps1`
- Runbook: `demo/walkdown/backlog/D04-windows-sign-in-without-passwords.md`

## Sources (read 2026-12-05)

- https://learn.microsoft.com/en-us/windows/security/identity-protection/hello-for-business/deploy/hybrid-cloud-kerberos-trust
- https://learn.microsoft.com/en-us/entra/identity/authentication/howto-authentication-passwordless-security-key-on-premises (the Microsoft Entra Kerberos module and cmdlets). verify: cmdlet parameters on the day.

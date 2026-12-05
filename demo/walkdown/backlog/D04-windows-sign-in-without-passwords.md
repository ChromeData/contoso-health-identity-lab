# D04. Windows sign-in without passwords

Backlog · 2 h · cost: DC01 running + $0 for the device (chapter 32's VirtualBox VM) · needs DC01 and chapter 32's device · **half of the proof is explained, not shown: the device cannot reach DC01. Low value for the effort; run it last** (README, "Do last")

## Ticket (open it first)

- **Summary:** D04: Windows Hello for Business with cloud Kerberos trust on the pilot device
- **Priority:** Medium
- **Request:** Staff on assigned Windows devices sign in with a PIN or face, not a password, and still reach on-premises shares.
- **Done when:** The pilot user signs in with a PIN on chapter 32's device; the Entra Kerberos server object on DC01 passes its 4 checks; the on-premises ticket exchange is explained (the device has no line of sight to DC01).

## Must already exist

DC01 running (chapter 2). Chapter 32's device: the Windows 11 evaluation VM in VirtualBox on this PC, Entra joined and Intune enrolled (chapter 32 decided it). This chapter does not build one. A pilot device group in Entra with that device. The device is on the internet, not in the lab network, so it cannot reach DC01: the `klist` proof cannot run on it. (The Intune PC in Azure is reachable only by Bastion RDP, and Learn lists RDP as not supported for the Windows Hello sign-in.)

## Steps

1. [PC] Intune admin center > Devices > the chapter 32 VM: compliant, in the pilot device group. **LIVE**
2. [DC01, Bastion, as contosoadmin] `Install-Module AzureADHybridAuthenticationManagement`. **LIVE**
3. [DC01, Bastion] `Set-AzureADKerberosServer -Domain <domain> -UserPrincipalName <Hybrid Identity Admin>` (sign in when asked). (check on the day: parameters) → No error. **LIVE**
4. [PC, WSL] `run-on-dc.py lab/scripts/dc/whfb/Test-EntraKerberosServer.ps1`. → 4 PASS. **LIVE**
5. [PC] `Connect-MgGraph -Scopes DeviceManagementConfiguration.ReadWrite.All,Group.Read.All`. `Set-WhfbCloudTrustPolicy.ps1 -TenantId <id> -PilotDeviceGroupId <id>` (plan), then `-Apply`. → Intune admin center > Devices > Configuration: the D04 profile, assigned to the group. **LIVE**
6. [Device] Sync (Settings > Accounts > Access work or school > Info > Sync). Sign out, sign in. → The Windows Hello set-up asks for MFA, then a PIN. `dsregcmd /status` shows `NgcSet : YES`. **LIVE**
7. [Device] Lock, sign in with the PIN. → Signed in with no password. Then explain, do not run: with a line of sight to DC01, `dir \\DC01\SYSVOL` and `klist` would show a krbtgt ticket from the domain, traded for Entra's partial ticket. An option, not tested: connect the device to N05's VPN first. **LIVE**

## Say this (in your own words)

- Entra issues a partial Kerberos ticket, and DC01 trades it for a full one: no user certificates and no key sync wait. (Learn, "WHfB cloud Kerberos trust deployment guide", read 2026-12-05)
- The AzureADKerberos object is like a read-only DC that cannot sign privileged accounts in; I checked that it still denies them. (same page; `Test-EntraKerberosServer.ps1`)
- WHfB is per user, per device, so it suits assigned devices; shared stations use a FIDO2 key (ADR 0014). (ADR 0073)

## If it goes wrong

- No Hello prompt: the profile has not reached the device. Intune > the device > Device configuration: check the state; sync again.
- A profile sets "Use certificate for on-premises authentication": certificate trust wins. The script warns about it. Remove that setting.
- The PIN sign-in asks for a password: the profile has not applied yet, or the user did not finish the Hello set-up. Sync again, sign out and in.

## Undo

Intune: delete the D04 profile. On the device: `certutil -deletehellocontainer` as the user, sign out. On DC01 (optional): `Remove-AzureADKerberosServer`. Stop DC01 and the device as their chapters say.

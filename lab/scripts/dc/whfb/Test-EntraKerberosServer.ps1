<#
.SYNOPSIS
    Read-only check of Microsoft Entra Kerberos on DC01 (backlog D04, ADR
    0073): the AzureADKerberos read-only DC object exists, its krbtgt account
    exists, and its Password Replication Policy still DENIES the privileged
    groups. Runs ON DC01 as SYSTEM through lab/scripts/dc/run-on-dc.py.
    Changes nothing.

.DESCRIPTION
    Windows PowerShell 5.1, ActiveDirectory module. ASCII only.

    Learn (WHfB cloud Kerberos trust deployment guide, read 2026-12-05): the
    object CN=AzureADKerberos,OU=Domain Controllers,<domain> "appears as a
    read only domain controller (RODC) object" and is "only used by Microsoft
    Entra ID to generate TGTs"; its default Password Replication Policy does
    not let high-privilege accounts sign in with cloud Kerberos trust, and
    relaxing it "is not recommended". This script proves that is still true.

    Creating the object is NOT done here: Set-AzureADKerberosServer
    (AzureADHybridAuthenticationManagement module) needs an interactive Entra
    sign-in (Hybrid Identity Administrator) and a Domain Admin, so it runs
    in a Bastion session on DC01 (runbook D04 step 3).

    Checks (PASS/FAIL):
      1. CN=AzureADKerberos exists under OU=Domain Controllers.
      2. Its krbtgt account (krbtgt_AzureAD) exists.
      3. msDS-NeverRevealGroup includes the Denied RODC Password Replication
         Group (which holds Domain Admins, Enterprise Admins and the other
         built-in privileged groups).
      4. msDS-RevealOnDemandGroup does not include Domain Admins.
#>
#Requires -Version 5.1
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

function Write-Check { param([string]$Name, [bool]$Ok) Write-Output ((@('FAIL', 'PASS')[[int]$Ok]) + ' ' + $Name) }

$domain = Get-ADDomain
$dn = 'CN=AzureADKerberos,OU=Domain Controllers,' + $domain.DistinguishedName
$obj = Get-ADObject -Filter "distinguishedName -eq '$dn'" -Properties 'msDS-NeverRevealGroup', 'msDS-RevealOnDemandGroup', 'msDS-KrbTgtLink'
Write-Check 'AzureADKerberos object exists' ([bool]$obj)
if (-not $obj) { Write-Output 'Run Set-AzureADKerberosServer first (runbook D04 step 3).'; return }

$krb = $null
if ($obj.'msDS-KrbTgtLink') { $krb = Get-ADUser -Identity $obj.'msDS-KrbTgtLink' -ErrorAction SilentlyContinue }
Write-Check ('its krbtgt account exists (' + $(if ($krb) { $krb.SamAccountName } else { 'none' }) + ')') ([bool]$krb)

$denied = Get-ADGroup -Identity "$($domain.DomainSID.Value)-572"   # Denied RODC Password Replication Group
$never = @($obj.'msDS-NeverRevealGroup')
Write-Check 'privileged groups are denied (Denied RODC Password Replication Group in NeverReveal)' ($never -contains $denied.DistinguishedName)

$da = Get-ADGroup -Identity "$($domain.DomainSID.Value)-512"
$reveal = @($obj.'msDS-RevealOnDemandGroup')
Write-Check 'Domain Admins are NOT allowed to reveal on demand' ($reveal -notcontains $da.DistinguishedName)

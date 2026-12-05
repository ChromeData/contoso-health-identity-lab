<#
.SYNOPSIS
    Checks the two known Tier-0 path candidates of the D09 BloodHound review
    in the lab domain, and closes the one that is a real leftover (backlog
    D09, ADR 0078 and its amendment of 2026-12-05). Runs ON DC01 as SYSTEM
    through lab/scripts/dc/run-on-dc.py. It always reports; it changes AD
    only with Fix=A and Apply=yes.

.DESCRIPTION
    Windows PowerShell 5.1, ActiveDirectory module. ASCII only.

    A  svc-vault-rotator -> Reset Password on AdminSDHolder (and on the
       ServiceAccounts OU). Made only by an OLD build of
       02-Configure-Domain.ps1 (VaultAccounts=create, before ADR 0036 retired
       the Vault stand-in). Chapter 2 now runs VaultAccounts=tier0-only, which
       does NOT make this account, so in the current build the report says
       "does not exist" and there is nothing to fix. If it exists, SDProp
       copies AdminSDHolder's ACL to every protected account, so it can reset
       the password of every Domain Admin (BloodHound: ForceChangePassword
       edges to Tier 0). Fix=A removes its ACEs from both objects (dsacls /R),
       reads the ACLs back, runs SDProp now, and disables the account.

    B  tier0-admin-01 / tier0-admin-02: REPORT ONLY, never changed. They are
       Domain Admins on purpose: the Delinea vault of chapter 31 holds and
       rotates their passwords, and a person gets one only through an
       approved, recorded check-out (ADR 0050). BloodHound still draws them as
       members of Domain Admins; the control is the vault, not the group. The
       report shows what the review must confirm: enabled, in Domain Admins,
       "sensitive and cannot be delegated", and the days since the last
       password change (the vault changes it at each check-in). They stay out
       of Protected Users on purpose (Set-AdTiering.ps1 header: the Bastion
       path into DC01 uses NTLM). An earlier version of this script removed
       them from Domain Admins and disabled them: that broke chapter 31
       (review 2, 2026-12-05). Fix=B is refused.

    Any OTHER path the review shows is not fixed here: record it, and fix it
    in its own pull request to the hardening scripts (runbook D09).

    Every change is read back. A read-back that disagrees stops the script.

.PARAMETER Apply
    'yes' changes AD (fix A only). Anything else is a dry run.

.PARAMETER Fix
    '' (report only) or 'A'.
#>
#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$Apply = 'no',
    [string]$Fix = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

function Write-Step { param([string]$Text) Write-Output ("[paths] " + $Text) }
function Write-Check { param([string]$Name, [bool]$Ok) Write-Output ((@('FAIL', 'PASS')[[int]$Ok]) + ' ' + $Name) }

$fixes = @($Fix -split ',' | ForEach-Object { $_.Trim().ToUpper() } | Where-Object { $_ })
foreach ($f in $fixes) {
    if ($f -eq 'B') { throw 'Fix=B is refused: tier0-admin-01/02 are the vault accounts of chapter 31. This script only reports them.' }
    if ($f -ne 'A') { throw "Unknown fix '$f'. Use Fix=A, or no Fix for a report." }
}
$doApply = ($Apply -eq 'yes')

$domain = Get-ADDomain
$base = $domain.DistinguishedName
$netbios = $domain.NetBIOSName
$adminSd = "CN=AdminSDHolder,CN=System,$base"
$svcOu = "OU=ServiceAccounts,$base"
$resetPwd = [guid]'00299570-246d-11d0-a768-00aa006e0529'   # User-Force-Change-Password

function Get-RotatorAce {
    param([string]$Dn, [string]$Sid)
    $sd = (Get-ADObject $Dn -Properties nTSecurityDescriptor).nTSecurityDescriptor
    return @($sd.GetAccessRules($true, $false, [Security.Principal.SecurityIdentifier]) | Where-Object { $_.IdentityReference.Value -eq $Sid })
}

# --- A: the Vault-era rotator (expected absent) --------------------------------
$rot = Get-ADUser -Filter "SamAccountName -eq 'svc-vault-rotator'" -Properties Enabled
if (-not $rot) { Write-Step 'A: svc-vault-rotator does not exist (chapter 2 builds with VaultAccounts=tier0-only): no path, nothing to fix.' }
else {
    $sid = $rot.SID.Value
    foreach ($dn in $adminSd, $svcOu) {
        $aces = Get-RotatorAce -Dn $dn -Sid $sid
        Write-Step ("A: " + $aces.Count + " ACE(s) for svc-vault-rotator on " + $dn + " (Reset Password: " + [bool](@($aces | Where-Object { $_.ObjectType -eq $resetPwd }).Count) + ")")
    }
    if ($doApply -and ($fixes -contains 'A')) {
        foreach ($dn in $adminSd, $svcOu) {
            $out = dsacls $dn /R "$netbios\svc-vault-rotator"
            if ($LASTEXITCODE -ne 0) { throw "dsacls /R on $dn failed ($LASTEXITCODE): $($out -join ' ')" }
            Write-Check "A: no svc-vault-rotator ACE left on $dn" ((Get-RotatorAce -Dn $dn -Sid $sid).Count -eq 0)
        }
        $rootDse = [ADSI]'LDAP://RootDSE'
        $rootDse.Put('runProtectAdminGroupsTask', 1)
        $rootDse.SetInfo()
        Disable-ADAccount -Identity $rot
        Write-Check 'A: svc-vault-rotator disabled' (-not (Get-ADUser $rot -Properties Enabled).Enabled)
        Write-Step 'A: SDProp triggered; protected accounts lose the inherited ACE when it finishes.'
    }
}

# --- B: the vaulted Tier-0 accounts of chapter 31 (report only) ---------------
$da = Get-ADGroup -Identity "$($domain.DomainSID.Value)-512"
foreach ($n in 'tier0-admin-01', 'tier0-admin-02') {
    $u = Get-ADUser -Filter "SamAccountName -eq '$n'" -Properties MemberOf, Enabled, AccountNotDelegated, PasswordLastSet
    if (-not $u) { Write-Step "B: $n does not exist (chapter 2 ran with VaultAccounts=skip, or chapter 31 is not built)."; continue }
    $inDa = @($u.MemberOf) -contains $da.DistinguishedName
    $days = if ($u.PasswordLastSet) { [int]((Get-Date) - $u.PasswordLastSet).TotalDays } else { -1 }
    Write-Step ("B: " + $n + " (vault account, chapter 31): enabled " + $u.Enabled + "; Domain Admins " + $inDa + "; not delegable " + $u.AccountNotDelegated + "; password changed " + $days + " day(s) ago. Report only.")
}

if (-not $doApply) { Write-Step 'Dry run: nothing changed. Fix=A Apply=yes only if A exists and the review shows its path.' }

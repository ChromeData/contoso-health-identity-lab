<#
.SYNOPSIS
    AD object-restore drill on DC01 (backlog D08, ADR 0077): turn on the AD
    Recycle Bin if it is off, delete a throwaway user that is in a throwaway
    group, restore it with Restore-ADObject, and prove the group membership
    came back. Runs ON DC01 as SYSTEM through lab/scripts/dc/run-on-dc.py.
    Without Apply=yes it only reports.

.DESCRIPTION
    Windows PowerShell 5.1, ActiveDirectory module. ASCII only.

    THE RECYCLE BIN IS ONE-WAY. "Once the Recycle Bin is enabled, it can't be
    disabled" (Microsoft Learn, "Active Directory Recycle Bin"). The lab
    accepts that: it is Microsoft's recommended setting. EnableRecycleBin=yes
    is a separate second key for that one step.

    WHERE THE TEST OBJECTS LIVE: CN=Users, which is outside the Cloud Sync
    scope (the same choice as Test-AdHardening.ps1's sign-in proof), so the
    drill never reaches Entra. Names start with "drill-ad-".

    STEPS (Apply=yes)
      1. Recycle Bin state (and, with EnableRecycleBin=yes, enable it).
      2. Create group drill-ad-group-<stamp> and user drill-ad-user-<stamp>
         (disabled, random password never stored), add the user to the group.
      3. Delete the user. Find it with -IncludeDeletedObjects.
      4. Restore-ADObject. Time it.
      5. Verify: the user is back in CN=Users with the same objectGUID and is
         a member of the group again (with the Recycle Bin, linked
         attributes such as group membership come back; without it, a
         tombstone reanimation loses them).
      6. Clean up: delete the user and the group (they stay in the Recycle
         Bin for the deleted-object lifetime, then are purged by AD).
    Output: PASS/FAIL per step and the restore time in seconds.

    NOT IN THIS DRILL (say so on camera): an authoritative restore (DSRM,
    ntdsutil "authoritative restore", needed when the Recycle Bin was off or
    a whole OU tree must win replication), and a forest recovery (Microsoft's
    "AD Forest Recovery" guide: restore one DC per domain from a backup taken
    before the incident, seize roles, raise RID pool, reset krbtgt twice,
    clean metadata). The lab has one DC and no system-state backup.

.PARAMETER Apply
    'yes' runs the drill. Anything else reports the Recycle Bin state only.

.PARAMETER EnableRecycleBin
    'yes' turns the Recycle Bin on if it is off (one-way).
#>
#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$Apply = 'no',
    [string]$EnableRecycleBin = 'no'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

function Write-Step { param([string]$Text) Write-Output ("[ad-dr] " + $Text) }
function Write-Verdict { param([string]$Name, [bool]$Ok) Write-Output ((@('FAIL', 'PASS')[[int]$Ok]) + ' ' + $Name) }

$domain = Get-ADDomain
$forest = Get-ADForest
$rb = Get-ADOptionalFeature -Filter "Name -eq 'Recycle Bin Feature'"
$rbOn = @($rb.EnabledScopes).Count -gt 0
Write-Step ("Forest " + $forest.Name + ", mode " + $forest.ForestMode + "; Recycle Bin " + @('OFF', 'ON')[[int]$rbOn])

if ($Apply -ne 'yes') { Write-Step 'Dry run: nothing changed.'; return }

if (-not $rbOn) {
    if ($EnableRecycleBin -ne 'yes') { throw 'The Recycle Bin is off. Re-run with EnableRecycleBin=yes (one-way; see the header).' }
    Enable-ADOptionalFeature -Identity 'Recycle Bin Feature' -Scope ForestOrConfigurationSet -Target $forest.Name -Confirm:$false
    $rbOn = @((Get-ADOptionalFeature -Filter "Name -eq 'Recycle Bin Feature'").EnabledScopes).Count -gt 0
    Write-Verdict 'Recycle Bin enabled' $rbOn
    if (-not $rbOn) { throw 'The Recycle Bin did not turn on.' }
}

$stamp = [datetime]::UtcNow.ToString('yyyyMMddHHmmss')
$usersCn = 'CN=Users,' + $domain.DistinguishedName
$userName = 'drill-ad-user-' + $stamp
$groupName = 'drill-ad-group-' + $stamp
function New-DrillSecret {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingConvertToSecureStringWithPlainText', '', Justification = 'A random password made in memory for a disabled throwaway account; never stored, printed or reused.')]
    param()
    $bytes = New-Object byte[] 24
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    return (ConvertTo-SecureString ('Dr!' + [Convert]::ToBase64String($bytes)) -AsPlainText -Force)
}
$pw = New-DrillSecret

$group = New-ADGroup -Name $groupName -SamAccountName $groupName -GroupScope Global -GroupCategory Security -Path $usersCn -PassThru
$user = New-ADUser -Name $userName -SamAccountName $userName.Substring(0, [Math]::Min(20, $userName.Length)) -Path $usersCn -AccountPassword $pw -Enabled $false -PassThru
Add-ADGroupMember -Identity $group -Members $user
$guid = $user.ObjectGUID
Write-Verdict "created $userName in $groupName" $true

Remove-ADUser -Identity $user -Confirm:$false
$deleted = Get-ADObject -Filter "objectGUID -eq '$guid'" -IncludeDeletedObjects -Properties isDeleted, lastKnownParent
Write-Verdict 'the user is in the Deleted Objects container' ([bool]($deleted -and $deleted.isDeleted))

$t0 = [datetime]::UtcNow
Restore-ADObject -Identity $deleted
$seconds = [Math]::Round(([datetime]::UtcNow - $t0).TotalSeconds, 2)
$back = Get-ADUser -Identity $guid -Properties MemberOf
Write-Verdict "restored with the same objectGUID in $seconds s" ([bool]($back -and $back.ObjectGUID -eq $guid -and $back.DistinguishedName -like "*,$usersCn"))
$member = @($back.MemberOf) -contains $group.DistinguishedName
Write-Verdict 'group membership came back (linked attribute)' $member

Remove-ADUser -Identity $guid -Confirm:$false
Remove-ADGroup -Identity $group -Confirm:$false
Write-Step 'Cleaned up: the drill user and group are deleted again (kept in the Recycle Bin until AD purges them).'
if (-not $member) { throw 'Drill FAILED: membership not restored.' }
Write-Step ("RESULT PASS, restore " + $seconds + " s")

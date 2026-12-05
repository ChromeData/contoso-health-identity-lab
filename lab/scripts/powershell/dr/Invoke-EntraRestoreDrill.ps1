<#
.SYNOPSIS
    Entra soft-delete restore drill (backlog D08, ADR 0077): create a
    throwaway user, security group and app registration, delete all three,
    find them in deleted items, restore them, and prove they came back with
    the same object ids and the user's group membership. Timed. Read-only
    report by default; the drill runs only with -Apply.

.DESCRIPTION
    Microsoft Learn, "Recover from deletions in Microsoft Entra ID" (read
    2026-12-05): users, Microsoft 365 groups, cloud security groups, app
    registrations, service principals, administrative units, Conditional
    Access policies and named locations are SOFT deleted and restorable for
    30 days; "Hard delete" and every other object type cannot be restored by
    anyone. For a user, soft delete keeps "ObjectID, group memberships,
    roles, licenses, and application assignments".

    THE DRILL (-Apply)
      1. create drill-user-<stamp> (disabled, no password kept),
         drill-group-<stamp> (security, cloud) with the user as member, and
         drill-app-<stamp> (app registration, no credential);
      2. delete all three (DELETE /users, /groups, /applications);
      3. list them in /directory/deletedItems/<type>;
      4. restore each (POST /directory/deletedItems/{id}/restore), timed;
      5. verify: same ids, the user is a member of the group again;
      6. clean up: delete all three again AND purge them (hard delete),
         so the drill leaves nothing behind. The purge is what
         entra-hard-delete.kql is meant to catch: expect that alert.
    The report (-OutFile) holds names, verdicts and seconds, no ids.

    REFUSALS: every name must start with "drill-"; the script never deletes
    an object it did not create in this run.

.PARAMETER Apply
    Run the drill. Without it, the script lists what is in deleted items now.

.PARAMETER OutFile
    Where to write the JSON result (default lab/scripts/powershell/out/).

.EXAMPLE
    Connect-MgGraph -Scopes 'User.ReadWrite.All','Group.ReadWrite.All','Application.ReadWrite.All','Directory.ReadWrite.All'
    ./Invoke-EntraRestoreDrill.ps1           # list deleted items only
    ./Invoke-EntraRestoreDrill.ps1 -Apply    # run the drill
#>

#Requires -Version 7.0

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter()]
    [switch]$Apply,

    [Parameter()]
    [string]$OutFile = (Join-Path $PSScriptRoot '..' 'out' ("entra-restore-drill-{0:yyyyMMddTHHmmssZ}.json" -f [datetime]::UtcNow)),

    [Parameter()]
    [ValidatePattern('^[a-z0-9.-]+\.[a-z]{2,}$')]
    [string]$UpnDomain = 'contosohealthlab.onmicrosoft.com'
)

function Write-Console {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Interactive operator console: status lines for the person running the script, not pipeline data.')]
    param()
    Write-Host @args
}

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$Graph = 'https://graph.microsoft.com/v1.0'

function Get-DrillName {
    # Pure. All drill objects share one stamp and the "drill-" prefix.
    param([Parameter(Mandatory)][string]$Kind, [Parameter(Mandatory)][string]$Stamp)
    if ($Kind -notin 'user', 'group', 'app') { throw "Unknown kind '$Kind'" }
    return "drill-$Kind-$Stamp"
}

function Assert-DrillObject {
    # Pure. The only guard between this script and a real object.
    param([Parameter(Mandatory)][string]$DisplayName, [Parameter(Mandatory)][string]$Stamp)
    if (-not ($DisplayName.StartsWith('drill-') -and $DisplayName.EndsWith("-$Stamp"))) {
        throw "Refusing to touch '$DisplayName': not an object of this drill run."
    }
}

function Get-DrillPassword {
    # A random password that is used once and never stored or printed.
    $b = [byte[]]::new(24)
    [System.Security.Cryptography.RandomNumberGenerator]::Fill($b)
    return 'Dr1!' + [Convert]::ToBase64String($b)
}

if ($null -eq (Get-MgContext)) { throw 'Not signed in. Connect-MgGraph first (scopes in the header).' }

foreach ($type in 'microsoft.graph.user', 'microsoft.graph.group', 'microsoft.graph.application') {
    $items = (Invoke-MgGraphRequest -Method GET -Uri "$Graph/directory/deletedItems/$type`?`$select=id,displayName,deletedDateTime").value
    Write-Console ("  deleted {0,-28} {1}" -f $type, @($items).Count)
}
if (-not $Apply) { Write-Console 'Report only. -Apply runs the drill.' -ForegroundColor Yellow; return }

$stamp = [datetime]::UtcNow.ToString('yyyyMMddHHmmss')
$result = [ordered]@{ started = [datetime]::UtcNow.ToString('o'); steps = [System.Collections.Generic.List[object]]::new() }
function Add-Step { param([string]$Name, [bool]$Ok, [double]$Seconds = 0) $result.steps.Add([ordered]@{ step = $Name; pass = $Ok; seconds = $Seconds }); Write-Console ("{0} {1}" -f (@('FAIL', 'PASS')[[int]$Ok]), $Name) }

$uName = Get-DrillName -Kind user -Stamp $stamp
$gName = Get-DrillName -Kind group -Stamp $stamp
$aName = Get-DrillName -Kind app -Stamp $stamp

if (-not $PSCmdlet.ShouldProcess("$uName, $gName, $aName", 'Create, delete, restore, purge')) { return }

$user = Invoke-MgGraphRequest -Method POST -Uri "$Graph/users" -ContentType 'application/json' -Body (@{
        accountEnabled = $false; displayName = $uName; mailNickname = $uName; userPrincipalName = "$uName@$UpnDomain"
        passwordProfile = @{ forceChangePasswordNextSignIn = $true; password = (Get-DrillPassword) }
    } | ConvertTo-Json)
$group = Invoke-MgGraphRequest -Method POST -Uri "$Graph/groups" -ContentType 'application/json' -Body (@{
        displayName = $gName; mailNickname = $gName; mailEnabled = $false; securityEnabled = $true
        'members@odata.bind' = @("$Graph/directoryObjects/$($user.id)")
    } | ConvertTo-Json)
$app = Invoke-MgGraphRequest -Method POST -Uri "$Graph/applications" -ContentType 'application/json' -Body (@{ displayName = $aName } | ConvertTo-Json)
Add-Step 'created user, group (user is a member) and app' $true

$objects = @(
    @{ Name = $uName; Id = $user.id; Path = 'users' },
    @{ Name = $gName; Id = $group.id; Path = 'groups' },
    @{ Name = $aName; Id = $app.id; Path = 'applications' })
foreach ($o in $objects) { Assert-DrillObject -DisplayName $o.Name -Stamp $stamp; Invoke-MgGraphRequest -Method DELETE -Uri "$Graph/$($o.Path)/$($o.Id)" | Out-Null }
Start-Sleep -Seconds 10   # deletedItems is eventually consistent
foreach ($o in $objects) {
    $found = $null
    try { $found = Invoke-MgGraphRequest -Method GET -Uri "$Graph/directory/deletedItems/$($o.Id)" } catch { $found = $null }
    Add-Step "$($o.Name) is in deleted items" ([bool]$found)
}
foreach ($o in $objects) {
    $t0 = [datetime]::UtcNow
    $r = Invoke-MgGraphRequest -Method POST -Uri "$Graph/directory/deletedItems/$($o.Id)/restore" -ContentType 'application/json' -Body '{}'
    Add-Step "$($o.Name) restored with the same id" ($r.id -eq $o.Id) ([Math]::Round(([datetime]::UtcNow - $t0).TotalSeconds, 2))
}
Start-Sleep -Seconds 10
$members = (Invoke-MgGraphRequest -Method GET -Uri "$Graph/groups/$($group.id)/members?`$select=id").value
Add-Step 'the user is a member of the group again' (@($members | Where-Object { $_.id -eq $user.id }).Count -eq 1)

# Clean up: delete and purge (hard delete) everything this run made.
foreach ($o in $objects) {
    Assert-DrillObject -DisplayName $o.Name -Stamp $stamp
    Invoke-MgGraphRequest -Method DELETE -Uri "$Graph/$($o.Path)/$($o.Id)" | Out-Null
}
Start-Sleep -Seconds 10
foreach ($o in $objects) { Invoke-MgGraphRequest -Method DELETE -Uri "$Graph/directory/deletedItems/$($o.Id)" | Out-Null }
Add-Step 'cleaned up (deleted and purged; expect the entra-hard-delete alert)' $true

$result.finished = [datetime]::UtcNow.ToString('o')
$result.pass = -not ($result.steps | Where-Object { -not $_.pass })
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $OutFile) | Out-Null
($result | ConvertTo-Json -Depth 6) | Set-Content -LiteralPath $OutFile -Encoding utf8NoBOM
Write-Console "Result: $(@('FAIL', 'PASS')[[int]$result.pass]) -> $OutFile"
if (-not $result.pass) { exit 1 }

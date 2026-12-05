<#
.SYNOPSIS
    Review of every permission grant third-party apps hold in the tenant:
    delegated grants (oauth2PermissionGrants) and application permissions
    (app role assignments to service principals). Read-only. Writes a CSV
    and prints a summary with a recommended action per grant. Backlog D07,
    ADR 0076.

.DESCRIPTION
    The lab already PREVENTS new risky consent (Set-ConsentPolicy.ps1: users
    consent only to verified publishers for low-impact scopes; everything
    else goes to the admin-consent workflow) and DETECTS it
    (app-consent-granted.kql, app-consent-new-app-by-user.kql). Neither looks
    at grants that existed before those controls. This script does.

    PER GRANT IT REPORTS
      app, publisher (verified or not), home tenant (this tenant, Microsoft,
      or another one), grant kind (Delegated-AllPrincipals,
      Delegated-OneUser, Application), resource, permissions, the high-risk
      ones (same list as app-consent-granted.kql), the app's last sign-in
      (beta servicePrincipalSignInActivities, if readable), and an action:
        Revoke  high-risk permission AND (unverified publisher from another
                tenant, OR no sign-in for -StaleDays)
        Review  any other high-risk permission, or tenant-wide consent from
                an unverified publisher
        Keep    the rest
    It never revokes. Revoking is an app-owner decision (runbook D07 step 4:
    the portal's Permissions blade, or Remove-MgOauth2PermissionGrant).

    Microsoft's first-party apps (owner tenant f8cdef31-a31e-4b4a-93e4-5f571e91255a)
    are skipped: their grants are platform plumbing, not third-party consent.

.PARAMETER StaleDays
    No sign-in for this many days counts as unused (default 90).

.PARAMETER OutFile
    CSV path (default lab/scripts/powershell/out/, gitignored).

.EXAMPLE
    Connect-MgGraph -Scopes 'Application.Read.All','Directory.Read.All','AuditLog.Read.All'
    ./Get-OAuthGrantReview.ps1
#>

#Requires -Version 7.0

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateRange(7, 365)]
    [int]$StaleDays = 90,

    [Parameter()]
    [string]$OutFile = (Join-Path $PSScriptRoot '..' 'out' ("oauth-grant-review-{0:yyyyMMddTHHmmssZ}.csv" -f [datetime]::UtcNow))
)

function Write-Console {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Interactive operator console: status lines for the person running the script, not pipeline data.')]
    param()
    Write-Host @args
}

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Graph = 'https://graph.microsoft.com/v1.0'
$MicrosoftTenantId = 'f8cdef31-a31e-4b4a-93e4-5f571e91255a'
# Keep in step with lab/kql/app-consent-granted.kql (HighRiskPermissions).
$HighRiskPermissions = @(
    'Mail.Read', 'Mail.ReadWrite', 'Mail.Send', 'MailboxSettings.ReadWrite', 'EWS.AccessAsUser.All', 'full_access_as_app',
    'Contacts.Read', 'Files.Read.All', 'Files.ReadWrite.All', 'Sites.Read.All', 'Sites.ReadWrite.All', 'Sites.FullControl.All',
    'Notes.Read.All', 'Directory.ReadWrite.All', 'Directory.AccessAsUser.All', 'Application.ReadWrite.All',
    'AppRoleAssignment.ReadWrite.All', 'RoleManagement.ReadWrite.Directory', 'RoleAssignmentSchedule.ReadWrite.Directory',
    'RoleEligibilitySchedule.ReadWrite.Directory', 'RoleManagementPolicy.ReadWrite.Directory',
    'PrivilegedAccess.ReadWrite.AzureADGroup', 'PrivilegedAssignmentSchedule.ReadWrite.AzureADGroup',
    'PrivilegedEligibilitySchedule.ReadWrite.AzureADGroup', 'User.ReadWrite.All', 'User-PasswordProfile.ReadWrite.All',
    'Group.ReadWrite.All', 'GroupMember.ReadWrite.All', 'Policy.ReadWrite.ConditionalAccess', 'Policy.ReadWrite.PermissionGrant',
    'Policy.ReadWrite.AuthenticationMethod', 'UserAuthenticationMethod.ReadWrite.All', 'Domain.ReadWrite.All',
    'Organization.ReadWrite.All', 'EntitlementManagement.ReadWrite.All')

function Get-GrantAction {
    # Pure. The recommended action for one grant.
    param(
        [string[]]$Permissions,
        [bool]$VerifiedPublisher,
        [bool]$ForeignTenant,
        [bool]$TenantWide,
        [Nullable[datetime]]$LastSignIn,
        [datetime]$Now = [datetime]::UtcNow,
        [int]$StaleAfterDays = 90
    )
    $risky = @($Permissions | Where-Object { $_ -in $HighRiskPermissions })
    $stale = ($null -eq $LastSignIn) -or (($Now - $LastSignIn).TotalDays -gt $StaleAfterDays)
    if ($risky.Count -gt 0 -and (($ForeignTenant -and -not $VerifiedPublisher) -or $stale)) { return 'Revoke' }
    if ($risky.Count -gt 0) { return 'Review' }
    if ($TenantWide -and $ForeignTenant -and -not $VerifiedPublisher) { return 'Review' }
    return 'Keep'
}

function Get-AllPage {
    param([string]$Uri)
    $out = [System.Collections.Generic.List[object]]::new()
    while ($Uri) {
        $page = Invoke-MgGraphRequest -Method GET -Uri $Uri
        foreach ($v in $page.value) { $out.Add($v) }
        $Uri = if ($page.ContainsKey('@odata.nextLink')) { $page['@odata.nextLink'] } else { $null }
    }
    return , $out.ToArray()
}

$ctx = Get-MgContext
if ($null -eq $ctx) { throw 'Not signed in. Connect-MgGraph first (scopes in the header).' }
$tenantId = $ctx.TenantId

$sps = Get-AllPage "$Graph/servicePrincipals?`$select=id,appId,displayName,appOwnerOrganizationId,verifiedPublisher,servicePrincipalType&`$top=999"
$byId = @{}
foreach ($sp in $sps) { $byId[$sp.id] = $sp }

$lastSignIn = @{}
try {
    foreach ($a in (Get-AllPage 'https://graph.microsoft.com/beta/reports/servicePrincipalSignInActivities')) {
        if ($a.lastSignInActivity -and $a.lastSignInActivity.lastSignInDateTime) { $lastSignIn[$a.appId] = [datetime]$a.lastSignInActivity.lastSignInDateTime }
    }
}
catch { Write-Console "  last sign-in not readable ($($_.Exception.Message)); every grant counts as unused." -ForegroundColor Yellow }

$rows = [System.Collections.Generic.List[object]]::new()
foreach ($g in (Get-AllPage "$Graph/oauth2PermissionGrants?`$top=999")) {
    $client = $byId[$g.clientId]
    if (-not $client -or $client.appOwnerOrganizationId -eq $MicrosoftTenantId) { continue }
    $perms = @(($g.scope -split '\s+') | Where-Object { $_ })
    $kind = if ($g.consentType -eq 'AllPrincipals') { 'Delegated-AllPrincipals' } else { 'Delegated-OneUser' }
    $rows.Add([pscustomobject]@{ Client = $client; Kind = $kind; Resource = $byId[$g.resourceId].displayName; Permissions = $perms })
}
foreach ($client in $sps | Where-Object { $_.appOwnerOrganizationId -ne $MicrosoftTenantId }) {
    foreach ($ar in (Get-AllPage "$Graph/servicePrincipals/$($client.id)/appRoleAssignments")) {
        $res = $byId[$ar.resourceId]
        $roleName = $null
        if ($res) {
            $full = Invoke-MgGraphRequest -Method GET -Uri "$Graph/servicePrincipals/$($res.id)?`$select=appRoles"
            $roleName = @($full.appRoles | Where-Object { $_.id -eq $ar.appRoleId } | ForEach-Object { $_.value }) | Select-Object -First 1
        }
        $rows.Add([pscustomobject]@{ Client = $client; Kind = 'Application'; Resource = $ar.resourceDisplayName; Permissions = @($roleName | Where-Object { $_ }) })
    }
}

$report = foreach ($r in $rows) {
    $c = $r.Client
    $verified = [bool]($c.verifiedPublisher -and $c.verifiedPublisher.verifiedPublisherId)
    $foreign = $c.appOwnerOrganizationId -and ($c.appOwnerOrganizationId -ne $tenantId)
    $tenantWide = $r.Kind -ne 'Delegated-OneUser'
    $last = if ($lastSignIn.ContainsKey($c.appId)) { $lastSignIn[$c.appId] } else { $null }
    [pscustomobject]@{
        App               = $c.displayName
        AppId             = $c.appId
        Publisher         = $(if ($verified) { "verified: $($c.verifiedPublisher.displayName)" } else { 'not verified' })
        HomeTenant        = $(if (-not $foreign) { 'this tenant' } else { 'another tenant' })
        Kind              = $r.Kind
        Resource          = $r.Resource
        Permissions       = ($r.Permissions -join ' ')
        HighRisk          = (@($r.Permissions | Where-Object { $_ -in $HighRiskPermissions }) -join ' ')
        LastSignInUtc     = $(if ($last) { $last.ToString('u') } else { '' })
        Action            = Get-GrantAction -Permissions $r.Permissions -VerifiedPublisher $verified -ForeignTenant ([bool]$foreign) -TenantWide $tenantWide -LastSignIn $last -StaleAfterDays $StaleDays
    }
}

New-Item -ItemType Directory -Force -Path (Split-Path -Parent $OutFile) | Out-Null
@($report) | Export-Csv -LiteralPath $OutFile -NoTypeInformation -Encoding utf8NoBOM
$counts = @($report) | Group-Object Action | ForEach-Object { "$($_.Name)=$($_.Count)" }
Write-Console "Grants reviewed: $(@($report).Count) ($($counts -join ', ')). CSV: $OutFile"
@($report) | Where-Object Action -ne 'Keep' | Sort-Object Action, App | Format-Table App, Kind, HighRisk, Publisher, LastSignInUtc, Action -AutoSize | Out-String | Write-Output

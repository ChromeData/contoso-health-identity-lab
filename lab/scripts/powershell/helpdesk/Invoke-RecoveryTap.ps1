<#
.SYNOPSIS
    Issues ONE recovery Temporary Access Pass (TAP) for a workforce user, and
    only after the ServiceNow incident shows a verified recovery (ADR 0042,
    chapter 27). Refuses everything else. Never writes the TAP anywhere.

.DESCRIPTION
    The help-desk analyst runs this after:
      1. the incident's recovery state is "verified" (the ServiceNow business
         rule br_recovery_verified.js allows that state only when every check
         of ContosoRecoveryVerification passed), and
      2. the analyst activated PIM-Helpdesk-Recovery with the incident number
         in the justification (modules/helpdesk-recovery: 1 hour, ticket).

    The script checks both again, from the systems themselves, then:
      * refuses an admin, a member of a role-assignable group, a guest, a
        disabled account or break-glass (V3 or never: IAM L2);
      * refuses an incident that names another account, is assigned to another
        analyst, or was not verified at V2 / V2-C;
      * issues a ONE-TIME TAP of at most 60 minutes (the TAP policy allows 480
        for joiners; this tool refuses more than 60);
      * prints the TAP once on this console, for delivery to the verified
        third party or in person (Rule 3), and writes a work note to the
        incident WITHOUT the TAP value.

    Status: BUILT, tested with Pester mocks (tests/Invoke-RecoveryTap.Tests.ps1).
    Not run in a tenant.

.PARAMETER IncidentNumber
    ServiceNow incident, INC + 7 digits.

.PARAMETER TargetUserPrincipalName
    The account to recover. Must equal the incident's u_target_upn.

.PARAMETER RecoveryGroupId
    Object id of PIM-Helpdesk-Recovery (Terraform output recovery_group_object_id).

.PARAMETER ServiceNowInstance
    Host name, for example dev467702.service-now.com.

.PARAMETER ServiceNowCredential
    The analyst's ServiceNow credential (read the incident, write a work note).

.PARAMETER LifetimeMinutes
    10 to 60. Default 60.

.GRAPH SCOPES (delegated, the analyst's own session)
    UserAuthenticationMethod.ReadWrite.All   create the TAP (the role limits WHO)
    User.Read.All, GroupMember.Read.All      check the target
    PrivilegedAssignmentSchedule.Read.AzureADGroup   check the analyst's activation

.EXAMPLE
    Connect-MgGraph -Scopes UserAuthenticationMethod.ReadWrite.All,User.Read.All,GroupMember.Read.All,PrivilegedAssignmentSchedule.Read.AzureADGroup
    ./Invoke-RecoveryTap.ps1 -IncidentNumber INC0010042 -TargetUserPrincipalName nora.diaz@contosohealthlab.com `
        -RecoveryGroupId <id> -ServiceNowInstance dev467702.service-now.com -ServiceNowCredential (Get-Credential) -WhatIf
#>

#Requires -Version 7.0

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^INC[0-9]{7}$')]
    [string]$IncidentNumber,

    [Parameter(Mandatory)]
    [ValidatePattern('^[^@\s]+@[^@\s]+\.[^@\s]+$')]
    [string]$TargetUserPrincipalName,

    [Parameter(Mandatory)]
    [ValidatePattern('^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$')]
    [string]$RecoveryGroupId,

    [Parameter(Mandatory)]
    [ValidatePattern('^[a-z0-9-]+\.service-now\.com$')]
    [string]$ServiceNowInstance,

    [Parameter(Mandatory)]
    [pscredential]$ServiceNowCredential,

    [Parameter()]
    [ValidateRange(10, 60)]
    [int]$LifetimeMinutes = 60
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$graph = 'https://graph.microsoft.com/v1.0'

function Deny-Recovery([string]$Why) {
    throw "REFUSED ($IncidentNumber): $Why Nothing was changed."
}

# --- 1. The analyst: who runs this, and is the recovery role ACTIVE now ------
$me = Invoke-MgGraphRequest -Method GET -Uri "$graph/me?`$select=id,userPrincipalName"
$active = Invoke-MgGraphRequest -Method GET -Uri ("$graph/identityGovernance/privilegedAccess/group/assignmentScheduleInstances?`$filter=groupId eq '{0}' and principalId eq '{1}'" -f $RecoveryGroupId, $me['id'])
$instances = @($active['value'] | Where-Object { $_ -and $_['accessId'] -eq 'member' -and $_['assignmentType'] -eq 'activated' })
if ($instances.Count -eq 0) {
    Deny-Recovery 'You have no ACTIVE PIM-Helpdesk-Recovery activation. Activate it with the incident number in the justification.'
}

# --- 2. The incident: verified, for this account, assigned to you ------------
$fields = 'sys_id,number,u_recovery_state,u_recovery_level,u_target_upn,u_tap_delivery,assigned_to.user_name,u_verified_by'
$uri = "https://$ServiceNowInstance/api/now/table/incident?sysparm_query=number=$IncidentNumber&sysparm_fields=$fields&sysparm_limit=1"
$snow = Invoke-RestMethod -Method Get -Uri $uri -Credential $ServiceNowCredential -Headers @{ Accept = 'application/json' }
$inc = @($snow.result) | Select-Object -First 1
if (-not $inc) { Deny-Recovery 'Incident not found.' }
if ("$($inc.u_recovery_state)" -ne 'verified') { Deny-Recovery "The incident's recovery state is '$($inc.u_recovery_state)', not 'verified'." }
if ("$($inc.u_recovery_level)" -notin @('V2', 'V2-C')) { Deny-Recovery "Level '$($inc.u_recovery_level)' does not allow a help-desk TAP (V2 or V2-C only)." }
if ("$($inc.u_target_upn)" -ne $TargetUserPrincipalName) { Deny-Recovery 'The incident names another account.' }
if ("$($inc.'assigned_to.user_name')" -ne "$($me['userPrincipalName'])") { Deny-Recovery 'The incident is assigned to another analyst.' }
if ("$($inc.u_tap_delivery)" -notin @('manager', 'in_person', 'charge_nurse')) { Deny-Recovery 'The delivery is not to the manager, the charge nurse or in person.' }

# --- 3. The target: an ordinary, enabled member account ------------------------
if ($TargetUserPrincipalName -match '^bg-admin-[0-9]{2}@') { Deny-Recovery 'Break-glass is never recovered through the help desk.' }
$user = Invoke-MgGraphRequest -Method GET -Uri "$graph/users/$([uri]::EscapeDataString($TargetUserPrincipalName))?`$select=id,accountEnabled,userType"
if ("$($user['userType'])" -ne 'Member') { Deny-Recovery 'Guests are recovered by their home organisation.' }
if (-not $user['accountEnabled']) { Deny-Recovery 'The account is disabled (a leaver or a containment).' }
$memberOf = Invoke-MgGraphRequest -Method GET -Uri "$graph/users/$($user['id'])/transitiveMemberOf?`$select=id,displayName,isAssignableToRole"
$privileged = @($memberOf['value'] | Where-Object {
        $_ -and ("$($_['@odata.type'])" -eq '#microsoft.graph.directoryRole' -or $_['isAssignableToRole'] -eq $true)
    })
if ($privileged.Count -gt 0) {
    Deny-Recovery "The account holds an admin role or a role-assignable group ($(@($privileged | ForEach-Object { $_['displayName'] }) -join ', ')): V3, transfer to IAM L2."
}

# --- 4. Issue the TAP, one-time, short ------------------------------------------
if (-not $PSCmdlet.ShouldProcess($TargetUserPrincipalName, "issue a one-time $LifetimeMinutes-minute TAP for $IncidentNumber")) { return }
$body = @{ isUsableOnce = $true; lifetimeInMinutes = $LifetimeMinutes } | ConvertTo-Json
$tap = Invoke-MgGraphRequest -Method POST -Uri "$graph/users/$($user['id'])/authentication/temporaryAccessPassMethods" -Body $body -ContentType 'application/json'

# --- 5. Work note WITHOUT the TAP, then show the TAP once -----------------------
$note = "Recovery TAP issued by $($me['userPrincipalName']) for $TargetUserPrincipalName under PIM-Helpdesk-Recovery: one-time, $LifetimeMinutes minutes, delivery $($inc.u_tap_delivery). The TAP value is not recorded."
$patchUri = "https://$ServiceNowInstance/api/now/table/incident/$($inc.sys_id)"
Invoke-RestMethod -Method Patch -Uri $patchUri -Credential $ServiceNowCredential -ContentType 'application/json' `
    -Body (@{ work_notes = $note; u_recovery_state = 'tap_issued' } | ConvertTo-Json) | Out-Null

[pscustomobject]@{
    Incident             = $IncidentNumber
    Target               = $TargetUserPrincipalName
    LifetimeMinutes      = $LifetimeMinutes
    IsUsableOnce         = $true
    DeliverTo            = "$($inc.u_tap_delivery)"
    # Shown once on this console. Never paste it into the ticket, chat or mail.
    TemporaryAccessPass  = "$($tap['temporaryAccessPass'])"
}

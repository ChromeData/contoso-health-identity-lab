<#
    ContosoTenant.psm1 - the lab's own tenant checks (chapter 35, ADR 0054).

    WHY: config-drift.yml (ADR 0021) compares the tenant with OUR last
    reviewed export. Maester compares it with a PUBLISHED baseline. Neither
    says the lab's INTENT in plain rules. These four checks do, and each one
    fails on the drift it names:

      CT.01  Break-Glass-Admins is excluded from EVERY Conditional Access
             policy, in any state (ADR 0003). Maester MT.1005 only asks for
             "at least one" emergency account.
      CT.02  No standing (permanent, active) Global Administrator except the
             break-glass accounts. Everyone else gets it through PIM.
      CT.03  Security defaults are off AND at least one ENABLED policy asks
             for MFA: never neither.
      CT.04  Every policy is named "CAnnn - ...": a policy made by hand in the
             portal stands out.

    DATA: Get-ContosoTenantState reads Microsoft Graph, READ-ONLY, in the
    session the caller opened (Connect-MgGraph; the workflow uses the PLAN
    app over OIDC, no secret), or a fixture file for offline tests. The
    state is reduced to the fields the checks need: no names of people.

    Graph calls (all GET): identity/conditionalAccess/policies
    (Policy.Read.All); policies/identitySecurityDefaultsEnforcementPolicy
    (Policy.Read.All); groups?$filter=displayName eq '...' and its members
    (Group.Read.All); roleManagement/directory/roleAssignmentScheduleInstances
    for Global Administrator (RoleManagement.Read.Directory). All are in the
    PLAN app's default roles (modules/pipeline-identity plan_graph_roles).
#>

Set-StrictMode -Version Latest

$script:GlobalAdminRoleId = '62e90394-69f5-4237-9190-012177145e10'

function Get-ContosoTenantState {
    [CmdletBinding()]
    param(
        [string]$FixturePath,
        [string]$BreakGlassGroupName = 'Break-Glass-Admins'
    )
    if ($FixturePath) {
        return (Get-Content -LiteralPath $FixturePath -Raw | ConvertFrom-Json -AsHashtable)
    }
    $g = 'https://graph.microsoft.com/v1.0'
    $policies = [System.Collections.Generic.List[object]]::new()
    $uri = "$g/identity/conditionalAccess/policies"
    while ($uri) {
        $page = Invoke-MgGraphRequest -Method GET -Uri $uri -OutputType Hashtable
        foreach ($p in $page['value']) { $policies.Add($p) }
        $uri = $page['@odata.nextLink']
    }
    $sd = Invoke-MgGraphRequest -Method GET -Uri "$g/policies/identitySecurityDefaultsEnforcementPolicy" -OutputType Hashtable
    $flt = [uri]::EscapeDataString("displayName eq '$BreakGlassGroupName'")
    $grp = @((Invoke-MgGraphRequest -Method GET -Uri "$g/groups?`$filter=$flt&`$select=id" -OutputType Hashtable)['value'])
    if ($grp.Count -ne 1) { throw "Expected exactly one group named '$BreakGlassGroupName', found $($grp.Count)." }
    $bgId = $grp[0]['id']
    $members = @((Invoke-MgGraphRequest -Method GET -Uri "$g/groups/$bgId/members?`$select=id" -OutputType Hashtable)['value'] | ForEach-Object { $_['id'] })
    $flt = [uri]::EscapeDataString("roleDefinitionId eq '$script:GlobalAdminRoleId'")
    $ga = @((Invoke-MgGraphRequest -Method GET -Uri "$g/roleManagement/directory/roleAssignmentScheduleInstances?`$filter=$flt" -OutputType Hashtable)['value'] |
        ForEach-Object { @{ principalId = $_['principalId']; assignmentType = $_['assignmentType']; endDateTime = $_['endDateTime'] } })
    @{
        securityDefaultsEnabled   = [bool]$sd['isEnabled']
        breakGlassGroupId         = $bgId
        breakGlassUserIds         = $members
        conditionalAccessPolicies = @($policies | ForEach-Object {
                @{
                    id            = $_['id']
                    displayName   = $_['displayName']
                    state         = $_['state']
                    excludeGroups = @($_['conditions']['users']['excludeGroups'])
                    grantControls = @(if ($_['grantControls']) { $_['grantControls']['builtInControls'] })
                    authStrength  = [bool]($_['grantControls'] -and $_['grantControls']['authenticationStrength'])
                }
            })
        globalAdminAssignments    = $ga
    }
}

function New-CheckResult([string]$Id, [string]$Title, [string[]]$Findings) {
    # A check with no finding hands in $null; @($null) has one element.
    $f = @($Findings | Where-Object { $_ })
    [pscustomobject]@{ Id = $Id; Title = $Title; Passed = ($f.Count -eq 0); Findings = $f }
}

function Test-ContosoBreakGlassExcluded {
    param([Parameter(Mandatory)][hashtable]$State)
    $bad = foreach ($p in $State.conditionalAccessPolicies) {
        if (@($p.excludeGroups) -notcontains $State.breakGlassGroupId) { "$($p.displayName) ($($p.state)) does not exclude Break-Glass-Admins" }
    }
    New-CheckResult 'CT.01' 'Break-Glass-Admins is excluded from every Conditional Access policy' $bad
}

function Test-ContosoNoStandingGlobalAdmin {
    param([Parameter(Mandatory)][hashtable]$State)
    $bad = foreach ($a in $State.globalAdminAssignments) {
        $permanent = $a.assignmentType -eq 'Assigned' -and -not $a.endDateTime
        if ($permanent -and @($State.breakGlassUserIds) -notcontains $a.principalId) { "principal $($a.principalId) holds Global Administrator permanently, outside PIM" }
    }
    New-CheckResult 'CT.02' 'No standing Global Administrator except the break-glass accounts' $bad
}

function Test-ContosoMfaNeverNeither {
    param([Parameter(Mandatory)][hashtable]$State)
    $mfa = @($State.conditionalAccessPolicies | Where-Object { $_.state -eq 'enabled' -and (@($_.grantControls) -contains 'mfa' -or $_.authStrength) })
    $bad = @()
    if ($State.securityDefaultsEnabled) { $bad += 'security defaults are ON: the lab replaces them with Conditional Access (they block enforcing a policy, field note 2)' }
    if ($mfa.Count -eq 0) { $bad += 'no ENABLED policy asks for MFA or an authentication strength: with security defaults off, nothing asks for MFA' }
    New-CheckResult 'CT.03' 'Security defaults off and MFA enforced by an enabled policy' $bad
}

function Test-ContosoPolicyNames {
    param([Parameter(Mandatory)][hashtable]$State)
    $bad = foreach ($p in $State.conditionalAccessPolicies) {
        if ($p.displayName -notmatch '^CA\d{3} - ') { "'$($p.displayName)' is not named CAnnn - ...: made outside the code?" }
    }
    New-CheckResult 'CT.04' 'Every Conditional Access policy comes from the code (CAnnn - name)' $bad
}

function Invoke-ContosoTenantChecks {
    param([Parameter(Mandatory)][hashtable]$State)
    Test-ContosoBreakGlassExcluded -State $State
    Test-ContosoNoStandingGlobalAdmin -State $State
    Test-ContosoMfaNeverNeither -State $State
    Test-ContosoPolicyNames -State $State
}

Export-ModuleMember -Function Get-ContosoTenantState, Test-ContosoBreakGlassExcluded, Test-ContosoNoStandingGlobalAdmin,
    Test-ContosoMfaNeverNeither, Test-ContosoPolicyNames, Invoke-ContosoTenantChecks

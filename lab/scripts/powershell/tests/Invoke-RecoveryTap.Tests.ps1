<#
    Invoke-RecoveryTap.Tests.ps1 - the help-desk recovery TAP tool (ADR 0042,
    chapter 27) against mocks only: a scripted Graph and a scripted ServiceNow.
    No tenant, no instance. Each WRONG CASE must refuse and must never reach
    the TAP POST.
#>

BeforeAll {
    $script:Tool = (Resolve-Path (Join-Path $PSScriptRoot '..' 'helpdesk' 'Invoke-RecoveryTap.ps1')).Path
    if (-not (Get-Command Invoke-MgGraphRequest -ErrorAction SilentlyContinue)) {
        function global:Invoke-MgGraphRequest { param($Method, $Uri, $Body, $ContentType, $Headers) }
    }
    $script:Cred = [pscredential]::new('raj.analyst', [securestring]::new())
    $script:ToolArgs = @{
        IncidentNumber          = 'INC0010042'
        TargetUserPrincipalName = 'nora.diaz@contosohealthlab.com'
        RecoveryGroupId         = '12121212-1212-1212-1212-121212121212'
        ServiceNowInstance      = 'dev000000.service-now.com'
        ServiceNowCredential    = $script:Cred
        Confirm                 = $false
    }

    function Set-World {
        param(
            [hashtable]$Incident = @{},
            [object[]]$Activations = @(@{ accessId = 'member'; assignmentType = 'activated' }),
            [hashtable]$User = @{},
            [object[]]$MemberOf = @(@{ '@odata.type' = '#microsoft.graph.group'; displayName = 'All-Nurses'; isAssignableToRole = $false })
        )
        $global:RTW = @{}
        $inc = @{
            sys_id = 'abc123'; number = 'INC0010042'; u_recovery_state = 'verified'; u_recovery_level = 'V2'
            u_target_upn = 'nora.diaz@contosohealthlab.com'; u_tap_delivery = 'manager'
            'assigned_to.user_name' = 'adm-raj.patel@contosohealthlab.com'; u_verified_by = 'raj'
        }
        foreach ($k in $Incident.Keys) { $inc[$k] = $Incident[$k] }
        $global:RTW.Incident = [pscustomobject]$inc
        $u = @{ id = '33333333-3333-3333-3333-333333333333'; accountEnabled = $true; userType = 'Member' }
        foreach ($k in $User.Keys) { $u[$k] = $User[$k] }
        $global:RTW.User = $u
        $global:RTW.Activations = $Activations
        $global:RTW.MemberOf = $MemberOf
        $global:RTW.Posts = [System.Collections.Generic.List[object]]::new()
        $global:RTW.Patches = [System.Collections.Generic.List[object]]::new()

        Mock Invoke-MgGraphRequest -ParameterFilter { $Method -eq 'GET' -and $Uri -like '*/me?*' } -MockWith { @{ id = '11111111-1111-1111-1111-111111111111'; userPrincipalName = 'adm-raj.patel@contosohealthlab.com' } }
        Mock Invoke-MgGraphRequest -ParameterFilter { $Method -eq 'GET' -and $Uri -like '*assignmentScheduleInstances*' } -MockWith { @{ value = $global:RTW.Activations } }
        Mock Invoke-MgGraphRequest -ParameterFilter { $Method -eq 'GET' -and $Uri -like '*/transitiveMemberOf*' } -MockWith { @{ value = $global:RTW.MemberOf } }
        Mock Invoke-MgGraphRequest -ParameterFilter { $Method -eq 'GET' -and $Uri -like '*/users/nora.diaz*' } -MockWith { $global:RTW.User }
        Mock Invoke-MgGraphRequest -ParameterFilter { $Method -eq 'POST' } -MockWith { $global:RTW.Posts.Add(@{ Uri = $Uri; Body = $Body }); @{ temporaryAccessPass = 'TAP-SECRET-VALUE-123' } }
        Mock Invoke-RestMethod -ParameterFilter { $Method -eq 'Get' } -MockWith { [pscustomobject]@{ result = @($global:RTW.Incident) } }
        Mock Invoke-RestMethod -ParameterFilter { $Method -eq 'Patch' } -MockWith { $global:RTW.Patches.Add(@{ Uri = $Uri; Body = $Body }) }
    }
}

Describe 'Invoke-RecoveryTap: the procedure' {
    It 'issues ONE one-time TAP of 60 minutes after a verified V2 incident and an active recovery role' {
        Set-World
        $r = & $Tool @ToolArgs
        $global:RTW.Posts.Count | Should -Be 1
        $global:RTW.Posts[0].Uri | Should -BeLike '*/users/33333333-3333-3333-3333-333333333333/authentication/temporaryAccessPassMethods'
        ($global:RTW.Posts[0].Body | ConvertFrom-Json).isUsableOnce | Should -BeTrue
        ($global:RTW.Posts[0].Body | ConvertFrom-Json).lifetimeInMinutes | Should -Be 60
        $r.TemporaryAccessPass | Should -Be 'TAP-SECRET-VALUE-123'
    }

    It 'writes a work note and the tap_issued state, and the TAP value is NOT in them' {
        Set-World
        $null = & $Tool @ToolArgs
        $global:RTW.Patches.Count | Should -Be 1
        $global:RTW.Patches[0].Uri | Should -BeLike '*/api/now/table/incident/abc123'
        $global:RTW.Patches[0].Body | Should -Not -Match 'TAP-SECRET-VALUE-123'
        ($global:RTW.Patches[0].Body | ConvertFrom-Json).u_recovery_state | Should -Be 'tap_issued'
    }

    It 'with -WhatIf changes nothing' {
        Set-World
        $null = & $Tool @ToolArgs -WhatIf
        $global:RTW.Posts.Count | Should -Be 0
        $global:RTW.Patches.Count | Should -Be 0
    }

    It 'refuses a lifetime above 60 minutes at the parameter (the tenant allows 480 for joiners)' {
        Set-World
        { & $Tool @ToolArgs -LifetimeMinutes 480 } | Should -Throw
        $global:RTW.Posts.Count | Should -Be 0
    }
}

Describe 'Invoke-RecoveryTap: WRONG CASES refuse before any TAP' {
    It '<name>' -ForEach @(
        @{ name = 'no active PIM-Helpdesk-Recovery activation'; world = @{ Activations = @() }; why = 'no ACTIVE' }
        @{ name = 'an eligible but not activated schedule'; world = @{ Activations = @(@{ accessId = 'member'; assignmentType = 'assigned' }) }; why = 'no ACTIVE' }
        @{ name = 'incident not verified'; world = @{ Incident = @{ u_recovery_state = 'requested' } }; why = "not 'verified'" }
        @{ name = 'incident at V3'; world = @{ Incident = @{ u_recovery_level = 'V3' } }; why = 'V2 or V2-C only' }
        @{ name = 'incident names another account'; world = @{ Incident = @{ u_target_upn = 'helen.carter@contosohealthlab.com' } }; why = 'another account' }
        @{ name = 'incident assigned to another analyst'; world = @{ Incident = @{ 'assigned_to.user_name' = 'someone@contosohealthlab.com' } }; why = 'another analyst' }
        @{ name = 'TAP to be read out to the caller'; world = @{ Incident = @{ u_tap_delivery = 'caller' } }; why = 'delivery' }
        @{ name = 'a guest'; world = @{ User = @{ userType = 'Guest' } }; why = 'Guests' }
        @{ name = 'a disabled account'; world = @{ User = @{ accountEnabled = $false } }; why = 'disabled' }
        @{ name = 'an admin role holder'; world = @{ MemberOf = @(@{ '@odata.type' = '#microsoft.graph.directoryRole'; displayName = 'User Administrator' }) }; why = 'V3' }
        @{ name = 'a member of a role-assignable group'; world = @{ MemberOf = @(@{ '@odata.type' = '#microsoft.graph.group'; displayName = 'PIM-Tier1-Helpdesk'; isAssignableToRole = $true }) }; why = 'V3' }
    ) {
        $w = $world
        Set-World @w
        { & $Tool @ToolArgs } | Should -Throw -ExpectedMessage "*$why*"
        $global:RTW.Posts.Count | Should -Be 0
        $global:RTW.Patches.Count | Should -Be 0
    }

    It 'refuses break-glass by name before any Graph read of the user' {
        Set-World
        $a = $ToolArgs.Clone(); $a.TargetUserPrincipalName = 'bg-admin-01@contosohealthlab.com'
        Set-World -Incident @{ u_target_upn = 'bg-admin-01@contosohealthlab.com' }
        { & $Tool @a } | Should -Throw -ExpectedMessage '*Break-glass*'
        $global:RTW.Posts.Count | Should -Be 0
    }
}

AfterAll { Remove-Variable -Name RTW -Scope Global -ErrorAction SilentlyContinue }

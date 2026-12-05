<#
    Offline tests for lab/tenant-tests (chapter 35). No tenant, no Graph.
        Invoke-Pester ./lab/tenant-tests/tests -Output Detailed   (Pester 5.7.1)

    1. Each check, on the good fixture: passes.
    2. The DELIBERATE DRIFT fixture: CT.01, CT.02 and CT.04 fail with the
       finding that names the change; CT.03 still passes.
    3. The live test file (contoso/Contoso.Tenant.Tests.ps1) run as CI runs
       it: 4 of 4 pass on the good fixture, 3 of 4 FAIL on the drift.
    4. Get-ContosoTenantState against mocked Graph: only GET calls, paging
       followed, a missing break-glass group is an error (not "0 findings").
    5. The Maester side: the workflow's test ids and settings.
#>

BeforeAll {
    $root = Join-Path $PSScriptRoot '..'
    Import-Module (Join-Path $root 'ContosoTenant.psm1') -Force
    $good = Get-ContosoTenantState -FixturePath (Join-Path $root 'fixtures' 'tenant-good.json')
    $drift = Get-ContosoTenantState -FixturePath (Join-Path $root 'fixtures' 'tenant-drift.json')
}

Describe 'the good tenant passes every check' {
    It '<Id> passes' -ForEach @(
        @{ Id = 'CT.01' }, @{ Id = 'CT.02' }, @{ Id = 'CT.03' }, @{ Id = 'CT.04' }
    ) {
        $r = Invoke-ContosoTenantChecks -State $good | Where-Object Id -EQ $Id
        $r.Passed | Should -BeTrue -Because ($r.Findings -join '; ')
    }
    It 'a PIM activation of Global Administrator is not a standing assignment' {
        (Test-ContosoNoStandingGlobalAdmin -State $good).Passed | Should -BeTrue
    }
}

Describe 'the deliberate drift is caught' {
    It 'CT.01 names CA001 as the policy that lost the break-glass exclusion' {
        $r = Test-ContosoBreakGlassExcluded -State $drift
        $r.Passed | Should -BeFalse
        $r.Findings | Should -HaveCount 1
        $r.Findings[0] | Should -Match '^CA001 - '
    }
    It 'CT.02 names the new permanent Global Administrator' {
        $r = Test-ContosoNoStandingGlobalAdmin -State $drift
        $r.Passed | Should -BeFalse
        $r.Findings[0] | Should -Match 'a7777777-7777-7777-7777-777777777777'
    }
    It 'CT.04 names the hand-made policy' {
        $r = Test-ContosoPolicyNames -State $drift
        $r.Passed | Should -BeFalse
        $r.Findings[0] | Should -Match 'Block legacy auth \(test\)'
    }
    It 'CT.03 still passes: the drift did not touch MFA' {
        (Test-ContosoMfaNeverNeither -State $drift).Passed | Should -BeTrue
    }
    It 'CT.03 fails when security defaults are on, and when nothing enforces MFA' {
        $s = Get-ContosoTenantState -FixturePath (Join-Path $root 'fixtures' 'tenant-good.json')
        $s.securityDefaultsEnabled = $true
        foreach ($p in $s.conditionalAccessPolicies) { $p.state = 'enabledForReportingButNotEnforced' }
        (Test-ContosoMfaNeverNeither -State $s).Findings | Should -HaveCount 2
    }
}

Describe 'the live test file, run as CI runs it' {
    It 'passes 4 of 4 on the good fixture' {
        $env:CONTOSO_TENANT_FIXTURE = Join-Path $root 'fixtures' 'tenant-good.json'
        $c = New-PesterConfiguration
        $c.Run.Path = Join-Path $root 'contoso' 'Contoso.Tenant.Tests.ps1'
        $c.Run.PassThru = $true
        $c.Output.Verbosity = 'None'
        $res = Invoke-Pester -Configuration $c
        $res.PassedCount | Should -Be 4
        $res.FailedCount | Should -Be 0
    }
    It 'FAILS 3 of 4 on the drift fixture' {
        $env:CONTOSO_TENANT_FIXTURE = Join-Path $root 'fixtures' 'tenant-drift.json'
        $c = New-PesterConfiguration
        $c.Run.Path = Join-Path $root 'contoso' 'Contoso.Tenant.Tests.ps1'
        $c.Run.PassThru = $true
        $c.Output.Verbosity = 'None'
        $res = Invoke-Pester -Configuration $c
        $res.FailedCount | Should -Be 3
        $res.PassedCount | Should -Be 1
    }
    AfterAll { Remove-Item Env:\CONTOSO_TENANT_FIXTURE -ErrorAction SilentlyContinue }
}

Describe 'Get-ContosoTenantState against mocked Graph' {
    BeforeAll {
        if (-not (Get-Command Invoke-MgGraphRequest -ErrorAction SilentlyContinue)) {
            function global:Invoke-MgGraphRequest { param($Method, $Uri, $OutputType, $Body) }
        }
    }
    It 'uses GET only, follows paging and reduces the policies' {
        Mock -ModuleName ContosoTenant Invoke-MgGraphRequest {
            if ($Method -ne 'GET') { throw "write call: $Method $Uri" }
            switch -Regex ($Uri) {
                'conditionalAccess/policies\?page2' { return @{ value = @(@{ id = 'p2'; displayName = 'CA002 - x'; state = 'enabled'; conditions = @{ users = @{ excludeGroups = @('bg') } }; grantControls = @{ builtInControls = @('mfa') } }) } }
                'conditionalAccess/policies' { return @{ value = @(@{ id = 'p1'; displayName = 'CA001 - y'; state = 'enabled'; conditions = @{ users = @{ excludeGroups = @('bg') } }; grantControls = $null }); '@odata.nextLink' = 'https://graph.microsoft.com/v1.0/identity/conditionalAccess/policies?page2' } }
                'identitySecurityDefaultsEnforcementPolicy' { return @{ isEnabled = $false } }
                'groups/bg/members' { return @{ value = @(@{ id = 'u1' }) } }
                'groups\?' { return @{ value = @(@{ id = 'bg' }) } }
                'roleAssignmentScheduleInstances' { return @{ value = @(@{ principalId = 'u1'; assignmentType = 'Assigned'; endDateTime = $null }) } }
                default { throw "unexpected $Uri" }
            }
        }
        $s = Get-ContosoTenantState
        $s.conditionalAccessPolicies | Should -HaveCount 2
        $s.breakGlassGroupId | Should -Be 'bg'
        (Invoke-ContosoTenantChecks -State $s | Where-Object { -not $_.Passed }) | Should -BeNullOrEmpty
        Should -Invoke -ModuleName ContosoTenant Invoke-MgGraphRequest -ParameterFilter { $Method -ne 'GET' } -Times 0 -Exactly
    }
    It 'a missing break-glass group is an error, not a clean result' {
        Mock -ModuleName ContosoTenant Invoke-MgGraphRequest {
            if ($Uri -match 'groups\?') { return @{ value = @() } }
            if ($Uri -match 'conditionalAccess') { return @{ value = @() } }
            return @{ isEnabled = $false; value = @() }
        }
        { Get-ContosoTenantState } | Should -Throw '*exactly one group*'
    }
}

Describe 'the Maester side of the workflow' {
    BeforeAll {
        $wf = Get-Content -Raw (Join-Path $root '..' '..' '.github' 'workflows' 'tenant-tests.yml')
    }
    It 'runs the six chosen Maester tests and not MT.1021 (security defaults ON, the opposite of the lab)' {
        $line = ($wf -split "`n" | Where-Object { $_ -match '^\s*-TestId ' }) -join ' '
        $line | Should -Not -BeNullOrEmpty
        $ids = [regex]::Matches($line, "'(MT\.\d{4})'") | ForEach-Object { $_.Groups[1].Value }
        $ids | Should -Be @('MT.1005', 'MT.1006', 'MT.1008', 'MT.1009', 'MT.1032', 'MT.1034')
        $ids | Should -Not -Contain 'MT.1021'
    }
    It 'Maester 3.0.0 knows each of those ids (catalog read offline, when the module is installed)' {
        $mod = Get-Module -ListAvailable Maester | Where-Object Version -EQ '3.0.0' | Select-Object -First 1
        if (-not $mod) { Set-ItResult -Skipped -Because 'Maester 3.0.0 is not installed here'; return }
        $catalog = Get-Content -Raw (Join-Path $mod.ModuleBase 'Maester.TestCatalog.json')
        foreach ($id in 'MT.1005', 'MT.1006', 'MT.1008', 'MT.1009', 'MT.1032', 'MT.1034') { $catalog | Should -Match ('"Id": "' + [regex]::Escape($id) + '"') }
    }
    It 'pins Maester and Pester, and holds no secret' {
        $wf | Should -Match "Maester -RequiredVersion 3\.0\.0"
        $wf | Should -Match "Pester -RequiredVersion 5\.7\.1"
        $wf | Should -Not -Match 'secrets\.'
        $wf | Should -Match 'id-token: write'
    }
}

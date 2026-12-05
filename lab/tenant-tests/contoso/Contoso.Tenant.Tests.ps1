<#
    The lab's own tenant tests (chapter 35). Pester 5.
    Live: the caller has run Connect-MgGraph (tenant-tests.yml does, as the
    PLAN app). Offline: set CONTOSO_TENANT_FIXTURE to a fixture file.
#>

BeforeDiscovery {
    $script:checks = @('CT.01', 'CT.02', 'CT.03', 'CT.04')
}

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..' 'ContosoTenant.psm1') -Force
    $state = Get-ContosoTenantState -FixturePath $env:CONTOSO_TENANT_FIXTURE
    $script:results = @{}
    foreach ($r in Invoke-ContosoTenantChecks -State $state) { $script:results[$r.Id] = $r }
}

Describe 'Contoso tenant intent' -Tag 'Contoso' {
    It '<_>' -ForEach $checks {
        $r = $script:results[$_]
        $r | Should -Not -BeNullOrEmpty
        $because = "$($r.Title): " + ($r.Findings -join '; ')
        $r.Passed | Should -BeTrue -Because $because
    }
}

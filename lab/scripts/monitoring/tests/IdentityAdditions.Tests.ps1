<#
    IdentityAdditions.Tests.ps1 - offline tests for the four alarm rules of the
    identity additions (ADR 0040, 0042, 0043, 0044):
        lab/kql/agent-graph-call-outside-scope.kql
        lab/kql/helpdesk-method-reset-outside-procedure.kql
        lab/kql/guest-invited-outside-access-package.kql
        lab/kql/api-token-unexpected-client.kql

    Each rule's OWN row-level pipeline runs through KqlLite.ps1 (the same
    small interpreter Itdr.Tests.ps1 uses) over the rows in
    fixtures/identity-additions-cases.json: a positive row must come through
    with the expected columns, a negative row must be dropped by the named
    step. A deliberately wrong row per rule (an over-permitted agent, a TAP
    with no activation, a hand-made guest, a client secret) must ALERT.
    No Kusto engine, no workspace, no tenant: passing proves the logic on
    these rows, not that Sentinel accepts the rule (that is a tenant step).

    Run:  Invoke-Pester ./lab/scripts/monitoring/tests/IdentityAdditions.Tests.ps1
#>

BeforeDiscovery {
    $script:LabRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..' '..')).Path
    $fx = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'fixtures' 'identity-additions-cases.json') | ConvertFrom-Json
    $script:Cases = @($fx.cases)
    $script:Rules = @($fx.cases | ForEach-Object { $_.rule })
}

BeforeAll {
    $LabRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..' '..')).Path
    . (Join-Path $PSScriptRoot 'KqlLite.ps1')
    $Schemas = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'fixtures' 'table-schemas.json') | ConvertFrom-Json -AsHashtable
    $extra = (Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'fixtures' 'identity-additions-cases.json') | ConvertFrom-Json -AsHashtable).schemas
    foreach ($k in $extra.Keys) { $Schemas[$k] = $extra[$k] }

    function Merge-FixtureMap {
        param($CaseLevel, $RowLevel)
        $m = @{}
        foreach ($o in @($CaseLevel, $RowLevel)) {
            if ($null -eq $o) { continue }
            foreach ($p in $o.PSObject.Properties) { $m[$p.Name] = $p.Value }
        }
        return $m
    }
}

Describe 'Identity-additions rule <_>: structure' -ForEach $Rules {
    BeforeAll {
        $kqlText = Get-Content -Raw -LiteralPath (Join-Path $LabRoot 'kql' "$_.kql")
    }
    It 'carries the header sections reviewers rely on' {
        foreach ($s in 'WHAT IT CATCHES', 'TABLE / SOURCE', 'LICENSE', 'MITRE ATT&CK', 'FALSE-POSITIVE NOTES', 'AUTOMATED RESPONSE', 'SUGGESTED SENTINEL RULE') {
            $kqlText | Should -Match ([regex]::Escape($s))
        }
        $kqlText | Should -Match 'T1[0-9]{3}'
    }
    It 'computes the Severity column and renders its lists from Terraform (committed empty)' {
        $kqlText | Should -Match '\|\s*extend\s+Severity\s*='
        $kqlText | Should -Match 'dynamic\(\[\]\); // @@[A-Z_]+@@'
    }
}

Describe 'Identity-additions rows: <_.rule>' -ForEach $Cases {
    BeforeAll {
        $case = $_
        $program = Get-KqlProgram -Path (Join-Path $LabRoot 'kql' "$($case.rule).kql")
    }

    It 'has at least one positive row and one dropped negative row' {
        @($case.rows | Where-Object { $null -ne $_.expect }).Count | Should -BeGreaterThan 0
        @($case.rows | Where-Object { $null -eq $_.expect -and $_.droppedBy }).Count | Should -BeGreaterThan 0
    }

    It 'row - <_.label>' -ForEach @($_.rows) {
        $fx = $_
        $res = Invoke-KqlFixtureQuery -Program $program -Row $fx.row -Table $case.table -Schema $Schemas[$case.table] `
            -Lets (Merge-FixtureMap $case.lets $fx.lets) -JoinRows (Merge-FixtureMap $case.joinRows $fx.joinRows)
        if ($null -eq $fx.expect) {
            @($res.Rows).Count | Should -Be 0 -Because 'a negative row must be dropped'
            $res.DroppedBy | Should -Not -BeNullOrEmpty
            $res.DroppedBy.Contains($fx.droppedBy) | Should -BeTrue -Because "dropped by '$($res.DroppedBy)', expected the step containing '$($fx.droppedBy)'"
        }
        else {
            @($res.Rows).Count | Should -Be 1 -Because "a positive row must come through (dropped by: $($res.DroppedBy))"
            $out = $res.Rows[0]
            foreach ($p in $fx.expect.PSObject.Properties) {
                $out.ContainsKey($p.Name) | Should -BeTrue -Because "column $($p.Name) (stopped at: $($res.StoppedAt))"
                (ConvertTo-Json -InputObject $out[$p.Name] -Compress -Depth 10) |
                    Should -Be (ConvertTo-Json -InputObject $p.Value -Compress -Depth 10) -Because "column $($p.Name)"
            }
        }
    }
}

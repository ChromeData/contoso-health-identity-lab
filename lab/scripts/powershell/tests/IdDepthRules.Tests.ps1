#Requires -Modules @{ ModuleName = 'Pester'; RequiredVersion = '5.7.1' }
<#
    The row-level backlog rules (identity depth, ADR 0071 and 0072) run offline
    on KqlLite (lab/scripts/monitoring/tests/KqlLite.ps1) against the SAME case
    files the Kusto-emulator harness uses (lab/monitoring/kusto-harness/cases).

      linux-local-account-signin  (Syslog)
      cba-trust-changed           (AuditLogs)

    Column types come from the harness's schemas.json (Learn's lists). Every
    case in each file runs: a positive must come through with its expected
    columns, a negative must be dropped. KqlLite is a partial interpreter;
    passing proves the row logic, not that a workspace accepts the query
    (that is the emulator run and the tenant run, both operator steps).

    The two aggregate rules (entra-hard-delete, app-consent-new-app-by-user)
    use summarize / join kind=inner / union, which KqlLite does not run; their
    cases are checked for shape by `harness.py check` and run only on the
    emulator.
#>

BeforeDiscovery {
    $script:HarnessRoot = Join-Path $PSScriptRoot '..' '..' '..' 'monitoring' 'kusto-harness'
    $script:RuleCases = foreach ($rule in 'linux-local-account-signin', 'cba-trust-changed') {
        $file = Get-Content -Raw -LiteralPath (Join-Path $script:HarnessRoot 'cases' "$rule.json") | ConvertFrom-Json -AsHashtable
        foreach ($c in $file.cases) {
            @{ Rule = $rule; Id = $c.id; Case = $c; Defaults = $file.defaults }
        }
    }
}

BeforeAll {
    $LabRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..' '..')).Path
    . (Join-Path $LabRoot 'scripts' 'monitoring' 'tests' 'KqlLite.ps1')
    $schemaFile = Get-Content -Raw -LiteralPath (Join-Path $LabRoot 'monitoring' 'kusto-harness' 'schemas.json') | ConvertFrom-Json -AsHashtable
    $script:Schemas = @{}
    foreach ($t in $schemaFile.tables.Keys) { $script:Schemas[$t] = $schemaFile.tables[$t].learnColumns }
    $script:Programs = @{}
    foreach ($rule in 'linux-local-account-signin', 'cba-trust-changed') {
        $script:Programs[$rule] = Get-KqlProgram -Path (Join-Path $LabRoot 'kql' "$rule.kql")
    }
}

Describe 'Backlog rule <Rule>: case <Id>' -ForEach $script:RuleCases {
    It 'gives the expected verdict on KqlLite' {
        $tableName = @($Case.tables.Keys)[0]
        $results = foreach ($r in $Case.tables[$tableName]) {
            $row = @{}
            if ($Defaults -and $Defaults.ContainsKey($tableName)) { foreach ($k in $Defaults[$tableName].Keys) { $row[$k] = $Defaults[$tableName][$k] } }
            foreach ($k in $r.Keys) { $row[$k] = $r[$k] }
            $res = Invoke-KqlFixtureQuery -Program $script:Programs[$Rule] -Row $row -Table $tableName -Schema $script:Schemas[$tableName]
            @($res.Rows)
        }
        $results = @($results | Where-Object { $null -ne $_ })
        if ($Case.kind -eq 'negative') {
            $results.Count | Should -Be 0 -Because $Case.label
        }
        else {
            $results.Count | Should -Be $(if ($Case.ContainsKey('expectRows')) { $Case.expectRows } else { $results.Count }) -Because $Case.label
            $results.Count | Should -BeGreaterThan 0
            $out = $results[0]
            foreach ($k in $Case.expect[0].Keys) {
                $out.ContainsKey($k) | Should -BeTrue -Because "column $k"
                ([string]$out[$k]) | Should -Be ([string]$Case.expect[0][$k]) -Because "column $k ($($Case.label))"
            }
        }
    }
}

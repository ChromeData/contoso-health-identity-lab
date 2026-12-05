# Pester 5 tests for ../../dc/02-Configure-Domain.ps1 -SkipVaultAccounts
# (2026-12-05 review: svc-vault-rotator is a Tier-0 account that nothing
# rotates since the Vault stand-in was retired, ADR 0036). No DC: the script
# is read as an AST. What is held:
#   * -SkipVaultAccounts is an optional switch (the old call still works);
#   * every Vault account and the AdminSDHolder delegation sit in the else
#     branch of `if ($SkipVaultAccounts)`, so the switch skips all of them;
#   * the skip branch creates nothing;
#   * -VaultAccounts skip (a string, for run-command) sets the switch;
#   * -VaultAccounts tier0-only makes the two Tier-0 accounts and the vault's
#     reconcile account (Reset Password on AdminSDHolder), never svc-backup.

BeforeAll {
    $path = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..' '..' 'dc' '02-Configure-Domain.ps1'))
    $errs = $null
    $script:Ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$null, [ref]$errs)
    $script:Errs = $errs
    $script:If = $script:Ast.FindAll({ param($a)
            $a -is [System.Management.Automation.Language.IfStatementAst] -and
            $a.Clauses.Count -ge 1 -and $a.Clauses[0].Item1.Extent.Text -eq '$SkipVaultAccounts' }, $true) | Select-Object -First 1
}

Describe '02-Configure-Domain.ps1 -SkipVaultAccounts' {
    It 'parses without errors' {
        $script:Errs | Should -BeNullOrEmpty
    }
    It 'has an optional switch parameter SkipVaultAccounts' {
        $p = $script:Ast.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq 'SkipVaultAccounts' }
        $p | Should -Not -BeNullOrEmpty
        $p.StaticType.Name | Should -Be 'SwitchParameter'
    }
    It 'has a string parameter VaultAccounts (create, skip or tier0-only) for run-command' {
        $p = $script:Ast.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq 'VaultAccounts' }
        $p | Should -Not -BeNullOrEmpty
        $p.StaticType.Name | Should -Be 'String'
        $p.DefaultValue.Extent.Text | Should -Be "'create'"
        $set = $p.Attributes | Where-Object { $_.TypeName.Name -eq 'ValidateSet' }
        @($set.PositionalArguments.Value) | Should -Be @('create', 'skip', 'tier0-only')
    }
    It 'tier0-only makes the two Tier-0 accounts in its own block, after the skip' {
        $block = $script:Ast.FindAll({ param($a)
                $a -is [System.Management.Automation.Language.IfStatementAst] -and
                $a.Clauses[0].Item1.Extent.Text -eq "`$VaultAccounts -eq 'tier0-only'" }, $true) | Select-Object -First 1
        $block | Should -Not -BeNullOrEmpty
        $block.Extent.StartOffset | Should -BeGreaterThan $script:If.Extent.EndOffset
        $text = $block.Extent.Text
        $text | Should -Match ([regex]::Escape("@('tier0-admin-01', 'tier0-admin-02')"))
        $text | Should -Match 'Domain Admins'
        $text | Should -Not -Match 'svc-backup'
    }
    It 'tier0-only makes the reconcile account the vault needs, with Reset Password on AdminSDHolder only' {
        # 2026-12-05 review 2, finding 4: without a reconcile account the
        # Delinea vault cannot reset the two Tier-0 accounts (their passwords
        # are stored nowhere).
        $block = $script:Ast.FindAll({ param($a)
                $a -is [System.Management.Automation.Language.IfStatementAst] -and
                $a.Clauses[0].Item1.Extent.Text -eq "`$VaultAccounts -eq 'tier0-only'" }, $true) | Select-Object -First 1
        $text = $block.Extent.Text
        $text | Should -Match ([regex]::Escape("Confirm-User 'svc-vault-rotator' `$svcOu"))
        $text | Should -Match ([regex]::Escape("Set-KeyVaultSecret -Vault `$KeyVaultName -Name 'svc-vault-rotator'"))
        $text | Should -Match ([regex]::Escape('CN=AdminSDHolder,CN=System,$base'))
        $text | Should -Match ([regex]::Escape('Reset Password'))
        $text | Should -Match 'runProtectAdminGroupsTask'
        # No delegation on the ServiceAccounts OU in this mode.
        $text | Should -Not -Match ([regex]::Escape('dsacls $svcOu'))
    }
    It 'tier0-only also sets the skip, so the Vault-era service accounts are not made' {
        $script:Ast.Extent.Text | Should -Match ([regex]::Escape("if (`$VaultAccounts -in 'skip', 'tier0-only') { `$SkipVaultAccounts = [switch]`$true }"))
    }
    It 'turns -VaultAccounts skip into the switch before section 6' {
        $text = $script:Ast.Extent.Text
        $set = $text.IndexOf("if (`$VaultAccounts -in 'skip', 'tier0-only') { `$SkipVaultAccounts = [switch]`$true }")
        $set | Should -BeGreaterThan 0
        $set | Should -BeLessThan $script:If.Extent.StartOffset
    }
    It 'has one if ($SkipVaultAccounts) with an else branch' {
        $script:If | Should -Not -BeNullOrEmpty
        $script:If.ElseClause | Should -Not -BeNullOrEmpty
    }
    It 'creates nothing in the skip branch' {
        $skip = $script:If.Clauses[0].Item2.Extent.Text
        $skip | Should -Not -Match 'Confirm-User|dsacls|Add-ADGroupMember|Set-KeyVaultSecret'
    }
    It 'keeps <what> inside the else branch only' -ForEach @(
        @{ what = "Confirm-User 'svc-vault-rotator'" },
        @{ what = "Confirm-User 'svc-backup'" },
        @{ what = "'tier0-admin-01', 'tier0-admin-02'" },
        @{ what = 'CN=AdminSDHolder' },
        @{ what = 'runProtectAdminGroupsTask' }
    ) {
        $else = $script:If.ElseClause.Extent.Text
        $else | Should -Match ([regex]::Escape($what))
        # Outside the old branch only the tier0-only block (chapter 31) may make the two Tier-0 accounts.
        $tier0Only = $script:Ast.FindAll({ param($a)
                $a -is [System.Management.Automation.Language.IfStatementAst] -and
                $a.Clauses[0].Item1.Extent.Text -eq "`$VaultAccounts -eq 'tier0-only'" }, $true) | Select-Object -First 1
        $outside = $script:Ast.Extent.Text.Replace($script:If.Extent.Text, '').Replace($tier0Only.Extent.Text, '')
        $outside | Should -Not -Match ([regex]::Escape($what))
    }
}

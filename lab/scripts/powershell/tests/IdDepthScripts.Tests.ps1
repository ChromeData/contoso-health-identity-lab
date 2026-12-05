#Requires -Modules @{ ModuleName = 'Pester'; RequiredVersion = '5.7.1' }
# Pester 5 tests for the identity-depth backlog scripts (demo/walkdown/backlog,
# INDEX-iddepth.md). Pure functions are pulled out of each script's syntax
# tree (Get-ScriptFunctionBlock), so no tenant, no Graph, no AD is touched.
# Each script's own constants are set here and pinned against the script
# text, so a change on one side fails the test.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:LabRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..' '..')).Path

    function Get-ScriptText { param([string]$Rel) Get-Content -Raw -LiteralPath (Get-LabScriptPath $Rel) }
}

Describe 'D01 Set-PatientPortalSignUp' {
    BeforeAll {
        $script:Path = Get-LabScriptPath 'external-id/Set-PatientPortalSignUp.ps1'
        . (Get-ScriptFunctionBlock -Path $script:Path -Name 'Get-DesiredAttribute', 'Get-DesiredFlow', 'Test-FlowProvidersMatch', 'Get-DesiredBranding')
        $FlowName = 'Patient portal - sign up and sign in'
        $AttributeName = 'PreferredClinic'
        $IdentityProviderId = 'EmailOtpSignup-OAUTH'
        $script:Text = Get-ScriptText 'external-id/Set-PatientPortalSignUp.ps1'
    }

    It 'pins the constants the tests use' {
        $script:Text | Should -Match ([regex]::Escape("`$IdentityProviderId = '$IdentityProviderId'"))
        $script:Text | Should -Match ([regex]::Escape("`$AttributeName = '$AttributeName'"))
    }

    It 'builds a self-service sign-up flow with email OTP only, linked to the portal app' {
        $f = Get-DesiredFlow -AttributeId 'extension_abc_PreferredClinic' -AppId '44444444-4444-4444-4444-444444444444'
        $f.'@odata.type' | Should -Be '#microsoft.graph.externalUsersSelfServiceSignUpEventsFlow'
        @($f.onAuthenticationMethodLoadStart.identityProviders.id) | Should -Be @('EmailOtpSignup-OAUTH')
        $f.onInteractiveAuthFlowStart.isSignUpAllowed | Should -BeTrue
        $f.conditions.applications.includeApplications[0].appId | Should -Be '44444444-4444-4444-4444-444444444444'
    }

    It 'collects the custom attribute as a required, written input' {
        $f = Get-DesiredFlow -AttributeId 'extension_abc_PreferredClinic' -AppId '44444444-4444-4444-4444-444444444444'
        $in = @($f.onAttributeCollection.attributeCollectionPage.views[0].inputs | Where-Object { $_.attribute -eq 'extension_abc_PreferredClinic' })
        $in.Count | Should -Be 1
        $in[0].required | Should -BeTrue
        $in[0].writeToDirectory | Should -BeTrue
        @($f.onAttributeCollection.attributes | Where-Object { $_.id -eq 'extension_abc_PreferredClinic' }).userFlowAttributeType | Should -Be 'custom'
    }

    It 'refuses to treat a flow with a password provider as ours' {
        Test-FlowProvidersMatch -ExistingFlow @{ onAuthenticationMethodLoadStart = @{ identityProviders = @(@{ id = 'EmailOtpSignup-OAUTH' }) } } | Should -BeTrue
        Test-FlowProvidersMatch -ExistingFlow @{ onAuthenticationMethodLoadStart = @{ identityProviders = @(@{ id = 'EmailPassword-OAUTH' }) } } | Should -BeFalse
        Test-FlowProvidersMatch -ExistingFlow @{ onAuthenticationMethodLoadStart = @{ identityProviders = @(@{ id = 'EmailOtpSignup-OAUTH' }, @{ id = 'Google-OAUTH' }) } } | Should -BeFalse
    }

    It 'previews offline without Graph' {
        $out = & $script:Path -OfflinePreview 6>$null
        ($out -join "`n") | Should -Match 'externalUsersSelfServiceSignUpEventsFlow'
    }
}

Describe 'D02 Set-CertificateBasedAuth' {
    BeforeAll {
        $script:Path = Get-LabScriptPath 'cba/Set-CertificateBasedAuth.ps1'
        . (Get-ScriptFunctionBlock -Path $script:Path -Name 'Test-CrlUrl', 'Get-DesiredMethodConfiguration', 'Test-AllUserTarget', 'Test-LabCaCertificate')
        $CaCommonName = 'Contoso Health Lab Root CA'
        (Get-ScriptText 'cba/Set-CertificateBasedAuth.ps1') | Should -Match ([regex]::Escape("`$CaCommonName = '$CaCommonName'"))
    }

    It 'accepts only an http(s) URL that ends in .crl' {
        Test-CrlUrl -Url 'http://stcrlidlab1a2b.blob.core.windows.net/crl/Contoso%20Health%20Lab%20Root%20CA.crl' | Should -BeTrue
        Test-CrlUrl -Url 'ldap:///CN=Contoso Health Lab Root CA,CN=CDP' | Should -BeFalse
        Test-CrlUrl -Url 'http://stcrl.blob.core.windows.net/crl/' | Should -BeFalse
        Test-CrlUrl -Url '' | Should -BeFalse
    }

    It 'targets the pilot group only, with the lab CA as the multifactor rule' {
        $m = Get-DesiredMethodConfiguration -GroupId '77777777-7777-7777-7777-777777777777' -IssuerSubject 'CN=Contoso Health Lab Root CA'
        $m.state | Should -Be 'enabled'
        @($m.includeTargets).Count | Should -Be 1
        $m.includeTargets[0].id | Should -Be '77777777-7777-7777-7777-777777777777'
        $m.authenticationModeConfiguration.x509CertificateAuthenticationDefaultMode | Should -Be 'x509CertificateSingleFactor'
        $m.authenticationModeConfiguration.rules[0].x509CertificateAuthenticationMode | Should -Be 'x509CertificateMultiFactor'
        $m.authenticationModeConfiguration.rules[0].identifier | Should -Be 'CN=Contoso Health Lab Root CA'
    }

    It 'detects an all-users target (the refusal case)' {
        Test-AllUserTarget -Configuration @{ includeTargets = @(@{ id = 'all_users' }) } | Should -BeTrue
        Test-AllUserTarget -Configuration @{ includeTargets = @(@{ id = '77777777-7777-7777-7777-777777777777' }) } | Should -BeFalse
    }

    It 'trusts only a CA certificate named Contoso Health Lab Root CA' {
        $rsa = [System.Security.Cryptography.RSA]::Create(2048)
        $mk = {
            param($cn, [bool]$isCa)
            $req = [System.Security.Cryptography.X509Certificates.CertificateRequest]::new("CN=$cn", $rsa, 'SHA256', [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
            $req.CertificateExtensions.Add([System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension]::new($isCa, $false, 0, $true))
            $req.CreateSelfSigned([datetimeoffset]::UtcNow.AddMinutes(-5), [datetimeoffset]::UtcNow.AddDays(1))
        }
        Test-LabCaCertificate -Certificate (& $mk 'Contoso Health Lab Root CA' $true) | Should -BeTrue
        Test-LabCaCertificate -Certificate (& $mk 'Contoso Health Lab Root CA' $false) | Should -BeFalse
        Test-LabCaCertificate -Certificate (& $mk 'Evil Root CA' $true) | Should -BeFalse
    }

    It 'refuses a bad CRL URL before it reads anything' {
        { & $script:Path -CaCertificatePath 'nope.cer' -CrlUrl 'ldap:///x' -PilotGroupId '77777777-7777-7777-7777-777777777777' 6>$null } | Should -Throw '*must be an http(s) URL ending in .crl*'
    }
}

Describe 'D06 Measure-CaeRevocation' {
    BeforeAll {
        $script:Path = Get-LabScriptPath 'tokens/Measure-CaeRevocation.ps1'
        . (Get-ScriptFunctionBlock -Path $script:Path -Name 'Test-TestAccount', 'Get-CaeVerdict')
        $BoundMinutes = 15
        (Get-ScriptText 'tokens/Measure-CaeRevocation.ps1') | Should -Match '\$BoundMinutes = 15'
    }

    It 'refuses admin and break-glass accounts' {
        Test-TestAccount -Upn 'cae-test-01@contosohealthlab.com' | Should -BeTrue
        Test-TestAccount -Upn 'adm-ava.lin@contosohealthlab.com' | Should -BeFalse
        Test-TestAccount -Upn 'bg-admin-01@contosohealthlab.onmicrosoft.com' | Should -BeFalse
        Test-TestAccount -Upn 't0-adm-01@contosohealthlab.com' | Should -BeFalse
    }

    It 'passes within 15 minutes, flags over the bound, and never invents a result' {
        $t0 = [datetime]'2027-01-10T10:00:00Z'
        (Get-CaeVerdict -DisabledAt $t0 -FirstRefusal $t0.AddMinutes(4)).Verdict | Should -Be 'PASS'
        (Get-CaeVerdict -DisabledAt $t0 -FirstRefusal $t0.AddMinutes(15)).Verdict | Should -Be 'PASS'
        (Get-CaeVerdict -DisabledAt $t0 -FirstRefusal $t0.AddMinutes(16)).Verdict | Should -Be 'OVER BOUND'
        (Get-CaeVerdict -DisabledAt $t0 -FirstRefusal $null).Verdict | Should -Be 'NO REFUSAL SEEN'
    }
}

Describe 'D07 Get-OAuthGrantReview' {
    BeforeAll {
        $script:Path = Get-LabScriptPath 'app-governance/Get-OAuthGrantReview.ps1'
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($script:Path, [ref]$null, [ref]$null)
        $assign = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$HighRiskPermissions' }, $true)
        $HighRiskPermissions = Invoke-Expression $assign.Right.Extent.Text
        . (Get-ScriptFunctionBlock -Path $script:Path -Name 'Get-GrantAction')
        $script:Now = [datetime]'2027-01-10T00:00:00Z'
    }

    It 'keeps the high-risk list in step with app-consent-granted.kql' {
        $kql = Get-Content -Raw -LiteralPath (Join-Path $script:LabRoot 'kql' 'app-consent-granted.kql')
        $block = [regex]::Match($kql, '(?s)let HighRiskPermissions = dynamic\(\[(.*?)\]\);').Groups[1].Value
        $fromKql = @([regex]::Matches($block, '"([^"]+)"') | ForEach-Object { $_.Groups[1].Value }) | Sort-Object
        ($HighRiskPermissions | Sort-Object) | Should -Be $fromKql
    }

    It 'revokes a high-risk grant from an unverified foreign app' {
        Get-GrantAction -Permissions 'Mail.Read' -VerifiedPublisher $false -ForeignTenant $true -TenantWide $false -LastSignIn $script:Now.AddDays(-1) -Now $script:Now | Should -Be 'Revoke'
    }

    It 'revokes a high-risk grant nobody used for 90 days, even from a verified publisher' {
        Get-GrantAction -Permissions 'Files.Read.All' -VerifiedPublisher $true -ForeignTenant $true -TenantWide $true -LastSignIn $script:Now.AddDays(-120) -Now $script:Now | Should -Be 'Revoke'
        Get-GrantAction -Permissions 'Files.Read.All' -VerifiedPublisher $true -ForeignTenant $true -TenantWide $true -LastSignIn $null -Now $script:Now | Should -Be 'Revoke'
    }

    It 'reviews a used high-risk grant from a verified publisher' {
        Get-GrantAction -Permissions 'Mail.Send' -VerifiedPublisher $true -ForeignTenant $true -TenantWide $true -LastSignIn $script:Now.AddDays(-3) -Now $script:Now | Should -Be 'Review'
    }

    It 'reviews tenant-wide consent to an unverified foreign app even with low scopes' {
        Get-GrantAction -Permissions 'User.Read', 'openid' -VerifiedPublisher $false -ForeignTenant $true -TenantWide $true -LastSignIn $script:Now.AddDays(-3) -Now $script:Now | Should -Be 'Review'
    }

    It 'keeps a low-risk one-user grant' {
        Get-GrantAction -Permissions 'User.Read' -VerifiedPublisher $false -ForeignTenant $true -TenantWide $false -LastSignIn $null -Now $script:Now | Should -Be 'Keep'
    }
}

Describe 'D08 Invoke-EntraRestoreDrill' {
    BeforeAll {
        . (Get-ScriptFunctionBlock -Path (Get-LabScriptPath 'dr/Invoke-EntraRestoreDrill.ps1') -Name 'Get-DrillName', 'Assert-DrillObject')
    }

    It 'names every drill object drill-KIND-STAMP' {
        Get-DrillName -Kind user -Stamp '20270110120000' | Should -Be 'drill-user-20270110120000'
        { Get-DrillName -Kind role -Stamp '1' } | Should -Throw
    }

    It 'refuses to touch anything that is not this run''s drill object' {
        { Assert-DrillObject -DisplayName 'drill-user-20270110120000' -Stamp '20270110120000' } | Should -Not -Throw
        { Assert-DrillObject -DisplayName 'drill-user-20270101000000' -Stamp '20270110120000' } | Should -Throw '*Refusing*'
        { Assert-DrillObject -DisplayName 'Ava Lin' -Stamp '20270110120000' } | Should -Throw '*Refusing*'
    }
}

Describe 'D04 Set-WhfbCloudTrustPolicy' {
    BeforeAll {
        $script:Path = Get-LabScriptPath 'whfb/Set-WhfbCloudTrustPolicy.ps1'
        . (Get-ScriptFunctionBlock -Path $script:Path -Name 'Get-DesiredProfile', 'Test-CertificateTrustSetting')
        $ProfileName = 'D04 - Windows Hello for Business, cloud Kerberos trust (pilot)'
    }

    It 'sets exactly the three documented PassportForWork settings for the tenant' {
        $p = Get-DesiredProfile -Tenant '11111111-1111-1111-1111-111111111111'
        @($p.omaSettings.omaUri) | Should -Be @(
            './Device/Vendor/MSFT/PassportForWork/11111111-1111-1111-1111-111111111111/Policies/UsePassportForWork',
            './Device/Vendor/MSFT/PassportForWork/11111111-1111-1111-1111-111111111111/Policies/UseCloudTrustForOnPremAuth',
            './Device/Vendor/MSFT/PassportForWork/11111111-1111-1111-1111-111111111111/Policies/RequireSecurityDevice')
        @($p.omaSettings.value | Where-Object { $_ -ne $true }).Count | Should -Be 0
    }

    It 'never sets certificate trust, and spots a profile that does' {
        Test-CertificateTrustSetting -ConfigProfile (Get-DesiredProfile -Tenant '11111111-1111-1111-1111-111111111111') | Should -BeFalse
        Test-CertificateTrustSetting -ConfigProfile @{ omaSettings = @(@{ omaUri = './Device/Vendor/MSFT/PassportForWork/x/Policies/UseCertificateForOnPremAuth'; value = $true }) } | Should -BeTrue
    }
}

Describe 'Backlog DC scripts are ASCII only (Windows PowerShell 5.1 reads them as ANSI)' {
    It '<_>' -ForEach @('cba/Set-CbaOnDc.ps1', 'dr/Invoke-AdRecycleBinDrill.ps1', 'whfb/Test-EntraKerberosServer.ps1', 'hardening/Invoke-SharpHound.ps1', 'hardening/Remove-StaleAttackPaths.ps1') {
        $bytes = [IO.File]::ReadAllBytes((Join-Path $script:LabRoot 'scripts' 'dc' $_))
        @($bytes | Where-Object { $_ -gt 127 }).Count | Should -Be 0
    }
}

Describe 'Backlog DC scripts are dry runs unless Apply=yes' {
    It '<_> defaults Apply to no' -ForEach @('cba/Set-CbaOnDc.ps1', 'dr/Invoke-AdRecycleBinDrill.ps1', 'hardening/Invoke-SharpHound.ps1', 'hardening/Remove-StaleAttackPaths.ps1') {
        $text = Get-Content -Raw -LiteralPath (Join-Path $script:LabRoot 'scripts' 'dc' $_)
        $text | Should -Match "\[string\]\`$Apply = 'no'"
    }

    It 'the SharpHound collector is pinned by SHA-256 and uses DCOnly' {
        $text = Get-Content -Raw -LiteralPath (Join-Path $script:LabRoot 'scripts' 'dc' 'hardening' 'Invoke-SharpHound.ps1')
        $text | Should -Match "\`$sha256 = '[0-9a-f]{64}'"
        $text | Should -Match '--collectionmethods DCOnly'
        $text | Should -Match 'Remove-MpPreference -ExclusionPath'
    }
}

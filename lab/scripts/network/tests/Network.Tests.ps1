# Pester 5 tests for the networking backlog's PowerShell (chapters N03, N07).
# Offline: no tenant, no AD, no VM. Each script is dot-sourced with dummy
# arguments; its guard returns before any change, and the pure functions are
# tested. Run (pwsh 7, Pester 5):
#   pwsh -NoProfile -Command "Invoke-Pester -Path lab/scripts/network/tests -Output Detailed"

BeforeAll {
    $dir = Split-Path -Parent $PSScriptRoot
    . (Join-Path $dir 'app-proxy/New-AppProxyApplication.ps1') -InternalUrl 'http://x/' -ExternalUrl 'https://x.msappproxy.net/' -KerberosSpn 'HTTP/x' -GroupObjectId 'g'
    . (Join-Path $dir 'app-proxy/10-Prepare-App01-OnDc.ps1') -DomainName 'corp.contosohealthlab.com'
    . (Join-Path $dir 'app-proxy/20-Install-App01.ps1') -OdjBlob 'x' -DcIp '10.42.2.4'
    . (Join-Path $dir 'certs/Get-CertificateExpiry.ps1')
    . (Join-Path $dir 'certs/Request-InternalSiteCertificate.ps1') -DomainName 'corp.contosohealthlab.com'
}

Describe 'N03 application proxy request bodies (Learn, Configure application proxy using Microsoft Graph APIs)' {
    It 'pre-authenticates in Entra, never passthrough' {
        $b = Get-OnPremPublishingBody -InternalUrl 'http://app01.corp.contosohealthlab.com/' -ExternalUrl 'https://clinicalhandbook-contoso.msappproxy.net/'
        $b.onPremisesPublishing.externalAuthenticationType | Should -Be 'aadPreAuthentication'
        $b.onPremisesPublishing.isOnPremPublishingEnabled | Should -BeTrue
        $b.onPremisesPublishing.isHttpOnlyCookieEnabled | Should -BeTrue
        $b.onPremisesPublishing.isSecureCookieEnabled | Should -BeTrue
    }
    It 'configures Kerberos SSO with the delegated SPN and UPN mapping' {
        $b = Get-KerberosSsoBody -KerberosSpn 'HTTP/app01.corp.contosohealthlab.com'
        $s = $b.onPremisesPublishing.singleSignOnSettings
        $s.singleSignOnMode | Should -Be 'onPremisesKerberos'
        $s.kerberosSignOnSettings.kerberosServicePrincipalName | Should -Be 'HTTP/app01.corp.contosohealthlab.com'
        $s.kerberosSignOnSettings.kerberosSignOnMappingAttributeType | Should -Be 'userPrincipalName'
    }
    It 'grants only User.Read, as admin consent' {
        $b = Get-ConsentBody -ClientSpId 'sp' -GraphSpId 'graph'
        $b.scope | Should -Be 'User.Read'
        $b.consentType | Should -Be 'AllPrincipals'
    }
    It 'assigns a group, not a user' {
        (Get-GroupAssignmentBody -GroupObjectId 'g1' -ResourceSpId 'sp').principalType | Should -Be 'Group'
    }
    It 'puts the external URL in the redirect URIs and the api:// identifier' {
        $b = Get-UriPatchBody -AppId 'abc' -ExternalUrl 'https://x.msappproxy.net/'
        $b.identifierUris | Should -Be @('api://abc')
        $b.web.redirectUris | Should -Be @('https://x.msappproxy.net/')
    }
    It 'accepts the lab URLs' {
        Test-PublishingUrls -InternalUrl 'http://app01.corp.contosohealthlab.com/' -ExternalUrl 'https://clinicalhandbook-contoso.msappproxy.net/' | Should -BeNullOrEmpty
    }
    # Broken on purpose: Kerberos needs a host name, and Learn wants the trailing slash.
    It 'refuses an internal URL with an IP address' {
        Test-PublishingUrls -InternalUrl 'http://10.42.4.4/' -ExternalUrl 'https://x.msappproxy.net/' | Should -Not -BeNullOrEmpty
    }
    It 'refuses an external URL that is not https on msappproxy.net' {
        Test-PublishingUrls -InternalUrl 'http://app01.corp.contosohealthlab.com/' -ExternalUrl 'http://handbook.example.com/' | Should -Not -BeNullOrEmpty
    }
}

Describe 'N03 delegation scope (10-Prepare-App01-OnDc.ps1)' {
    It 'delegates to the app''s own HTTP SPNs and nothing else' {
        $t = Get-App01DelegationTargets -ComputerName 'APP01' -DomainName 'CORP.ContosoHealthLab.com'
        $t | Should -Be @('HTTP/app01.corp.contosohealthlab.com', 'HTTP/app01')
        $t | Where-Object { $_ -notmatch '^HTTP/' } | Should -BeNullOrEmpty
    }
    It 'names the WebServer template in the configuration partition' {
        Get-TemplateDn -DomainName 'corp.contosohealthlab.com' | Should -Be 'CN=WebServer,CN=Certificate Templates,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=contosohealthlab,DC=com'
    }
}

Describe 'N03 site page (20-Install-App01.ps1)' {
    It 'shows the signed-in user, HTML-encoded' {
        $p = Get-HandbookPage -Title 'Clinical Handbook'
        $p | Should -Match 'Server\.HtmlEncode\(User\.Identity\.Name\)'
        $p | Should -Match '<h1>Clinical Handbook</h1>'
    }
}

Describe 'N07 certificate expiry verdicts (Get-CertificateExpiry.ps1)' {
    BeforeAll { $now = [datetime]'2026-12-05T12:00:00Z' }
    It 'OK with more than WarnDays left' {
        (Get-CertExpiryVerdict -NotAfter $now.AddDays(90) -Now $now).State | Should -Be 'OK'
    }
    It 'WARN inside 30 days' {
        $v = Get-CertExpiryVerdict -NotAfter $now.AddDays(20) -Now $now
        $v.State | Should -Be 'WARN'
        $v.DaysLeft | Should -Be 20
    }
    It 'CRITICAL inside 7 days' {
        (Get-CertExpiryVerdict -NotAfter $now.AddDays(3) -Now $now).State | Should -Be 'CRITICAL'
    }
    It 'EXPIRED after NotAfter' {
        (Get-CertExpiryVerdict -NotAfter $now.AddHours(-1) -Now $now).State | Should -Be 'EXPIRED'
    }
    It 'refuses thresholds in the wrong order' {
        { Get-CertExpiryVerdict -NotAfter $now -Now $now -WarnDays 7 -CriticalDays 30 } | Should -Throw
    }
    It 'names a DC certificate (server + client auth) and a web certificate' {
        Get-CertRole -EnhancedKeyUsages @('1.3.6.1.5.5.7.3.1', '1.3.6.1.5.5.7.3.2') -IsCa $false | Should -Match 'LDAPS'
        Get-CertRole -EnhancedKeyUsages @('1.3.6.1.5.5.7.3.1') -IsCa $false | Should -Match 'web site'
    }
}

Describe 'N07 site name (Request-InternalSiteCertificate.ps1)' {
    It 'uses the host FQDN for the subject and SAN' {
        Get-SiteDnsName -ComputerName 'APP01' -DomainName 'CORP.contosohealthlab.com' | Should -Be 'app01.corp.contosohealthlab.com'
    }
}

<#
.SYNOPSIS
    The Graph half of certificate-based authentication (CBA) with the lab CA:
    the PKI-based trust store entry and the X.509 method settings. Read-only
    PLAN by default; writes only with -Apply. Backlog D02, ADR 0071.

.DESCRIPTION
    WHY A SCRIPT: the trust store (directory/publicKeyInfrastructure) and the
    X.509 authentication method configuration have no azuread 3.10 resource.
    modules/cba-trust makes the CRL host, the strength and CA012.

    WHAT IT WRITES
      1. Trust store (beta): a PKI container "Contoso Health Lab PKI" holding
         one root CA, "Contoso Health Lab Root CA", from -CaCertificatePath,
         with its CRL URL (-CrlUrl, the modules/cba-trust output plus the CRL
         file name) and issuer hints on. Learn ("Set up Microsoft Entra
         CBA"): without a CRL URL "revocation of user certificates doesn't
         work, and authentication isn't blocked" - so -CrlUrl is required.
      2. X.509 method (v1.0 authenticationMethodsPolicy/.../x509Certificate):
           state            enabled
           includeTargets   the CBA-Pilot-SmartCard group ONLY. Learn: never
                            All users; a user in scope with no certificate
                            cannot register other methods.
           default mode     single-factor (Microsoft's default), with ONE rule:
                            certificates issued by the lab CA count as
                            MULTIFACTOR. Any other CA stays single-factor.
           username binding PrincipalName -> userPrincipalName (Microsoft's
                            default; LOW affinity). The pilot user is a synced
                            AD user whose certificate carries its UPN in the
                            SAN. High affinity (IssuerAndSerialNumber ->
                            certificateUserIds) is the production target:
                            ADR 0071, limits.
    The previous method configuration is saved as JSON before any change.

    REFUSALS (exit 1, nothing written)
      * the certificate file is not a CA certificate (basic constraints) or
        is not "Contoso Health Lab Root CA";
      * -CrlUrl is not http(s) or does not end in .crl;
      * the X.509 method already targets "all_users".

    verify (check on the day, D02 step 6): the beta create calls for the PKI
    container and the CA (Learn shows PATCH examples for both; this script
    uses POST to the collection, the usual Graph create), and the CA body
    property names (certificate, isRootAuthority, certificateRevocationListUrl,
    isIssuerHintEnabled).

.PARAMETER CaCertificatePath
    The CA certificate (.cer, DER or Base64) printed by
    lab/scripts/dc/cba/Set-CbaOnDc.ps1.

.PARAMETER CrlUrl
    http://<crl account>.blob.core.windows.net/crl/<CA CRL file>.crl

.PARAMETER PilotGroupId
    Object id of CBA-Pilot-SmartCard (additions-iddepth.tf).

.PARAMETER Apply
    Write. Without it the script prints the plan.

.PARAMETER OfflinePreview
    No tenant, no file: print the desired method body with placeholder ids.

.EXAMPLE
    ./Set-CertificateBasedAuth.ps1 -OfflinePreview
    Connect-MgGraph -Scopes 'Policy.ReadWrite.AuthenticationMethod','Organization.ReadWrite.All'
    ./Set-CertificateBasedAuth.ps1 -CaCertificatePath ./lab-root-ca.cer -CrlUrl http://stcrl.../crl/Contoso%20Health%20Lab%20Root%20CA.crl -PilotGroupId <id>
#>

#Requires -Version 7.0

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter()]
    [string]$CaCertificatePath = '',

    [Parameter()]
    [string]$CrlUrl = '',

    [Parameter()]
    [ValidatePattern('^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')]
    [string]$PilotGroupId = '00000000-0000-0000-0000-000000000000',

    [Parameter()]
    [string]$BackupDirectory = (Join-Path $PSScriptRoot '..' 'out'),

    [Parameter()]
    [switch]$Apply,

    [Parameter()]
    [switch]$OfflinePreview
)

function Write-Console {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Interactive operator console: status lines for the person running the script, not pipeline data.')]
    param()
    Write-Host @args
}

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$GraphV1 = 'https://graph.microsoft.com/v1.0'
$GraphBeta = 'https://graph.microsoft.com/beta'
$PkiName = 'Contoso Health Lab PKI'
$CaCommonName = 'Contoso Health Lab Root CA'

function Test-CrlUrl {
    # Pure. An internet CRL URL Entra can fetch: http(s), ends in .crl.
    param([string]$Url)
    return [bool]($Url -match '^https?://[A-Za-z0-9.-]+/.+\.crl$')
}

function Test-LabCaCertificate {
    # Pure on a certificate object: a CA certificate whose subject CN is the lab CA.
    param([Parameter(Mandatory)][System.Security.Cryptography.X509Certificates.X509Certificate2]$Certificate)
    $bc = $Certificate.Extensions | Where-Object { $_ -is [System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension] }
    $isCa = [bool]($bc -and $bc.CertificateAuthority)
    $cn = $Certificate.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false)
    return ($isCa -and $cn -eq $CaCommonName)
}

function Get-DesiredMethodConfiguration {
    # Pure. The X.509 method body.
    param([Parameter(Mandatory)][string]$GroupId, [Parameter(Mandatory)][string]$IssuerSubject)
    return [ordered]@{
        '@odata.type'                    = '#microsoft.graph.x509CertificateAuthenticationMethodConfiguration'
        id                               = 'X509Certificate'
        state                            = 'enabled'
        certificateUserBindings          = @(
            [ordered]@{ x509CertificateField = 'PrincipalName'; userProperty = 'userPrincipalName'; priority = 1 }
        )
        authenticationModeConfiguration  = [ordered]@{
            x509CertificateAuthenticationDefaultMode = 'x509CertificateSingleFactor'
            rules                                    = @(
                [ordered]@{ x509CertificateRuleType = 'issuerSubject'; identifier = $IssuerSubject; x509CertificateAuthenticationMode = 'x509CertificateMultiFactor' }
            )
        }
        includeTargets                   = @(
            [ordered]@{ targetType = 'group'; id = $GroupId; isRegistrationRequired = $false }
        )
    }
}

function Test-AllUserTarget {
    # Pure. True when an existing method configuration targets every user.
    param($Configuration)
    return [bool](@($Configuration.includeTargets | Where-Object { $_.id -eq 'all_users' }).Count)
}

if ($OfflinePreview) {
    Write-Console '== OFFLINE PREVIEW (placeholder ids, no tenant) ==' -ForegroundColor Cyan
    (Get-DesiredMethodConfiguration -GroupId $PilotGroupId -IssuerSubject "CN=$CaCommonName" | ConvertTo-Json -Depth 8) | Write-Output
    return
}

# --- Inputs first: nothing is read from the tenant until they pass ----------
if (-not (Test-CrlUrl -Url $CrlUrl)) { throw "-CrlUrl '$CrlUrl' must be an http(s) URL ending in .crl (the modules/cba-trust crl_url plus the CA's CRL file name)." }
if (-not (Test-Path -LiteralPath $CaCertificatePath)) { throw "-CaCertificatePath '$CaCertificatePath' not found (Set-CbaOnDc.ps1 prints it)." }
$cert = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new((Resolve-Path -LiteralPath $CaCertificatePath).Path)
if (-not (Test-LabCaCertificate -Certificate $cert)) { throw "The file is not the '$CaCommonName' CA certificate. Refusing to trust it for sign-in." }
$issuerSubject = $cert.Subject   # e.g. "CN=Contoso Health Lab Root CA, DC=corp, ..."
$certB64 = [Convert]::ToBase64String($cert.RawData)

# --- Read the tenant -----------------------------------------------------------
if ($null -eq (Get-MgContext)) { throw 'Not signed in. Connect-MgGraph first (scopes in the header).' }
$methodUri = "$GraphV1/policies/authenticationMethodsPolicy/authenticationMethodConfigurations/x509Certificate"
$current = Invoke-MgGraphRequest -Method GET -Uri $methodUri
if (Test-AllUserTarget -Configuration $current) { throw 'The X.509 method targets all_users. Fix that by hand first (Learn: users in scope with no certificate are locked out of MFA registration).' }
$pkis = (Invoke-MgGraphRequest -Method GET -Uri "$GraphBeta/directory/publicKeyInfrastructure/certificateBasedAuthConfigurations" -Headers @{ ConsistencyLevel = 'eventual' }).value
$pki = @($pkis | Where-Object { $_.displayName -eq $PkiName }) | Select-Object -First 1

Write-Console "  trust store : $(if ($pki) { "keep PKI '$PkiName' ($($pki.id)); ensure the CA" } else { "CREATE PKI '$PkiName' + CA" })"
Write-Console "  CA          : $($cert.Subject)  SKI $(($cert.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.14' }).Format($false))"
Write-Console "  CRL         : $CrlUrl"
Write-Console "  X.509 method: enabled for group $PilotGroupId; lab CA = multifactor; PrincipalName -> userPrincipalName"
if (-not $Apply) { Write-Console 'Plan only. Run again with -Apply to write.' -ForegroundColor Yellow; return }

New-Item -ItemType Directory -Force -Path $BackupDirectory | Out-Null
$backup = Join-Path $BackupDirectory ("x509-method-before-{0:yyyyMMddTHHmmssZ}.json" -f [datetime]::UtcNow)
($current | ConvertTo-Json -Depth 12) | Set-Content -LiteralPath $backup -Encoding utf8NoBOM
Write-Console "  saved the previous method configuration: $backup"

if (-not $pki -and $PSCmdlet.ShouldProcess($PkiName, 'Create PKI container')) {
    $pki = Invoke-MgGraphRequest -Method POST -Uri "$GraphBeta/directory/publicKeyInfrastructure/certificateBasedAuthConfigurations" `
        -Body (@{ displayName = $PkiName } | ConvertTo-Json) -ContentType 'application/json'
}
$cas = (Invoke-MgGraphRequest -Method GET -Uri "$GraphBeta/directory/publicKeyInfrastructure/certificateBasedAuthConfigurations/$($pki.id)/certificateAuthorities" -Headers @{ ConsistencyLevel = 'eventual' }).value
$haveCa = @($cas | Where-Object { $_.certificate -eq $certB64 }).Count -gt 0
if (-not $haveCa -and $PSCmdlet.ShouldProcess($CaCommonName, 'Add CA to the trust store')) {
    $caBody = [ordered]@{ certificate = $certB64; isRootAuthority = $true; certificateRevocationListUrl = $CrlUrl; isIssuerHintEnabled = $true }
    Invoke-MgGraphRequest -Method POST -Uri "$GraphBeta/directory/publicKeyInfrastructure/certificateBasedAuthConfigurations/$($pki.id)/certificateAuthorities" `
        -Body ($caBody | ConvertTo-Json) -ContentType 'application/json' | Out-Null
}
if ($PSCmdlet.ShouldProcess('X509Certificate method', 'PATCH')) {
    $body = Get-DesiredMethodConfiguration -GroupId $PilotGroupId -IssuerSubject $issuerSubject | ConvertTo-Json -Depth 8
    Invoke-MgGraphRequest -Method PATCH -Uri $methodUri -Body $body -ContentType 'application/json' | Out-Null
    $after = Invoke-MgGraphRequest -Method GET -Uri $methodUri
    if ($after.state -ne 'enabled' -or (Test-AllUserTarget -Configuration $after)) { throw 'Read-back failed: the method is not enabled for the pilot group only.' }
}
Write-Console 'Done. Next: runbook D02 step 7 (sign in with the certificate) and step 8 (revoke it).' -ForegroundColor Green

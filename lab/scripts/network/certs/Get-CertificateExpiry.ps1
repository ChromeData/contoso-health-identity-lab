<#
.SYNOPSIS
    Backlog chapter N07 (ADR 0066). Lists the certificates a server depends
    on and how long each one has left, and fails when one is close. Run it on
    DC01 and APP01 through `az vm run-command` (as SYSTEM); it changes
    nothing.

.DESCRIPTION
    What it reads:
      * LocalMachine\My: the DC's LDAPS certificate (autoenrolled from the
        lab's Enterprise Root CA, lab/scripts/dc/02-Configure-Domain.ps1) and
        APP01's web server certificate (Request-InternalSiteCertificate.ps1).
      * The CA's own certificate (certutil -ca.cert) when the machine is the
        CA. The root is valid 5 years (02-Configure-Domain.ps1:
        -ValidityPeriodUnits 5). Every certificate it issued dies with it.

    What breaks when each one expires (the say-this list in runbook N07):
      * DC01 LDAPS certificate: LDAPS on 636 fails the TLS handshake. Every
        client that binds over LDAPS stops (the Entra provisioning agent's
        LDAP is plain 389 with Kerberos signing, so sync keeps working; an
        app with an LDAPS bind does not).
      * APP01 web certificate: with an https internal URL and "Validate
        Backend TLS Certificate" on, application proxy refuses the back end;
        users see an error page from the connector, not the site.
      * The root CA: every certificate it issued stops validating at once.

    How the lab would notice first: this script, scheduled before the
    renewal window, exits 1 at WarnDays. Autoenrollment renews DC
    certificates at 80 % of their life by default; this script is the
    check that the renewal actually happened.

.OUTPUTS
    One JSON line per certificate and an exit code: 0 all OK, 1 WARN or
    worse.
#>
#Requires -Version 5.1
[CmdletBinding()]
param(
    [int] $WarnDays = 30,
    [int] $CriticalDays = 7
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-CertExpiryVerdict {
    param(
        [Parameter(Mandatory)] [datetime] $NotAfter,
        [Parameter(Mandatory)] [datetime] $Now,
        [int] $WarnDays = 30,
        [int] $CriticalDays = 7
    )
    if ($CriticalDays -gt $WarnDays) { throw 'CriticalDays must not be larger than WarnDays' }
    $left = [math]::Floor(($NotAfter.ToUniversalTime() - $Now.ToUniversalTime()).TotalDays)
    $state = if ($left -lt 0) { 'EXPIRED' } elseif ($left -le $CriticalDays) { 'CRITICAL' } elseif ($left -le $WarnDays) { 'WARN' } else { 'OK' }
    [pscustomobject]@{ DaysLeft = [int]$left; State = $state }
}

function Get-CertRole {
    param([string[]] $EnhancedKeyUsages, [bool] $IsCa)
    if ($IsCa) { return 'root-ca' }
    if ($EnhancedKeyUsages -contains '1.3.6.1.5.5.7.3.1' -and $EnhancedKeyUsages -contains '1.3.6.1.5.5.7.3.2') { return 'server-and-client (domain controller / LDAPS)' }
    if ($EnhancedKeyUsages -contains '1.3.6.1.5.5.7.3.1') { return 'server (TLS web site)' }
    'other'
}

if ($MyInvocation.InvocationName -eq '.') { return }

$now = Get-Date
$rows = @()
foreach ($c in Get-ChildItem Cert:\LocalMachine\My) {
    $ekus = @($c.EnhancedKeyUsageList | ForEach-Object { $_.ObjectId })
    $v = Get-CertExpiryVerdict -NotAfter $c.NotAfter -Now $now -WarnDays $WarnDays -CriticalDays $CriticalDays
    $rows += [pscustomobject]@{
        Host = $env:COMPUTERNAME; Subject = $c.Subject; Thumbprint = $c.Thumbprint; Issuer = $c.Issuer
        NotAfter = $c.NotAfter.ToUniversalTime().ToString('o'); Role = (Get-CertRole -EnhancedKeyUsages $ekus -IsCa $false)
        DaysLeft = $v.DaysLeft; State = $v.State
    }
}
if (Get-Service CertSvc -ErrorAction SilentlyContinue) {
    $tmp = Join-Path $env:TEMP 'ca-cert.cer'
    certutil -ca.cert $tmp | Out-Null
    if ($LASTEXITCODE -eq 0) {
        $ca = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 $tmp
        Remove-Item $tmp -Force
        $v = Get-CertExpiryVerdict -NotAfter $ca.NotAfter -Now $now -WarnDays ([math]::Max($WarnDays, 365)) -CriticalDays ([math]::Max($CriticalDays, 90))
        $rows += [pscustomobject]@{
            Host = $env:COMPUTERNAME; Subject = $ca.Subject; Thumbprint = $ca.Thumbprint; Issuer = $ca.Issuer
            NotAfter = $ca.NotAfter.ToUniversalTime().ToString('o'); Role = 'root-ca'; DaysLeft = $v.DaysLeft; State = $v.State
        }
    }
}
$rows | ForEach-Object { $_ | ConvertTo-Json -Compress }
if ($rows | Where-Object State -ne 'OK') { exit 1 }
exit 0

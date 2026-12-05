<#
.SYNOPSIS
    Backlog chapter N07 (ADR 0066). Runs ON APP01 (as SYSTEM, through
    `az vm run-command`). Enrols a web server certificate for the internal
    site from the lab's AD CS Enterprise Root CA and binds it to IIS on 443.

.DESCRIPTION
    * Template: WebServer. 10-Prepare-App01-OnDc.ps1 granted APP01$ the
      Enroll right on it (by default only Domain Admins and Enterprise
      Admins may enrol). The request runs as the computer account (SYSTEM).
    * Subject and SAN: the host's DNS name. Browsers and the application
      proxy connector check the SAN, not the CN.
    * -ValidityDays is NOT a request option: the WebServer template decides
      (2 years by default). To SHOW an expiry on camera in one session,
      the runbook uses a duplicated template with a 1-day lifetime instead
      ("check on the day": certtmpl.msc > Duplicate Template > Validity
      period), never a fake clock.
    * After this, change the published app's internal URL to https and
      turn on "Validate Backend TLS Certificate" (runbook N07).
#>
#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $DomainName,      # corp.contosohealthlab.com
    [string] $Template = 'WebServer',
    [string] $SiteName = 'Default Web Site'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-SiteDnsName {
    param([string] $ComputerName, [string] $DomainName)
    "$($ComputerName.ToLowerInvariant()).$($DomainName.ToLowerInvariant())"
}

if ($MyInvocation.InvocationName -eq '.') { return }

$dns = Get-SiteDnsName -ComputerName $env:COMPUTERNAME -DomainName $DomainName
$res = Get-Certificate -Template $Template -DnsName $dns -SubjectName "CN=$dns" -CertStoreLocation Cert:\LocalMachine\My
if ($res.Status -ne 'Issued') { throw "Enrolment status $($res.Status): check the Enroll right on the $Template template and that the CA is running on DC01" }
$cert = $res.Certificate

Import-Module WebAdministration
if (-not (Get-WebBinding -Name $SiteName -Protocol https -Port 443)) {
    New-WebBinding -Name $SiteName -Protocol https -Port 443 -HostHeader '' -SslFlags 0
}
$binding = Get-WebBinding -Name $SiteName -Protocol https -Port 443
$binding.AddSslCertificate($cert.Thumbprint, 'My')

[pscustomobject]@{ DnsName = $dns; Thumbprint = $cert.Thumbprint; NotAfter = $cert.NotAfter.ToUniversalTime().ToString('o'); Issuer = $cert.Issuer } | ConvertTo-Json -Compress

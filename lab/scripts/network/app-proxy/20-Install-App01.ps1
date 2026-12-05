<#
.SYNOPSIS
    Backlog chapter N03 (ADR 0062), step 2 of 3. Runs ON APP01 (through the
    managed run command with a protected parameter: lab/scripts/dc/run-on-dc.py
    --vm vm-app01). Joins the domain from the offline blob and builds the
    internal web site, "Clinical Handbook", with Windows authentication.

.DESCRIPTION
    * DNS client -> DC01 (the domain's DNS), then djoin /requestodj.
    * IIS + Windows authentication + ASP.NET 4.8 (one page that shows who
      signed in: the proof that Kerberos SSO through the connector worked).
      Anonymous authentication is OFF: the site only knows Kerberos users.
    * The connector's two OS prerequisites from Learn ("How to configure
      connectors", 2026-05-26): TLS 1.2 on, and HTTP/2 off in WinHTTP for
      application proxy web apps on Windows Server 2019 and later.
    * The private network connector itself is installed by a person, in the
      runbook (Entra admin center > Global Secure Access > Connect >
      Connectors > Download connector service): its registration needs an
      Application Administrator sign-in on the server.
    * Restarts APP01 at the end (the domain join needs it).

    The site listens on HTTP 80 inside the VNet in N03. Chapter N07 adds an
    AD CS certificate and HTTPS (lab/scripts/network/certs/).
#>
#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $OdjBlob,     # protected parameter, from join-app01.py
    [Parameter(Mandatory)] [string] $DcIp,        # 10.42.2.4
    [string] $SiteTitle = 'Clinical Handbook'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-HandbookPage {
    param([string] $Title)
    # One server-side line: the user the site sees. Through the connector with
    # KCD it must be CORP\<user>, not the connector's computer account.
    @"
<%@ Page Language="C#" %>
<!DOCTYPE html>
<html><head><title>$Title</title></head>
<body><h1>$Title</h1>
<p>Signed in to the internal site as: <b><%= Server.HtmlEncode(User.Identity.Name) %></b></p>
<p>Authentication type: <%= Server.HtmlEncode(User.Identity.AuthenticationType) %></p>
<p>Served by: <%= Server.HtmlEncode(Environment.MachineName) %></p>
</body></html>
"@
}

if ($MyInvocation.InvocationName -eq '.') { return }

# --- domain join ---------------------------------------------------------------
$nic = Get-NetAdapter | Where-Object Status -eq 'Up' | Select-Object -First 1
Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses $DcIp
$blobFile = Join-Path $env:TEMP 'odj.txt'
try {
    [IO.File]::WriteAllBytes($blobFile, [Convert]::FromBase64String($OdjBlob))
    & djoin.exe /requestodj /loadfile $blobFile /windowspath $env:WINDIR /localos | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "djoin /requestodj failed (exit $LASTEXITCODE)" }
} finally {
    if (Test-Path $blobFile) { Remove-Item $blobFile -Force }
}

# --- connector prerequisites (Learn) ---------------------------------------------
foreach ($side in 'Client', 'Server') {
    $k = "HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.2\$side"
    if (-not (Test-Path $k)) { New-Item $k -Force | Out-Null }
    New-ItemProperty -Path $k -Name Enabled -Value 1 -PropertyType DWord -Force | Out-Null
    New-ItemProperty -Path $k -Name DisabledByDefault -Value 0 -PropertyType DWord -Force | Out-Null
}
$net = 'HKLM:\SOFTWARE\Microsoft\.NETFramework\v4.0.30319'
New-ItemProperty -Path $net -Name SchUseStrongCrypto -Value 1 -PropertyType DWord -Force | Out-Null
New-ItemProperty -Path $net -Name SystemDefaultTlsVersions -Value 1 -PropertyType DWord -Force | Out-Null
$winhttp = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Internet Settings\WinHttp'
if (-not (Test-Path $winhttp)) { New-Item -Path $winhttp -Force | Out-Null }
Set-ItemProperty -Path $winhttp -Name 'EnableDefaultHTTP2' -Value 0 -Type DWord

# --- the site --------------------------------------------------------------------
Install-WindowsFeature Web-Server, Web-Windows-Auth, Web-Asp-Net45 -IncludeManagementTools | Out-Null
Import-Module WebAdministration
Set-Content -Path 'C:\inetpub\wwwroot\default.aspx' -Value (Get-HandbookPage -Title $SiteTitle) -Encoding UTF8
Set-WebConfigurationProperty -PSPath 'IIS:\' -Location 'Default Web Site' -Filter 'system.webServer/security/authentication/anonymousAuthentication' -Name enabled -Value $false
Set-WebConfigurationProperty -PSPath 'IIS:\' -Location 'Default Web Site' -Filter 'system.webServer/security/authentication/windowsAuthentication' -Name enabled -Value $true
Add-WebConfigurationProperty -PSPath 'IIS:\' -Location 'Default Web Site' -Filter 'system.webServer/defaultDocument/files' -Name '.' -Value @{ value = 'default.aspx' } -ErrorAction SilentlyContinue

Write-Output 'APP01 joined, site built, connector prerequisites set. Restarting.'
Restart-Computer -Force

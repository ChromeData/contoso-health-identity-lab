<#
.SYNOPSIS
    Backlog chapter N03 (ADR 0062), step 1 of 3. Runs ON DC01 (as SYSTEM,
    through `az vm run-command`). Prepares APP01's place in the domain:
    an offline domain-join blob, Kerberos constrained delegation for the
    private network connector, and (for chapter N07) the right to enrol a
    web server certificate.

.DESCRIPTION
    1. djoin /provision: creates the APP01 computer account and writes an
       offline join blob. The blob is the computer's first password: it is a
       secret. join-app01.py reads it from this script's output IN MEMORY and
       passes it to step 2 as a protected parameter. It is never printed.
    2. Kerberos constrained delegation ("use any authentication protocol")
       on APP01$ to HTTP/<host> only. The connector runs as the computer
       account and asks DC01 for a ticket to the site on the user's behalf.
       Learn: "How to configure connectors" (connector and web server in the
       same domain); "Kerberos Constrained Delegation for single sign-on".
       Scope: the computer may delegate to ITS OWN web site and nothing else.
    3. Enrol right on the WebServer certificate template for APP01$ (N07).
       By default only Domain Admins and Enterprise Admins may enrol for
       WebServer. Check on the day: the right name "Enroll" for dsacls.

    This is a Tier-0 change (it writes delegation on a computer object), made
    by run-command on the DC: the activity-log alert in modules/dc-vm fires.
    Say so on camera; it is the expected alert.

.OUTPUTS
    One JSON line: {"odj": "<base64 blob>", "kcd": [...], "enroll": "..."}.
    Only join-app01.py should read it.
#>
#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $DomainName,         # corp.contosohealthlab.com
    [string] $ComputerName = 'APP01',
    [string] $OuDn = '',                                  # empty = default Computers container
    [switch] $PlanOnly                                    # print what would change, change nothing
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-App01DelegationTargets {
    param([string] $ComputerName, [string] $DomainName)
    $h = $ComputerName.ToLowerInvariant()
    # Learn: the SPN the connector requests is the one set on the app
    # (kerberosServicePrincipalName). Both forms, so a short internal URL
    # also works. Nothing else: no HOST/, no CIFS/, no LDAP/.
    @("HTTP/$h.$($DomainName.ToLowerInvariant())", "HTTP/$h")
}

function Get-TemplateDn {
    param([string] $DomainName)
    $dc = ($DomainName.Split('.') | ForEach-Object { "DC=$_" }) -join ','
    "CN=WebServer,CN=Certificate Templates,CN=Public Key Services,CN=Services,CN=Configuration,$dc"
}

if ($MyInvocation.InvocationName -eq '.') { return }   # dot-sourced by the Pester tests

$targets = Get-App01DelegationTargets -ComputerName $ComputerName -DomainName $DomainName
$template = Get-TemplateDn -DomainName $DomainName
if ($PlanOnly) {
    [pscustomobject]@{ plan = $true; kcd = $targets; template = $template } | ConvertTo-Json -Compress
    return
}

Import-Module ActiveDirectory

# 1. Offline join blob.
$tmp = Join-Path $env:TEMP ("odj-" + [guid]::NewGuid().ToString('N') + '.txt')
try {
    $djArgs = @('/provision', '/domain', $DomainName, '/machine', $ComputerName, '/savefile', $tmp, '/reuse')
    if ($OuDn) { $djArgs += @('/machineou', $OuDn) }
    & djoin.exe @djArgs | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "djoin /provision failed (exit $LASTEXITCODE)" }
    # djoin writes the blob as UTF-16; the requesting side reads it back as a file.
    $odj = [Convert]::ToBase64String([IO.File]::ReadAllBytes($tmp))
} finally {
    if (Test-Path $tmp) { Remove-Item $tmp -Force }
}

# 2. KCD, protocol transition, to the app's own SPN only.
$comp = Get-ADComputer -Identity $ComputerName -Properties 'msDS-AllowedToDelegateTo'
Set-ADComputer -Identity $comp -Replace @{ 'msDS-AllowedToDelegateTo' = [string[]]$targets }
Set-ADAccountControl -Identity $comp -TrustedToAuthForDelegation $true -TrustedForDelegation $false

# 3. Enrol right on WebServer for APP01$ (chapter N07).
$netbios = (Get-ADDomain).NetBIOSName
& dsacls.exe $template /G "$netbios\$ComputerName`$:CA;Enroll" | Out-Null
$enroll = if ($LASTEXITCODE -eq 0) { 'granted' } else { "dsacls exit $LASTEXITCODE (check on the day)" }

[pscustomobject]@{ odj = $odj; kcd = $targets; enroll = $enroll } | ConvertTo-Json -Compress

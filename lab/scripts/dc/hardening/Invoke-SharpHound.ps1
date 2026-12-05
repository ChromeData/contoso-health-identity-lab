<#
.SYNOPSIS
    Collects the lab domain's directory data for a DEFENSIVE BloodHound CE
    review (backlog D09, ADR 0078) with SpecterOps' own collector, SharpHound,
    and uploads the result to a write-only, one-hour blob URL. Runs ON DC01
    as SYSTEM through lab/scripts/dc/run-on-dc.py. Without Apply=yes it only
    reports what it would do.

.DESCRIPTION
    Windows PowerShell 5.1. ASCII only.

    SCOPE: the owner's own lab domain, from its own domain controller, with
    read-only LDAP queries. Collection method DCOnly: it asks the DC only
    (users, groups, ACLs, GPOs, trusts, AD CS objects); it does not connect
    to member computers or list sessions. This is an assessment of the lab
    for remediation, not a test against anyone else's systems.

    PINNED COLLECTOR: SharpHound v2.18.0 (GPL-3.0), the release asset
    SharpHound_v2.18.0_windows_x86.zip, SHA-256
    e2338709ee9d4b11c17ae965dfec121a97927c4510b0a32f7a48e5b0a082c169 (GitHub
    release digest, read 2026-12-05). A different hash stops the script.

    DEFENDER: Microsoft Defender Antivirus on DC01 is expected to quarantine
    SharpHound (it is a well-known security tool). The script adds ONE path
    exclusion for its own work folder, runs the collector, and removes the
    exclusion in a finally block, then prints the exclusion list to prove it
    is gone. The run-command alert (modules/dc-vm) fires for the run itself.
    verify: whether Defender still blocks with the path exclusion (it may
    block on behaviour); if so, stop and record that finding instead of
    weakening Defender further.

    OUTPUT: the zip goes to UploadUrl with one PUT: a user delegation SAS for
    ONE blob, create + write only, valid one hour, in the THROWAWAY account
    that lab/bloodhound/transfer.sh makes for the review and deletes after
    it (runbook D09). Never the evidence store: it is WORM for 6 years, and
    the zip is a map of the whole domain (ADR 0078, amendment 2026-12-05).
    Then the work folder is deleted. Nothing stays on DC01.

.PARAMETER Apply
    'yes' downloads, collects, uploads. Anything else is a dry run.

.PARAMETER UploadUrl
    SECRET (pass with run-on-dc.py --secret UploadUrl=stdin:...): the blob URL
    with its SAS token, from `transfer.sh url <name>.zip`, e.g.
    https://stbhxfer<suffix>.blob.core.windows.net/bloodhound/<name>.zip?<sas>
#>
#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$Apply = 'no',
    [string]$UploadUrl = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Write-Step { param([string]$Text) Write-Output ("[sharphound] " + $Text) }

$version = 'v2.18.0'
$asset = 'SharpHound_v2.18.0_windows_x86.zip'
$url = 'https://github.com/SpecterOps/SharpHound/releases/download/' + $version + '/' + $asset
$sha256 = 'e2338709ee9d4b11c17ae965dfec121a97927c4510b0a32f7a48e5b0a082c169'
$work = Join-Path $env:ProgramData 'contoso-lab\sharphound'

Write-Step ("Domain: " + (Get-ADDomain).DNSRoot + "; collector " + $version + " (DCOnly)")
if ($Apply -ne 'yes') { Write-Step 'Dry run: nothing downloaded or collected.'; return }
if ($UploadUrl -notmatch '^https://[a-z0-9]{3,24}\.blob\.core\.windows\.net/[a-z0-9-]+/[A-Za-z0-9._-]+\.zip\?.*sig=') {
    throw 'UploadUrl must be a blob URL ending in .zip with a SAS token (runbook D09 step 3).'
}

if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
New-Item -ItemType Directory -Path $work | Out-Null
$zip = Join-Path $work $asset
$excluded = $false
try {
    Add-MpPreference -ExclusionPath $work
    $excluded = $true
    Write-Step "Temporary Defender exclusion added for $work"

    Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
    $got = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower()
    if ($got -ne $sha256) { throw "SharpHound hash mismatch: got $got. Nothing was run." }
    Write-Step 'Collector hash OK'
    Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $work 'bin') -Force
    $exe = Get-ChildItem -LiteralPath (Join-Path $work 'bin') -Recurse -Filter 'SharpHound.exe' | Select-Object -First 1
    if (-not $exe) { throw 'SharpHound.exe not found in the release zip.' }

    $outDir = Join-Path $work 'out'
    New-Item -ItemType Directory -Path $outDir | Out-Null
    # verify: flag names against the SharpHound CE flags page on the day.
    & $exe.FullName --collectionmethods DCOnly --outputdirectory $outDir --zipfilename 'contoso-lab.zip' | ForEach-Object { Write-Output ("  " + $_) }
    if ($LASTEXITCODE -ne 0) { throw "SharpHound exited $LASTEXITCODE" }
    $result = Get-ChildItem -LiteralPath $outDir -Filter '*.zip' | Select-Object -First 1
    if (-not $result) { throw 'SharpHound wrote no zip.' }
    Write-Step ("Collected " + $result.Name + " (" + $result.Length + " bytes)")

    Invoke-WebRequest -Uri $UploadUrl -Method Put -InFile $result.FullName -Headers @{ 'x-ms-blob-type' = 'BlockBlob' } -UseBasicParsing | Out-Null
    Write-Step 'Uploaded to the one-hour URL'
}
finally {
    if ($excluded) {
        Remove-MpPreference -ExclusionPath $work
        $left = @((Get-MpPreference).ExclusionPath | Where-Object { $_ -eq $work })
        Write-Step ("Defender exclusion removed: " + @('NO - remove it by hand', 'yes')[[int]($left.Count -eq 0)])
    }
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
    Write-Step 'Work folder deleted'
}

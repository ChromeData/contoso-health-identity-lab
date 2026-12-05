<#
.SYNOPSIS
    DC01 side of certificate-based sign-in (backlog D02, ADR 0071): publish
    the lab CA's CRL to an internet HTTP URL, issue the pilot template, and
    revoke one certificate for the revocation test. Runs ON DC01 as SYSTEM
    through lab/scripts/dc/run-on-dc.py. Without Apply=yes it only reports.

.DESCRIPTION
    Windows PowerShell 5.1. ASCII only (5.1 reads a file without a BOM as ANSI).

    Report (always):
      * the CA's common name, Subject Key Identifier (for modules/cba-trust
        lab_ca_subject_key_identifier) and its certificate as Base64 between
        BEGIN-CA-CERT / END-CA-CERT lines (public data; save it as a .cer);
      * the CA's current CRL publication URLs.
    Apply=yes:
      1. Adds CrlBaseUrl + "%3%8%9.crl" to the CA's CRL publication URLs with
         flag 2 ("include in the CDP extension of issued certificates"), so
         every NEW certificate names the internet CRL. The local file path
         and the LDAP CDP stay (the domain still uses them).
      2. Restarts CertSvc and publishes a new CRL (certutil -crl).
      3. Prints the CRL as Base64 between BEGIN-CRL / END-CRL lines. The
         operator uploads it (runbook D02 step 4); DC01 has no route to the
         internet storage on purpose (ADR 0013).
      4. Publishes the CH-CBA-Pilot template on the CA, if the template exists
         (it is made by hand in the Certificate Templates console: runbook
         D02 step 3, with "authorized signature: Certificate Request Agent",
         so it is never an enrollee-supplies-subject template).
      5. Publishes the built-in EnrollmentAgent template too, so the admin
         who enrols on behalf of the pilot user can first get an Enrollment
         Agent certificate (runbook D02 step 5). Without it, "Enroll On
         Behalf Of" has no signing certificate (review 2, 2026-12-05).
    CrlPeriodHours=<1-168> (with Apply=yes):
      Sets the CA's CRL validity (CA\CRLPeriod = Hours, CA\CRLPeriodUnits =
      the number), restarts CertSvc, publishes and prints a new CRL. Entra
      keeps a downloaded CRL until it expires, and AD CS's default is one
      week, so the revocation test (D02 step 8) could take days. The runbook
      sets 1 hour before the test and 168 (one week, the default) in Undo.
      Then the script stops: run it again for the other actions.
    RevokeSerial=<hex>:
      Revokes that one certificate (reason 1, key compromise), publishes a new
      CRL and prints it (the revocation test, D02 step 8). Refuses a serial
      that the CA did not issue.

.PARAMETER Apply
    'yes' changes the CA. Anything else is a dry run.

.PARAMETER CrlBaseUrl
    http://<crl account>.blob.core.windows.net/crl/  (modules/cba-trust crl_url)

.PARAMETER RevokeSerial
    Hex serial number of one certificate to revoke (with Apply=yes).

.PARAMETER CrlPeriodHours
    1 to 168: the CRL validity in hours (with Apply=yes). Empty = unchanged.
#>
#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$Apply = 'no',
    [string]$CrlBaseUrl = '',
    [string]$RevokeSerial = '',
    [string]$CrlPeriodHours = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Write-Step { param([string]$Text) Write-Output ("[cba] " + $Text) }

$doApply = ($Apply -eq 'yes')
$templateName = 'CH-CBA-Pilot'

# --- Report -------------------------------------------------------------------
$caName = (certutil -getreg CA\CommonName | Select-String 'CommonName REG_SZ = (.+)$').Matches[0].Groups[1].Value.Trim()
if (-not $caName) { throw 'No CA on this server (certutil -getreg CA\CommonName).' }
Write-Step "CA: $caName"

$tmp = Join-Path $env:TEMP 'cba-ca.cer'
certutil -f -ca.cert $tmp | Out-Null
if ($LASTEXITCODE -ne 0) { throw "certutil -ca.cert failed ($LASTEXITCODE)" }
$caCert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 -ArgumentList $tmp
$skiExt = $caCert.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.14' }
$ski = ($skiExt.Format($false) -replace '[^0-9A-Fa-f]', '').ToUpper()
Write-Step "CA Subject Key Identifier: $ski"
Write-Output 'BEGIN-CA-CERT'
Write-Output ([Convert]::ToBase64String($caCert.RawData))
Write-Output 'END-CA-CERT'
Remove-Item -LiteralPath $tmp -Force

$pubUrls = (certutil -getreg CA\CRLPublicationURLs) -join "`n"
Write-Step 'Current CRL publication URLs:'
Write-Output $pubUrls

function Write-CurrentCrl {
    $crlDir = Join-Path $env:SystemRoot 'System32\CertSrv\CertEnroll'
    $crl = Get-ChildItem -LiteralPath $crlDir -Filter '*.crl' | Where-Object { $_.Name -notmatch '\+\.crl$' } |
        Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
    if (-not $crl) { throw "No CRL file in $crlDir" }
    Write-Step ("CRL file: " + $crl.Name + " (" + $crl.LastWriteTimeUtc.ToString('u') + ")")
    Write-Output 'BEGIN-CRL'
    Write-Output ([Convert]::ToBase64String([IO.File]::ReadAllBytes($crl.FullName)))
    Write-Output 'END-CRL'
}

if (-not $doApply) {
    Write-Step 'Dry run: nothing changed. Apply=yes with CrlBaseUrl=... publishes the internet CRL.'
    return
}

# --- CRL validity (before the revocation test, and back in Undo) ---------------
if ($CrlPeriodHours) {
    $hours = 0
    if (-not [int]::TryParse($CrlPeriodHours, [ref]$hours) -or $hours -lt 1 -or $hours -gt 168) {
        throw 'CrlPeriodHours must be a whole number from 1 to 168.'
    }
    certutil -setreg CA\CRLPeriodUnits $hours | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "certutil -setreg CA\CRLPeriodUnits failed ($LASTEXITCODE)" }
    certutil -setreg CA\CRLPeriod Hours | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "certutil -setreg CA\CRLPeriod failed ($LASTEXITCODE)" }
    Restart-Service CertSvc
    (Get-Service CertSvc).WaitForStatus('Running', [TimeSpan]::FromMinutes(2))
    certutil -crl | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "certutil -crl failed ($LASTEXITCODE)" }
    Write-Step "CRL validity is now $hours hour(s); a new CRL is published. Upload it (runbook D02)."
    Write-CurrentCrl
    return
}

# --- Revocation test ------------------------------------------------------------
if ($RevokeSerial) {
    if ($RevokeSerial -notmatch '^[0-9A-Fa-f]{8,40}$') { throw "RevokeSerial must be the certificate's hex serial number." }
    $view = certutil -view -restrict "SerialNumber=$RevokeSerial" -out SerialNumber csv
    if (-not ($view -match $RevokeSerial)) { throw "Serial $RevokeSerial was not issued by $caName. Nothing revoked." }
    certutil -revoke $RevokeSerial 1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "certutil -revoke failed ($LASTEXITCODE)" }
    certutil -crl | Out-Null
    Write-Step "Revoked $RevokeSerial (key compromise) and published a new CRL. Upload it now (D02 step 8)."
    Write-CurrentCrl
    return
}

# --- Internet CDP ---------------------------------------------------------------
if ($CrlBaseUrl -notmatch '^http://[a-z0-9]{3,24}\.blob\.core\.windows\.net/crl/$') {
    throw 'CrlBaseUrl must be the modules/cba-trust crl_url: http://<account>.blob.core.windows.net/crl/'
}
$entry = '2:' + $CrlBaseUrl + '%3%8%9.crl'
if ($pubUrls -match [regex]::Escape($CrlBaseUrl)) {
    Write-Step 'The internet CDP is already in the CA configuration.'
}
else {
    $existing = @(certutil -getreg CA\CRLPublicationURLs | Select-String '^\s+\d+: (.+)$' | ForEach-Object { $_.Matches[0].Groups[1].Value.Trim() })
    if ($existing.Count -eq 0) { throw 'Could not read the existing CRL publication URLs; refusing to overwrite them.' }
    $all = @($existing) + $entry
    certutil -setreg CA\CRLPublicationURLs ($all -join '\n') | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "certutil -setreg failed ($LASTEXITCODE)" }
    Restart-Service CertSvc
    (Get-Service CertSvc).WaitForStatus('Running', [TimeSpan]::FromMinutes(2))
    Write-Step "Added $entry. New certificates name the internet CRL."
}
certutil -crl | Out-Null
if ($LASTEXITCODE -ne 0) { throw "certutil -crl failed ($LASTEXITCODE)" }
Write-CurrentCrl

# --- Pilot template and the Enrollment Agent template ---------------------------
Import-Module ADCSAdministration
foreach ($t in @($templateName, 'EnrollmentAgent')) {
    $published = @(Get-CATemplate | Where-Object { $_.Name -eq $t })
    if ($published.Count -gt 0) { Write-Step "Template $t is already issued by the CA." }
    else {
        try {
            Add-CATemplate -Name $t -Force
            Write-Step "Template $t is now issued by the CA."
        }
        catch { Write-Step "Template $t not found in AD yet: make it first (runbook D02 step 3). $($_.Exception.Message)" }
    }
}

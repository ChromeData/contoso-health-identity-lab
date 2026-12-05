<#
.SYNOPSIS
    The honest continuous access evaluation (CAE) test (backlog D06, ADR
    0075): after a test user is disabled, how long until Microsoft 365 stops
    accepting that user's existing session? Read-only: it reads the audit
    and sign-in logs; the owner disables the user in the portal.

.DESCRIPTION
    Learn ("Continuous access evaluation in Microsoft Entra", read
    2026-12-05): "User Account is deleted or disabled" is a critical event;
    "the goal for critical event evaluation is for response to be near real
    time, but latency of up to 15 minutes might be observed because of event
    propagation time". Outlook on the web, Teams and Office clients support
    the claim challenge. Without CAE the old access token lives up to its
    lifetime (default 1 hour).

    HOW THE TEST WORKS (runbook D06 steps 5-8)
      1. The test user is signed in to Outlook on the web in a private
         window, and the sign-in log shows a CAE token for that session
         ("Is CAE Token" filter).
      2. The owner disables the user (Entra admin center > Users > the user >
         Edit properties > Account enabled off) and starts this script.
      3. The owner refreshes the mailbox every minute and notes the clock
         time when it signs out (screen recording is the evidence).
      4. This script finds the "Update user" audit event that set
         AccountEnabled to false (T0), then polls the sign-in logs for the
         user's first refused request after T0 (error 50057, "user account is
         disabled") and prints both times and the gap.
    Pass: the refusal is at most 15 minutes after T0 (Learn's bound). The
    script also prints the client-side time the owner enters with -SeenAt.
    Sign-in logs themselves arrive minutes late; that delay is not CAE's.

.PARAMETER UserPrincipalName
    The test user (never an admin or a break-glass account).

.PARAMETER WaitMinutes
    How long to poll (default 20).

.PARAMETER SeenAt
    Optional: the UTC time the owner saw the mailbox sign out.

.EXAMPLE
    Connect-MgGraph -Scopes 'AuditLog.Read.All','Directory.Read.All'
    ./Measure-CaeRevocation.ps1 -UserPrincipalName cae-test-01@contosohealthlab.com
#>

#Requires -Version 7.0

[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[^@\s]+@[^@\s]+$')]
    [string]$UserPrincipalName,

    [Parameter()]
    [ValidateRange(1, 60)]
    [int]$WaitMinutes = 20,

    [Parameter()]
    [Nullable[datetime]]$SeenAt = $null
)

function Write-Console {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Interactive operator console: status lines for the person running the script, not pipeline data.')]
    param()
    Write-Host @args
}

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$Graph = 'https://graph.microsoft.com/v1.0'
$BoundMinutes = 15   # Learn, CAE critical events

function Test-TestAccount {
    # Pure. Refuse admin and break-glass naming conventions (lab standard).
    param([string]$Upn)
    $local = $Upn.Split('@')[0].ToLowerInvariant()
    return -not ($local.StartsWith('adm-') -or $local.StartsWith('bg-admin') -or $local.StartsWith('t0-') -or $local.StartsWith('t1-'))
}

function Get-CaeVerdict {
    # Pure. PASS when the first refusal is within the documented bound.
    param([Parameter(Mandatory)][datetime]$DisabledAt, [Nullable[datetime]]$FirstRefusal, [int]$Bound = $BoundMinutes)
    if ($null -eq $FirstRefusal) { return [pscustomobject]@{ Verdict = 'NO REFUSAL SEEN'; Minutes = $null } }
    $m = [Math]::Round(([datetime]$FirstRefusal - $DisabledAt).TotalMinutes, 1)
    return [pscustomobject]@{ Verdict = $(if ($m -le $Bound) { 'PASS' } else { 'OVER BOUND' }); Minutes = $m }
}

if (-not (Test-TestAccount -Upn $UserPrincipalName)) { throw "Refusing: $UserPrincipalName looks like an admin or break-glass account. Use a plain test user." }
if ($null -eq (Get-MgContext)) { throw 'Not signed in. Connect-MgGraph first (scopes in the header).' }

$user = Invoke-MgGraphRequest -Method GET -Uri "$Graph/users/$([uri]::EscapeDataString($UserPrincipalName))?`$select=id,accountEnabled"
if ($user.accountEnabled) { throw "$UserPrincipalName is still enabled. Disable it in the portal first (runbook D06 step 6)." }

$since = [datetime]::UtcNow.AddHours(-2).ToString('yyyy-MM-ddTHH:mm:ssZ')
$audits = (Invoke-MgGraphRequest -Method GET -Uri "$Graph/auditLogs/directoryAudits?`$filter=activityDateTime ge $since and targetResources/any(t:t/id eq '$($user.id)')&`$orderby=activityDateTime desc").value
$disable = @($audits | Where-Object {
        $_.activityDisplayName -in 'Update user', 'Disable account' -and
        (@($_.targetResources[0].modifiedProperties | Where-Object { $_.displayName -eq 'AccountEnabled' -and "$($_.newValue)" -match 'false' }).Count -gt 0 -or $_.activityDisplayName -eq 'Disable account')
    }) | Select-Object -Last 1
if (-not $disable) { throw 'No audit event that disabled this user in the last 2 hours (audit logs can lag a few minutes; run again).' }
$t0 = ([datetime]$disable.activityDateTime).ToUniversalTime()
Write-Console "T0 (disabled, audit log): $($t0.ToString('u'))"

$deadline = [datetime]::UtcNow.AddMinutes($WaitMinutes)
$first = $null
while (-not $first -and [datetime]::UtcNow -lt $deadline) {
    $f = "userId eq '$($user.id)' and createdDateTime ge $($t0.ToString('yyyy-MM-ddTHH:mm:ssZ'))"
    $signIns = (Invoke-MgGraphRequest -Method GET -Uri "$Graph/auditLogs/signIns?`$filter=$f&`$orderby=createdDateTime asc&`$top=50").value
    $refusal = @($signIns | Where-Object { $_.status.errorCode -eq 50057 }) | Select-Object -First 1
    if ($refusal) { $first = ([datetime]$refusal.createdDateTime).ToUniversalTime(); break }
    Write-Console "  $([datetime]::UtcNow.ToString('HH:mm:ss')) no refusal logged yet"
    Start-Sleep -Seconds 60
}

$v = Get-CaeVerdict -DisabledAt $t0 -FirstRefusal $first
Write-Console "First refusal (sign-in log, error 50057): $(if ($first) { $first.ToString('u') } else { 'none in the wait time' })"
if ($SeenAt) { Write-Console ("Seen by the owner: {0} ({1} min after T0)" -f ([datetime]$SeenAt).ToUniversalTime().ToString('u'), [Math]::Round((([datetime]$SeenAt).ToUniversalTime() - $t0).TotalMinutes, 1)) }
Write-Console "Verdict: $($v.Verdict) $(if ($null -ne $v.Minutes) { "($($v.Minutes) min; Learn's bound is $BoundMinutes min)" })"

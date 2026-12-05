<#
.SYNOPSIS
    Windows Hello for Business with cloud Kerberos trust as an Intune policy
    (backlog D04, ADR 0073): one custom configuration profile with the three
    PassportForWork CSP settings Microsoft documents, assigned to one device
    pilot group. Read-only PLAN by default; writes only with -Apply.

.DESCRIPTION
    Learn ("Windows Hello for Business cloud Kerberos trust deployment guide",
    read 2026-12-05), Intune custom policy, PassportForWork CSP:
      ./Device/Vendor/MSFT/PassportForWork/{TenantId}/Policies/UsePassportForWork        bool True
      ./Device/Vendor/MSFT/PassportForWork/{TenantId}/Policies/UseCloudTrustForOnPremAuth bool True
      ./Device/Vendor/MSFT/PassportForWork/{TenantId}/Policies/RequireSecurityDevice      bool True
    "If the Use certificate for on-premises authentication policy is
    enabled, certificate trust takes precedence over cloud Kerberos trust":
    this profile never sets it, and the plan warns if another profile does.

    WHY A SCRIPT: Intune configuration profiles have no azuread / azurerm
    resource. Microsoft Entra Kerberos (the AzureADKerberos object in AD) is a
    DC-side step with an interactive cloud sign-in: runbook D04 step 3 and
    lab/scripts/dc/whfb/Test-EntraKerberosServer.ps1.

    NEEDS A WINDOWS DEVICE. This lab does not build one for this chapter: it
    uses the device that the device-compliance chapter chooses (the
    intune-vm module or a Windows evaluation VM on the owner's PC). ADR 0073.

.PARAMETER TenantId
    The workforce tenant id (it is part of each OMA-URI).

.PARAMETER PilotDeviceGroupId
    Entra group of the pilot device(s). The profile is assigned to it only.

.PARAMETER Apply
    Write. Without it the script prints the plan.

.PARAMETER OfflinePreview
    No tenant: print the profile body with a placeholder tenant id.

.EXAMPLE
    ./Set-WhfbCloudTrustPolicy.ps1 -OfflinePreview
    Connect-MgGraph -Scopes 'DeviceManagementConfiguration.ReadWrite.All','Group.Read.All'
    ./Set-WhfbCloudTrustPolicy.ps1 -TenantId <id> -PilotDeviceGroupId <id> -Apply
#>

#Requires -Version 7.0

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter()]
    [ValidatePattern('^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')]
    [string]$TenantId = '00000000-0000-0000-0000-000000000000',

    [Parameter()]
    [ValidatePattern('^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')]
    [string]$PilotDeviceGroupId = '00000000-0000-0000-0000-000000000000',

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
$Graph = 'https://graph.microsoft.com/v1.0'
$ProfileName = 'D04 - Windows Hello for Business, cloud Kerberos trust (pilot)'

function Get-DesiredProfile {
    # Pure. The custom profile with the three documented settings.
    param([Parameter(Mandatory)][string]$Tenant)
    $base = "./Device/Vendor/MSFT/PassportForWork/$Tenant/Policies"
    $setting = {
        param($name, $leaf)
        [ordered]@{ '@odata.type' = '#microsoft.graph.omaSettingBoolean'; displayName = $name; omaUri = "$base/$leaf"; value = $true }
    }
    return [ordered]@{
        '@odata.type' = '#microsoft.graph.windows10CustomConfiguration'
        displayName   = $ProfileName
        description   = 'Backlog D04 / ADR 0073. Learn: WHfB cloud Kerberos trust deployment guide (Intune custom policy).'
        omaSettings   = @(
            (& $setting 'Use Windows Hello for Business' 'UsePassportForWork'),
            (& $setting 'Use cloud trust for on-premises authentication' 'UseCloudTrustForOnPremAuth'),
            (& $setting 'Require a hardware security device' 'RequireSecurityDevice')
        )
    }
}

function Test-CertificateTrustSetting {
    # Pure. True when a profile sets UseCertificateForOnPremAuth (it would win over cloud trust).
    param($ConfigProfile)
    return [bool](@($ConfigProfile.omaSettings | Where-Object { $_.omaUri -match 'UseCertificateForOnPremAuth' -and "$($_.value)" -match 'true' }).Count)
}

if ($OfflinePreview) {
    Write-Console '== OFFLINE PREVIEW (placeholder tenant id) ==' -ForegroundColor Cyan
    (Get-DesiredProfile -Tenant $TenantId | ConvertTo-Json -Depth 6) | Write-Output
    return
}

$ctx = Get-MgContext
if ($null -eq $ctx) { throw 'Not signed in. Connect-MgGraph first (scopes in the header).' }
if ($ctx.TenantId -ne $TenantId) { throw "Signed in to $($ctx.TenantId), not $TenantId. The OMA-URIs carry the tenant id; refusing a mismatch." }

$profiles = (Invoke-MgGraphRequest -Method GET -Uri "$Graph/deviceManagement/deviceConfigurations?`$select=id,displayName").value
foreach ($p in $profiles) {
    if ($p.'@odata.type' -eq '#microsoft.graph.windows10CustomConfiguration') {
        $full = Invoke-MgGraphRequest -Method GET -Uri "$Graph/deviceManagement/deviceConfigurations/$($p.id)"
        if (Test-CertificateTrustSetting -ConfigProfile $full) { Write-Console "  WARNING: '$($p.displayName)' sets UseCertificateForOnPremAuth; certificate trust would win over cloud Kerberos trust." -ForegroundColor Yellow }
    }
}
$existing = @($profiles | Where-Object { $_.displayName -eq $ProfileName }) | Select-Object -First 1
Write-Console "  profile : $(if ($existing) { "keep '$ProfileName' ($($existing.id))" } else { "CREATE '$ProfileName'" })"
Write-Console "  assign  : group $PilotDeviceGroupId only"
if (-not $Apply) { Write-Console 'Plan only. Run again with -Apply to write.' -ForegroundColor Yellow; return }

if (-not $existing -and $PSCmdlet.ShouldProcess($ProfileName, 'Create Intune profile')) {
    $existing = Invoke-MgGraphRequest -Method POST -Uri "$Graph/deviceManagement/deviceConfigurations" -Body (Get-DesiredProfile -Tenant $TenantId | ConvertTo-Json -Depth 6) -ContentType 'application/json'
}
if ($PSCmdlet.ShouldProcess($PilotDeviceGroupId, 'Assign profile')) {
    $assign = @{ assignments = @(@{ target = @{ '@odata.type' = '#microsoft.graph.groupAssignmentTarget'; groupId = $PilotDeviceGroupId } }) } | ConvertTo-Json -Depth 6
    Invoke-MgGraphRequest -Method POST -Uri "$Graph/deviceManagement/deviceConfigurations/$($existing.id)/assign" -Body $assign -ContentType 'application/json' | Out-Null
}
Write-Console 'Done. Next: runbook D04 step 5 (sign in on the device, set up the PIN).' -ForegroundColor Green

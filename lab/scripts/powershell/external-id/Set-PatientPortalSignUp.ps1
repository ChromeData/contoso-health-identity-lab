<#
.SYNOPSIS
    Patient-portal sign-up in the EXTERNAL tenant: one custom attribute, a
    self-service sign-up and sign-in user flow with email one-time passcode,
    the portal app linked to it, and the sign-in page branding. Read-only
    PLAN by default; writes only with -Apply. Backlog D01, ADR 0070.

.DESCRIPTION
    WHY A SCRIPT: user flows (identity/authenticationEventsFlows), user-flow
    attributes and branding are Microsoft Graph objects with no azuread 3.10
    resource. lab/terraform/external-id makes the tenant and the app; this
    makes the rest, inside that tenant.

    WHAT IT WRITES (desired state; each object found by its display name)
      1. userFlowAttribute  "PreferredClinic" (string): the clinic a patient
         picks at sign-up. Stored as extension_<b2c-extensions-app>_PreferredClinic.
      2. authenticationEventsFlow (externalUsersSelfServiceSignUpEventsFlow)
         "Patient portal - sign up and sign in":
           identity provider  EmailOtpSignup-OAUTH (email + one-time passcode,
                              no password to steal or reset)
           sign-up            allowed
           collected          email (hidden, from the passcode step),
                              displayName, PreferredClinic (required)
           application        the portal app (-PortalAppId)
      3. organizationalBranding (default locale): background colour and the
         sign-in page text. A logo file is a separate upload (runbook D01).

    REFUSALS (exit 1, nothing written)
      * the signed-in tenant is not -ExternalTenantId: a user flow in the
        workforce tenant would be a different product;
      * the portal app is not found in that tenant;
      * an existing flow with the same name has a different identity
        provider list: it is reported, never silently rewritten.

    verify (check on the day, D01 step 4):
      * the identity provider id "EmailOtpSignup-OAUTH" (Learn's Graph page
        shows EmailPassword-OAUTH, Google-OAUTH, Facebook-OAUTH in examples);
      * that the PreferredClinic claim reaches the ID token only after it is
        added to the app's token configuration (portal step, D01 step 6).

.PARAMETER ExternalTenantId
    The external tenant's id (lab/terraform/external-id output).

.PARAMETER PortalAppId
    The portal app's client id (same output, portal_client_id).

.PARAMETER Apply
    Write. Without it the script prints the plan.

.PARAMETER OfflinePreview
    No tenant: print the desired JSON bodies with placeholder ids.

.EXAMPLE
    ./Set-PatientPortalSignUp.ps1 -OfflinePreview
    Connect-MgGraph -TenantId <external tenant id> -Scopes 'EventListener.ReadWrite.All','IdentityUserFlow.ReadWrite.All','Application.Read.All','Organization.ReadWrite.All'
    ./Set-PatientPortalSignUp.ps1 -ExternalTenantId <id> -PortalAppId <client id>          # plan
    ./Set-PatientPortalSignUp.ps1 -ExternalTenantId <id> -PortalAppId <client id> -Apply   # write
#>

#Requires -Version 7.0

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter()]
    [ValidatePattern('^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')]
    [string]$ExternalTenantId = '00000000-0000-0000-0000-000000000000',

    [Parameter()]
    [ValidatePattern('^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')]
    [string]$PortalAppId = '00000000-0000-0000-0000-000000000000',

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
$FlowName = 'Patient portal - sign up and sign in'
$AttributeName = 'PreferredClinic'
$IdentityProviderId = 'EmailOtpSignup-OAUTH'   # verify: see the header

function Get-DesiredAttribute {
    # Pure. The custom attribute collected at sign-up.
    return [ordered]@{
        displayName   = $AttributeName
        description   = 'The Contoso Health clinic the patient uses most (D01).'
        dataType      = 'string'
    }
}

function Get-DesiredFlow {
    # Pure. The sign-up and sign-in flow, given the attribute's full id and the app.
    param([Parameter(Mandatory)][string]$AttributeId, [Parameter(Mandatory)][string]$AppId)
    return [ordered]@{
        '@odata.type'                    = '#microsoft.graph.externalUsersSelfServiceSignUpEventsFlow'
        displayName                      = $FlowName
        description                      = 'D01 / ADR 0070: email one-time passcode, sign-up allowed, preferred clinic collected.'
        conditions                       = [ordered]@{ applications = [ordered]@{ includeApplications = @([ordered]@{ appId = $AppId }) } }
        onAuthenticationMethodLoadStart  = [ordered]@{
            '@odata.type'     = '#microsoft.graph.onAuthenticationMethodLoadStartExternalUsersSelfServiceSignUp'
            identityProviders = @([ordered]@{ id = $IdentityProviderId })
        }
        onInteractiveAuthFlowStart       = [ordered]@{
            '@odata.type'   = '#microsoft.graph.onInteractiveAuthFlowStartExternalUsersSelfServiceSignUp'
            isSignUpAllowed = $true
        }
        onAttributeCollection            = [ordered]@{
            '@odata.type'           = '#microsoft.graph.onAttributeCollectionExternalUsersSelfServiceSignUp'
            attributes              = @(
                [ordered]@{ id = 'email'; displayName = 'Email Address'; userFlowAttributeType = 'builtIn'; dataType = 'string' },
                [ordered]@{ id = 'displayName'; displayName = 'Display Name'; userFlowAttributeType = 'builtIn'; dataType = 'string' },
                [ordered]@{ id = $AttributeId; displayName = 'Preferred clinic'; userFlowAttributeType = 'custom'; dataType = 'string' }
            )
            attributeCollectionPage = [ordered]@{
                views = @([ordered]@{
                        inputs = @(
                            [ordered]@{ attribute = 'email'; label = 'Email Address'; inputType = 'text'; hidden = $true; editable = $false; writeToDirectory = $true; required = $true },
                            [ordered]@{ attribute = 'displayName'; label = 'Your name'; inputType = 'text'; hidden = $false; editable = $true; writeToDirectory = $true; required = $true },
                            [ordered]@{ attribute = $AttributeId; label = 'Preferred clinic'; inputType = 'text'; hidden = $false; editable = $true; writeToDirectory = $true; required = $true }
                        )
                    })
            }
        }
    }
}

function Get-DesiredBranding {
    # Pure. Default-locale branding of the sign-in page.
    return [ordered]@{
        backgroundColor = '#0B5CAB'
        signInPageText  = 'Contoso Health patient portal (lab). Sign in or create an account with your email.'
        usernameHintText = 'you@example.com'
    }
}

function Test-FlowProvidersMatch {
    # Pure. True when an existing flow uses exactly our identity provider list.
    param($ExistingFlow)
    $ids = @($ExistingFlow.onAuthenticationMethodLoadStart.identityProviders | ForEach-Object { $_.id })
    return ($ids.Count -eq 1 -and $ids[0] -eq $IdentityProviderId)
}

if ($OfflinePreview) {
    Write-Console '== OFFLINE PREVIEW (placeholder ids, no tenant) ==' -ForegroundColor Cyan
    Write-Console '-- user flow attribute --'
    (Get-DesiredAttribute | ConvertTo-Json -Depth 5) | Write-Output
    Write-Console '-- user flow --'
    (Get-DesiredFlow -AttributeId "extension_00000000000000000000000000000000_$AttributeName" -AppId $PortalAppId | ConvertTo-Json -Depth 12) | Write-Output
    Write-Console '-- branding --'
    (Get-DesiredBranding | ConvertTo-Json -Depth 5) | Write-Output
    return
}

# --- Online: read everything first, then write ------------------------------
$ctx = Get-MgContext
if ($null -eq $ctx) { throw 'Not signed in. Connect-MgGraph -TenantId <external tenant id> first (scopes in the header).' }
if ($ctx.TenantId -ne $ExternalTenantId) {
    throw "Signed in to tenant $($ctx.TenantId), not the external tenant $ExternalTenantId. Refusing: the workforce tenant must never get a customer user flow."
}

$apps = (Invoke-MgGraphRequest -Method GET -Uri "$Graph/applications?`$filter=appId eq '$PortalAppId'&`$select=id,appId,displayName").value
if (@($apps).Count -ne 1) { throw "Portal app $PortalAppId not found in the external tenant (run lab/terraform/external-id phase 2 first)." }

$attrs = (Invoke-MgGraphRequest -Method GET -Uri "$Graph/identity/userFlowAttributes").value
$attr = @($attrs | Where-Object { $_.displayName -eq $AttributeName }) | Select-Object -First 1

$flows = (Invoke-MgGraphRequest -Method GET -Uri "$Graph/identity/authenticationEventsFlows").value
$flow = @($flows | Where-Object { $_.displayName -eq $FlowName }) | Select-Object -First 1
if ($flow -and -not (Test-FlowProvidersMatch -ExistingFlow $flow)) {
    throw "A flow named '$FlowName' exists with a different identity provider list. Review it in the portal; this script does not rewrite it."
}

$plan = [System.Collections.Generic.List[string]]::new()
if (-not $attr) { $plan.Add("CREATE user flow attribute $AttributeName") } else { $plan.Add("keep user flow attribute $AttributeName ($($attr.id))") }
if (-not $flow) { $plan.Add("CREATE user flow '$FlowName' linked to $PortalAppId") } else { $plan.Add("keep user flow '$FlowName' ($($flow.id))") }
$plan.Add('SET default branding (background colour, sign-in text)')
$plan | ForEach-Object { Write-Console "  $_" }

if (-not $Apply) { Write-Console 'Plan only. Run again with -Apply to write.' -ForegroundColor Yellow; return }

if (-not $attr -and $PSCmdlet.ShouldProcess($AttributeName, 'Create user flow attribute')) {
    $attr = Invoke-MgGraphRequest -Method POST -Uri "$Graph/identity/userFlowAttributes" -Body (Get-DesiredAttribute | ConvertTo-Json -Depth 5) -ContentType 'application/json'
}
if (-not $flow -and $PSCmdlet.ShouldProcess($FlowName, 'Create user flow')) {
    $body = Get-DesiredFlow -AttributeId $attr.id -AppId $PortalAppId | ConvertTo-Json -Depth 12
    $flow = Invoke-MgGraphRequest -Method POST -Uri "$Graph/identity/authenticationEventsFlows" -Body $body -ContentType 'application/json'
}
if ($PSCmdlet.ShouldProcess('default branding', 'Set')) {
    $org = (Invoke-MgGraphRequest -Method GET -Uri "$Graph/organization?`$select=id").value[0]
    Invoke-MgGraphRequest -Method PATCH -Uri "$Graph/organization/$($org.id)/branding" -Headers @{ 'Accept-Language' = '0' } `
        -Body (Get-DesiredBranding | ConvertTo-Json -Depth 5) -ContentType 'application/json' | Out-Null
}
Write-Console "Done. Flow: $($flow.id). Next: runbook D01 step 6 (token claim) and step 7 (sign up as a patient)." -ForegroundColor Green

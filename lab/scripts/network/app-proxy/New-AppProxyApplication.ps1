<#
.SYNOPSIS
    Backlog chapter N03 (ADR 0062), step 3 of 3. Publishes Clinical Handbook
    through Microsoft Entra application proxy with Microsoft Graph: Entra
    pre-authentication, Kerberos SSO to the back end, admin consent for
    User.Read, and assignment to one group. Prints the appId for CA070.

.DESCRIPTION
    The calls are Learn's own sequence, "Configure application proxy using
    Microsoft Graph APIs" (ms.date 2024-05-20, read 2026-12-05):
      1. POST v1.0 /applicationTemplates/8adf8e6e-67b2-4cf2-a259-e3dc5476c621/instantiate
      2. PATCH v1.0 /applications/{id}  identifierUris, web.redirectUris, homePageUrl
      3. PATCH beta /applications/{id}  onPremisesPublishing (beta only)
      4. PATCH beta /applications/{id}  onPremisesPublishing.singleSignOnSettings (KCD)
      5. POST v1.0 /oauth2PermissionGrants  User.Read, admin consent. Learn,
         "Add an on-premises application...": from 2026-06-30 application
         proxy no longer grants it automatically for NEW apps.
      6. POST v1.0 /servicePrincipals/{id}/appRoleAssignedTo  the group.
    Terraform cannot do steps 3-4 (the azuread provider has no
    onPremisesPublishing), so this is a script, like the lab's other
    post-apply Graph steps.

    Who runs it: a person signed in with Connect-MgGraph as Application
    Administrator (scopes Application.ReadWrite.All,
    DelegatedPermissionGrant.ReadWrite.All, AppRoleAssignment.ReadWrite.All).
    The connector group is left as "Default" (one connector, APP01).

    -WhatIf prints every request body and makes no call.

.EXAMPLE
    ./New-AppProxyApplication.ps1 -InternalUrl http://app01.corp.contosohealthlab.com/ `
        -ExternalUrl https://clinicalhandbook-contosohealthlab.msappproxy.net/ `
        -KerberosSpn HTTP/app01.corp.contosohealthlab.com -GroupObjectId <App-ClinicalHandbook id> -WhatIf
#>
#Requires -Version 7.0
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [string] $InternalUrl,
    [Parameter(Mandatory)] [string] $ExternalUrl,
    [Parameter(Mandatory)] [string] $KerberosSpn,
    [Parameter(Mandatory)] [string] $GroupObjectId,
    [string] $DisplayName = 'Clinical Handbook'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:OnPremTemplateId = '8adf8e6e-67b2-4cf2-a259-e3dc5476c621'   # Learn: the on-premises app template
$script:GraphAppId       = '00000003-0000-0000-c000-000000000000'
$script:DefaultAccessId  = '18d14569-c3bd-439b-9a66-3a2aee01d14f'   # app role in Learn's assignment example; check on the day

function Test-PublishingUrls {
    param([string] $InternalUrl, [string] $ExternalUrl)
    # Learn: URLs start with http or https and end with "/"; a domain name,
    # not an IP address. External: https and *.msappproxy.net unless a
    # custom domain (not in this lab).
    $problems = @()
    if ($InternalUrl -notmatch '^https?://[a-z0-9][a-z0-9.-]*[a-z0-9](:\d+)?/.*$') { $problems += "InternalUrl must be http(s)://<host name>/ ending in '/'" }
    if ($InternalUrl -match '^https?://\d{1,3}(\.\d{1,3}){3}') { $problems += 'InternalUrl must use a host name, not an IP address (Kerberos needs the name)' }
    if ($ExternalUrl -notmatch '^https://[a-z0-9-]+\.msappproxy\.net/$') { $problems += "ExternalUrl must be https://<name>.msappproxy.net/ (the lab uses the default domain)" }
    $problems
}

function Get-UriPatchBody {
    param([string] $AppId, [string] $ExternalUrl)
    @{
        identifierUris = @("api://$AppId")
        web            = @{ redirectUris = @($ExternalUrl); homePageUrl = $ExternalUrl }
    }
}

function Get-OnPremPublishingBody {
    param([string] $InternalUrl, [string] $ExternalUrl)
    @{
        onPremisesPublishing = @{
            # Entra pre-authentication: the request never reaches the
            # connector without a valid Entra token, so Conditional Access
            # (CA070) runs before any packet touches APP01.
            externalAuthenticationType    = 'aadPreAuthentication'
            internalUrl                   = $InternalUrl
            externalUrl                   = $ExternalUrl
            isHttpOnlyCookieEnabled       = $true
            isSecureCookieEnabled         = $true
            isPersistentCookieEnabled     = $false
            isOnPremPublishingEnabled     = $true
            isTranslateHostHeaderEnabled  = $true
            isTranslateLinksInBodyEnabled = $false
        }
    }
}

function Get-KerberosSsoBody {
    param([string] $KerberosSpn)
    @{
        onPremisesPublishing = @{
            singleSignOnSettings = @{
                singleSignOnMode       = 'onPremisesKerberos'
                kerberosSignOnSettings = @{
                    kerberosServicePrincipalName       = $KerberosSpn
                    kerberosSignOnMappingAttributeType = 'userPrincipalName'
                }
            }
        }
    }
}

function Get-ConsentBody {
    param([string] $ClientSpId, [string] $GraphSpId)
    @{ clientId = $ClientSpId; consentType = 'AllPrincipals'; resourceId = $GraphSpId; scope = 'User.Read' }
}

function Get-GroupAssignmentBody {
    param([string] $GroupObjectId, [string] $ResourceSpId)
    @{ principalId = $GroupObjectId; principalType = 'Group'; resourceId = $ResourceSpId; appRoleId = $script:DefaultAccessId }
}

if ($MyInvocation.InvocationName -eq '.') { return }

$bad = Test-PublishingUrls -InternalUrl $InternalUrl -ExternalUrl $ExternalUrl
if ($bad) { throw ($bad -join '; ') }
if ($KerberosSpn -notmatch '^HTTP/[A-Za-z0-9.-]+$') { throw 'KerberosSpn must be HTTP/<host> (the SPN 10-Prepare-App01-OnDc.ps1 delegated to)' }

function Invoke-Step {
    param([string] $What, [string] $Method, [string] $Uri, $Body)
    $json = if ($null -ne $Body) { $Body | ConvertTo-Json -Depth 8 -Compress } else { '' }
    if (-not $PSCmdlet.ShouldProcess($Uri, "$Method ($What)")) {
        Write-Output "WHATIF  $Method $Uri  $json"
        return $null
    }
    Invoke-MgGraphRequest -Method $Method -Uri $Uri -Body $json -ContentType 'application/json' -OutputType PSObject
}

$created = Invoke-Step 'instantiate the on-premises app template' POST "https://graph.microsoft.com/v1.0/applicationTemplates/$script:OnPremTemplateId/instantiate" @{ displayName = $DisplayName }
$appObjectId = if ($created) { $created.application.id } else { '<application-object-id>' }
$appId       = if ($created) { $created.application.appId } else { '<appId>' }
$spId        = if ($created) { $created.servicePrincipal.id } else { '<servicePrincipal-id>' }
if ($created) { Start-Sleep -Seconds 20 }   # Learn's examples wait for replication before the next PATCH

Invoke-Step 'URIs' PATCH "https://graph.microsoft.com/v1.0/applications/$appObjectId" (Get-UriPatchBody -AppId $appId -ExternalUrl $ExternalUrl) | Out-Null
Invoke-Step 'onPremisesPublishing (beta)' PATCH "https://graph.microsoft.com/beta/applications/$appObjectId" (Get-OnPremPublishingBody -InternalUrl $InternalUrl -ExternalUrl $ExternalUrl) | Out-Null
Invoke-Step 'Kerberos SSO (beta)' PATCH "https://graph.microsoft.com/beta/applications/$appObjectId" (Get-KerberosSsoBody -KerberosSpn $KerberosSpn) | Out-Null

$graphSp = if ($created) { (Invoke-MgGraphRequest -Method GET -Uri "https://graph.microsoft.com/v1.0/servicePrincipals(appId='$script:GraphAppId')" -OutputType PSObject).id } else { '<graph-sp-id>' }
Invoke-Step 'admin consent User.Read' POST 'https://graph.microsoft.com/v1.0/oauth2PermissionGrants' (Get-ConsentBody -ClientSpId $spId -GraphSpId $graphSp) | Out-Null
Invoke-Step 'assign the group' POST "https://graph.microsoft.com/v1.0/servicePrincipals/$spId/appRoleAssignedTo" (Get-GroupAssignmentBody -GroupObjectId $GroupObjectId -ResourceSpId $spId) | Out-Null

Write-Output "appId=$appId   (put it in net_ca070_app_id for CA070)"

#!/usr/bin/env pwsh

<#
.SYNOPSIS
    Sets up Azure AD app registrations for PixieDust PWA with PKCE flow
.DESCRIPTION
    Creates two app registrations:
    1. API App - Backend API that validates tokens
    2. Client App - Blazor PWA (SPA) that acquires tokens using PKCE
.NOTES
    Requires Azure CLI and appropriate permissions to create app registrations
#>

param(
    [string]$ApiDisplayName = "PixieDust-API",
    [string]$ClientDisplayName = "PixieDust-Client",
    [string]$RedirectUri = "https://localhost:5001/authentication/login-callback"
)

Write-Host "╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║   PixieDust - Azure AD Setup for PKCE Flow                 ║" -ForegroundColor Cyan
Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

# Check if Azure CLI is installed
try {
    $azVersion = az version --output json 2>$null | ConvertFrom-Json
    Write-Host "✓ Azure CLI detected: $($azVersion.'azure-cli')" -ForegroundColor Green
} catch {
    Write-Host "✗ Azure CLI is not installed or not in PATH" -ForegroundColor Red
    Write-Host "  Please install from: https://docs.microsoft.com/cli/azure/install-azure-cli" -ForegroundColor Yellow
    exit 1
}

# Check if logged in
Write-Host ""
Write-Host "Checking Azure CLI authentication..." -ForegroundColor Yellow
$account = az account show 2>$null | ConvertFrom-Json

if (-not $account) {
    Write-Host "✗ Not logged in to Azure CLI" -ForegroundColor Red
    Write-Host "  Initiating login..." -ForegroundColor Yellow
    az login
    $account = az account show | ConvertFrom-Json
}

if ($account) {
    Write-Host "✓ Logged in as: $($account.user.name)" -ForegroundColor Green
    Write-Host "  Subscription: $($account.name)" -ForegroundColor Gray
    Write-Host "  Tenant ID: $($account.tenantId)" -ForegroundColor Gray
} else {
    Write-Host "✗ Login failed" -ForegroundColor Red
    exit 1
}

$tenantId = $account.tenantId

Write-Host ""
Write-Host "════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host " Step 1: Creating API App Registration" -ForegroundColor Cyan
Write-Host "════════════════════════════════════════════════════════════" -ForegroundColor Cyan

# Check if API app already exists
$existingApiApp = az ad app list --display-name $ApiDisplayName --query "[0]" 2>$null | ConvertFrom-Json

if ($existingApiApp) {
    Write-Host "⚠ API app '$ApiDisplayName' already exists" -ForegroundColor Yellow
    Write-Host "  App ID: $($existingApiApp.appId)" -ForegroundColor Gray
    $useExisting = Read-Host "Use existing app? (Y/n)"
    
    if ($useExisting -eq "" -or $useExisting -eq "Y" -or $useExisting -eq "y") {
        $apiAppId = $existingApiApp.appId
        $apiObjectId = $existingApiApp.id
        Write-Host "✓ Using existing API app" -ForegroundColor Green
    } else {
        Write-Host "Please delete the existing app or use a different name" -ForegroundColor Yellow
        exit 1
    }
} else {
    Write-Host "Creating API app registration..." -ForegroundColor Yellow
    
    # Create API app registration
    $apiApp = az ad app create `
        --display-name $ApiDisplayName `
        --sign-in-audience "AzureADMyOrg" `
        --query "{appId:appId, id:id}" `
        --output json | ConvertFrom-Json
    
    $apiAppId = $apiApp.appId
    $apiObjectId = $apiApp.id
    
    Write-Host "✓ API app created" -ForegroundColor Green
    Write-Host "  App ID: $apiAppId" -ForegroundColor Gray
}

# Generate a new GUID for the scope ID
$scopeId = [System.Guid]::NewGuid().ToString()

# Use GUID-based Application ID URI for reliability
$ApiIdentifierUri = "api://$apiAppId"

Write-Host ""
Write-Host "Configuring API Application ID URI and scope (access_as_user)..." -ForegroundColor Yellow

# Build Graph patch for API: set identifierUris and expose access_as_user scope
$apiPatchObject = [ordered]@{
    identifierUris = @($ApiIdentifierUri)
    api = [ordered]@{
        requestedAccessTokenVersion = 2
        oauth2PermissionScopes     = @(
            [ordered]@{
                adminConsentDescription  = "Allow the application to access the PixieDust API on behalf of the signed-in user."
                adminConsentDisplayName  = "Access PixieDust API"
                id                       = $scopeId
                isEnabled                = $true
                type                     = "User"
                userConsentDescription   = "Allow the application to access the PixieDust API on your behalf."
                userConsentDisplayName   = "Access PixieDust API"
                value                    = "access_as_user"
            }
        )
    }
} | ConvertTo-Json -Depth 6

az rest --method PATCH `
    --uri "https://graph.microsoft.com/v1.0/applications/$apiObjectId" `
    --headers "Content-Type=application/json" `
    --body $apiPatchObject 2>$null | Out-Null

Write-Host "✓ API identifier URI and scope configured" -ForegroundColor Green
Write-Host "  Identifier URI: $ApiIdentifierUri" -ForegroundColor Gray
Write-Host "  Scope: $ApiIdentifierUri/access_as_user" -ForegroundColor Gray

Write-Host ""
Write-Host "════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host " Step 2: Creating Client App Registration (SPA)" -ForegroundColor Cyan
Write-Host "════════════════════════════════════════════════════════════" -ForegroundColor Cyan

# Check if client app already exists
$existingClientApp = az ad app list --display-name $ClientDisplayName --query "[0]" 2>$null | ConvertFrom-Json

if ($existingClientApp) {
    Write-Host "⚠ Client app '$ClientDisplayName' already exists" -ForegroundColor Yellow
    Write-Host "  App ID: $($existingClientApp.appId)" -ForegroundColor Gray
    $useExisting = Read-Host "Use existing app? (Y/n)"
    
    if ($useExisting -eq "" -or $useExisting -eq "Y" -or $useExisting -eq "y") {
        $clientAppId = $existingClientApp.appId
        $clientObjectId = $existingClientApp.id
        Write-Host "✓ Using existing client app" -ForegroundColor Green
    } else {
        Write-Host "Please delete the existing app or use a different name" -ForegroundColor Yellow
        exit 1
    }
} else {
    Write-Host "Creating client app registration..." -ForegroundColor Yellow
    
    # Create client app registration
    $clientApp = az ad app create `
        --display-name $ClientDisplayName `
        --sign-in-audience "AzureADMyOrg" `
        --query "{appId:appId, id:id}" `
        --output json | ConvertFrom-Json
    
    $clientAppId = $clientApp.appId
    $clientObjectId = $clientApp.id
    
    Write-Host "✓ Client app created" -ForegroundColor Green
    Write-Host "  App ID: $clientAppId" -ForegroundColor Gray
}

Write-Host ""
Write-Host "Configuring SPA platform and redirect URIs..." -ForegroundColor Yellow

# Configure SPA platform with redirect URIs via Microsoft Graph (idempotent)
$spaPatchObject = [ordered]@{
    spa = [ordered]@{
        redirectUris = @(
            "$RedirectUri",
            "https://localhost:5001/authentication/logout-callback"
        )
    }
} | ConvertTo-Json -Depth 4

az rest --method PATCH `
    --uri "https://graph.microsoft.com/v1.0/applications/$clientObjectId" `
    --headers "Content-Type=application/json" `
    --body $spaPatchObject 2>$null | Out-Null

# Enable ID/Access token issuance (Web implicit settings) using Azure CLI as a convenience
az ad app update --id $clientObjectId `
    --enable-access-token-issuance true `
    --enable-id-token-issuance true 2>$null

Write-Host "✓ SPA platform configured" -ForegroundColor Green
Write-Host "  Redirect URI: $RedirectUri" -ForegroundColor Gray
Write-Host "  PKCE: Enabled (default for SPA)" -ForegroundColor Gray

Write-Host ""
Write-Host "════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host " Step 3: Creating Service Principals" -ForegroundColor Cyan
Write-Host "════════════════════════════════════════════════════════════" -ForegroundColor Cyan

Write-Host "Checking Service Principal for API app..." -ForegroundColor Yellow
$apiSpExists = az ad sp show --id $apiAppId 2>$null
if (-not $apiSpExists) {
    Write-Host "Creating Service Principal for API app..." -ForegroundColor Yellow
    az ad sp create --id $apiAppId 2>$null | Out-Null
    Write-Host "✓ Service Principal created for API" -ForegroundColor Green
} else {
    Write-Host "✓ Service Principal already exists for API" -ForegroundColor Green
}

Write-Host "Checking Service Principal for Client app..." -ForegroundColor Yellow
$clientSpExists = az ad sp show --id $clientAppId 2>$null
if (-not $clientSpExists) {
    Write-Host "Creating Service Principal for Client app..." -ForegroundColor Yellow
    az ad sp create --id $clientAppId 2>$null | Out-Null
    Write-Host "✓ Service Principal created for Client" -ForegroundColor Green
} else {
    Write-Host "✓ Service Principal already exists for Client" -ForegroundColor Green
}

Write-Host ""
Write-Host "════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host " Step 4: Granting API Permissions" -ForegroundColor Cyan
Write-Host "════════════════════════════════════════════════════════════" -ForegroundColor Cyan

Write-Host "Adding API permission to client app..." -ForegroundColor Yellow

# Determine scope ID (reuse existing if present)
$existingScopeId = az ad app show --id $apiAppId --query "api.oauth2PermissionScopes[?value=='access_as_user'].id | [0]" -o tsv 2>$null
if (-not $existingScopeId -or $existingScopeId -eq "") {
    $existingScopeId = $scopeId
}

# Grant API permission for the access_as_user scope
az ad app permission add `
    --id $clientObjectId `
    --api $apiAppId `
    --api-permissions "$existingScopeId=Scope" 2>$null

Write-Host "✓ API permission added" -ForegroundColor Green

Write-Host ""
Write-Host "Granting admin consent..." -ForegroundColor Yellow

# Use permission grant instead of admin-consent for delegated permissions (more reliable)
try {
    az ad app permission grant `
        --id $clientAppId `
        --api $apiAppId `
        --scope "access_as_user" 2>$null | Out-Null
    Write-Host "✓ Permission granted (user consent)" -ForegroundColor Green
    
    # Also try admin consent (may require admin privileges)
    try {
        az ad app permission admin-consent --id $clientObjectId 2>$null
        Write-Host "✓ Admin consent granted" -ForegroundColor Green
    } catch {
        Write-Host "⚠ Could not grant admin consent automatically" -ForegroundColor Yellow
        Write-Host "  User consent is sufficient for PKCE flow" -ForegroundColor Gray
        Write-Host "  Or run: az ad app permission admin-consent --id $clientObjectId" -ForegroundColor Gray
    }
} catch {
    Write-Host "⚠ Could not grant permissions automatically" -ForegroundColor Yellow
    Write-Host "  You may need to grant consent manually in the Azure Portal" -ForegroundColor Gray
}

Write-Host ""
Write-Host "════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host " Setup Complete! " -ForegroundColor Cyan
Write-Host "════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

# Display configuration summary
Write-Host "📋 Configuration Summary:" -ForegroundColor Green
Write-Host "─────────────────────────────────────────────────────────────"
Write-Host ""
Write-Host "Tenant ID:        " -NoNewline -ForegroundColor Gray
Write-Host $tenantId -ForegroundColor White
Write-Host ""
Write-Host "API App:          " -NoNewline -ForegroundColor Gray
Write-Host $ApiDisplayName -ForegroundColor White
Write-Host "  App ID:         " -NoNewline -ForegroundColor Gray
Write-Host $apiAppId -ForegroundColor White
Write-Host "  Identifier URI: " -NoNewline -ForegroundColor Gray
Write-Host $ApiIdentifierUri -ForegroundColor White
Write-Host "  Scope:          " -NoNewline -ForegroundColor Gray
Write-Host "$ApiIdentifierUri/access_as_user" -ForegroundColor White
Write-Host ""
Write-Host "Client App:       " -NoNewline -ForegroundColor Gray
Write-Host $ClientDisplayName -ForegroundColor White
Write-Host "  App ID:         " -NoNewline -ForegroundColor Gray
Write-Host $clientAppId -ForegroundColor White
Write-Host "  Platform:       " -NoNewline -ForegroundColor Gray
Write-Host "SPA (PKCE enabled)" -ForegroundColor White
Write-Host "  Redirect URI:   " -NoNewline -ForegroundColor Gray
Write-Host $RedirectUri -ForegroundColor White
Write-Host ""

# Create .env file
$envFile = Join-Path (Split-Path $PSScriptRoot -Parent) ".env"
$envContent = @"
# Azure AD Configuration - Generated on $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")

# Your Azure AD Tenant ID
AZURE_AD_TENANT_ID=$tenantId

# Client App ID (Blazor PWA)
AZURE_AD_CLIENT_ID=$clientAppId

# API App ID (ASP.NET Core API)
AZURE_AD_API_CLIENT_ID=$apiAppId

# API Scopes
AZURE_AD_SCOPES=$ApiIdentifierUri/access_as_user

# Azure AD Instance
AZURE_AD_INSTANCE=https://login.microsoftonline.com/

# Local Development URLs
API_BASE_URL=https://localhost:5000
CLIENT_BASE_URL=https://localhost:5001
"@

$envContent | Out-File -FilePath $envFile -Encoding UTF8 -Force

Write-Host "✓ Configuration saved to .env file" -ForegroundColor Green
Write-Host ""

Write-Host "─────────────────────────────────────────────────────────────"
Write-Host ""
Write-Host "Next Steps:" -ForegroundColor Yellow
Write-Host "1. Review the .env file in the project root" -ForegroundColor White
Write-Host "2. Update your API's appsettings.Development.json with these values" -ForegroundColor White
Write-Host "3. Update your Blazor PWA's wwwroot/appsettings.json with these values" -ForegroundColor White
Write-Host "4. Run the API and Blazor PWA locally to test" -ForegroundColor White
Write-Host ""
Write-Host "For detailed instructions, see the README.md" -ForegroundColor Gray
Write-Host ""

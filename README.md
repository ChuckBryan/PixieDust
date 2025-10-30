# PixieDust

A Blazor WebAssembly Progressive Web App (PWA) with Azure AD authentication using the PKCE flow, backed by a simple ASP.NET Core API.

## Overview

This project demonstrates:
- **Blazor WebAssembly PWA** with offline capabilities
- **Azure AD authentication** using MSAL.js and PKCE flow (no client secrets!)
- **ASP.NET Core API** with JWT Bearer token validation
- **Azure CLI configuration** for app registrations (no portal required)
- **Local development** setup for end-to-end testing

## Architecture

```
┌─────────────────────────┐
│  Blazor WASM PWA        │
│  (SPA - Public Client)  │
│  - MSAL.js              │
│  - PKCE Flow            │
└──────────┬──────────────┘
           │ 1. User logs in
           │ 2. Gets access token
           ▼
┌─────────────────────────┐
│   Azure AD              │
│   - App Registration    │
│   - Token Issuer        │
└──────────┬──────────────┘
           │ 3. Token validated
           ▼
┌─────────────────────────┐
│  ASP.NET Core API       │
│  - JWT Bearer Auth      │
│  - Protected Endpoints  │
└─────────────────────────┘
```

## Prerequisites

- [.NET 8.0 SDK](https://dotnet.microsoft.com/download/dotnet/8.0) or later
- [Azure CLI](https://docs.microsoft.com/cli/azure/install-azure-cli)
- Azure subscription with permissions to create app registrations
- PowerShell (Windows) or Bash (Linux/macOS)

## Project Structure

```
PixieDust/
├── scripts/
│   └── setup-azure-ad.ps1          # Azure CLI automation script
├── src/
│   ├── PixieDust.Api/              # ASP.NET Core API
│   │   ├── Controllers/
│   │   ├── Program.cs
│   │   └── appsettings.json
│   └── PixieDust.BlazorPwa/        # Blazor WASM PWA
│       ├── Pages/
│       ├── Services/
│       ├── Program.cs
│       └── wwwroot/
├── .env.example                     # Template for Azure AD configuration
├── .gitignore
└── README.md
```

## Setup Instructions

### Step 1: Azure AD App Registration

You'll need to create two app registrations in Azure AD:
1. **API App** - The backend API that validates tokens
2. **Client App** - The Blazor PWA that acquires tokens

#### Using Azure CLI (Automated)

Run the provided PowerShell script:

```powershell
cd scripts
.\setup-azure-ad.ps1
```

This script will:
- Create the API app registration
- Expose an API scope (`api://{api-app-id}/access_as_user`)
- Create the Client app registration (SPA platform)
- Configure redirect URIs for local development
- Grant API permissions
- Output the configuration values you need

#### Manual Azure CLI Commands

If you prefer to run commands manually, see the [Azure AD Setup Guide](#azure-ad-setup-detailed).

### Step 2: Configure Environment Variables

Copy the `.env.example` file to `.env` and fill in your Azure AD values:

```bash
cp .env.example .env
```

Edit `.env` with the output from the Azure CLI script:

```env
# Azure AD Configuration
AZURE_AD_TENANT_ID=your-tenant-id
AZURE_AD_CLIENT_ID=your-client-app-id
AZURE_AD_API_CLIENT_ID=your-api-app-id
AZURE_AD_SCOPES=api://your-api-app-id/access_as_user
```

### Step 3: Configure the API

Update `src/PixieDust.Api/appsettings.Development.json`:

```json
{
  "AzureAd": {
    "Instance": "https://login.microsoftonline.com/",
    "TenantId": "your-tenant-id",
    "ClientId": "your-api-app-id",
    "Audience": "api://your-api-app-id"
  }
}
```

### Step 4: Configure the Blazor PWA

Update `src/PixieDust.BlazorPwa/wwwroot/appsettings.json`:

```json
{
  "AzureAd": {
    "Authority": "https://login.microsoftonline.com/your-tenant-id",
    "ClientId": "your-client-app-id",
    "ValidateAuthority": true
  },
  "Api": {
    "BaseUrl": "https://localhost:5000",
    "Scopes": [
      "api://your-api-app-id/access_as_user"
    ]
  }
}
```

### Step 5: Run Locally

#### Terminal 1 - Run the API

```powershell
cd src/PixieDust.Api
dotnet run
```

API will be available at: `https://localhost:5000`

#### Terminal 2 - Run the Blazor PWA

```powershell
cd src/PixieDust.BlazorPwa
dotnet run
```

PWA will be available at: `https://localhost:5001`

### Step 6: Test the Application

1. Navigate to `https://localhost:5001`
2. Click the **Login** button
3. Sign in with your Azure AD account
4. Navigate to a protected page
5. Click **Call API** to test the authenticated API call
6. Verify the response is returned successfully

## Authentication Flow (PKCE)

1. User clicks "Login" in Blazor PWA
2. MSAL.js redirects to Azure AD with a code challenge (PKCE)
3. User authenticates with Azure AD
4. Azure AD redirects back with an authorization code
5. MSAL.js exchanges the code for an access token (using code verifier)
6. Blazor app stores the token and uses it for API calls
7. API validates the JWT token on each request

**Why PKCE?**
- No client secret needed (secure for SPAs)
- Protection against authorization code interception
- Recommended by OAuth 2.0 best practices

## Key Files

### API
- `Program.cs` - Configures JWT Bearer authentication and CORS
- `Controllers/WeatherController.cs` - Protected API endpoint example

### Blazor PWA
- `Program.cs` - Configures MSAL authentication
- `Pages/Authentication.razor` - Handles login/logout callbacks
- `Services/ApiService.cs` - Service to call the API with tokens

## Troubleshooting

### "AADSTS50011: The redirect URI specified in the request does not match"
- Verify the redirect URI in Azure AD matches exactly: `https://localhost:5001/authentication/login-callback`
- Check for trailing slashes and http vs https

### "AADSTS65001: The user or administrator has not consented"
- Run the consent script: `.\scripts\grant-admin-consent.ps1`
- Or manually grant consent in the Azure Portal

### "CORS error when calling API"
- Ensure the API has CORS configured for `https://localhost:5001`
- Check that both apps are running on HTTPS

### "Token validation fails"
- Verify the API's `TenantId` and `ClientId` match the API app registration
- Check that the `Audience` is set correctly (`api://your-api-app-id`)

## Blazor PWA authentication: what we fixed to make it work ✅

This is a concise checklist of the changes that made the end-to-end sign-in, API call, and sign-out flow work reliably in local dev.

1) Lock ports to match Azure AD redirects
- `PixieDust.BlazorPwa/Properties/launchSettings.json`: `https://localhost:5001`
- `PixieDust.Api/Properties/launchSettings.json`: `https://localhost:5000`
- Azure AD SPA Redirect URIs: add both
  - `https://localhost:5001/authentication/login-callback`
  - `https://localhost:5001/authentication/logout-callback`

2) Use GUID-based Application ID URI for the API
- Set the API app's Application ID URI to `api://{api-app-id}` (not a friendly name)
- Scope: `access_as_user` → full scope string is `api://{api-app-id}/access_as_user`
- Our setup script patches this via Microsoft Graph and creates Service Principals for both apps

3) Ensure tokens are requested with the correct scope in the client
- `src/PixieDust.BlazorPwa/Program.cs`: bind scopes from configuration
- `src/PixieDust.BlazorPwa/Services/ApiService.cs`: request tokens with
  `RequestAccessToken(new AccessTokenRequestOptions { Scopes = _apiScopes })`

4) Include the MSAL JS bootstrap script
- `src/PixieDust.BlazorPwa/wwwroot/index.html` must include:
  `<script src="_content/Microsoft.Authentication.WebAssembly.Msal/AuthenticationService.js"></script>`

5) API audience validation alignment
- `src/PixieDust.Api/appsettings.Development.json`:
  - `AzureAd:ClientId` = API app ID
  - `AzureAd:Audience` = `api://{api-app-id}`
- `src/PixieDust.Api/Program.cs`: accept valid audiences for the API
  (supports `api://{api-app-id}` and `{api-app-id}`)

6) Logout must be initiated from within the page
- Use the official extension per Microsoft docs:
  - `MainLayout.razor`: `@using Microsoft.AspNetCore.Components.WebAssembly.Authentication`
  - `Nav.NavigateToLogout("authentication/logout", returnUrl: "/");`
- Avoid posting a form to `/authentication/logout` (leads to 405 or
  "The logout was not initiated from within the page")

7) Common causes and fixes we hit
- AADSTS50011 (redirect URI mismatch): ports or callback paths didn’t match
- AADSTS650052 (service principal missing): explicitly create with `az ad sp create --id {app-id}`
- Audience validation failed: align API audience and client-requested scope

With the above in place, the app signs in, calls the protected API, and signs out cleanly using PKCE.

## Azure AD Setup (Detailed)

### Create API App Registration

```powershell
# Login to Azure
az login

# Create API app registration
az ad app create --display-name "PixieDust API" \
  --identifier-uris "api://pixiedust-api" \
  --sign-in-audience "AzureADMyOrg"

# Get the API app ID
$apiAppId = az ad app list --display-name "PixieDust API" --query "[0].appId" -o tsv

# Expose an API scope
az ad app update --id $apiAppId --set api.oauth2PermissionScopes="[{
  'adminConsentDescription': 'Allow the application to access the API on behalf of the signed-in user.',
  'adminConsentDisplayName': 'Access API',
  'id': '$(uuidgen)',
  'isEnabled': true,
  'type': 'User',
  'userConsentDescription': 'Allow the application to access the API on your behalf.',
  'userConsentDisplayName': 'Access API',
  'value': 'access_as_user'
}]"
```

### Create Client App Registration

```powershell
# Create client app registration
az ad app create --display-name "PixieDust Client" \
  --sign-in-audience "AzureADMyOrg" \
  --web-redirect-uris "https://localhost:5001/authentication/login-callback" \
  --enable-access-token-issuance true \
  --enable-id-token-issuance true

# Get the client app ID
$clientAppId = az ad app list --display-name "PixieDust Client" --query "[0].appId" -o tsv

# Configure as SPA platform
az ad app update --id $clientAppId --set spa.redirectUris="['https://localhost:5001/authentication/login-callback']"

# Grant API permissions
az ad app permission add --id $clientAppId \
  --api $apiAppId \
  --api-permissions "$(az ad app show --id $apiAppId --query 'api.oauth2PermissionScopes[0].id' -o tsv)=Scope"

# Grant admin consent
az ad app permission admin-consent --id $clientAppId
```

## Verifying Setup in Azure Portal

After running the setup script, you can verify everything in the Azure Portal:

### Navigate to Azure AD
1. Go to [portal.azure.com](https://portal.azure.com)
2. Ensure you're in the correct tenant (top-right "Directory + subscription")
3. Open **Microsoft Entra ID** (formerly Azure AD)

### View App Registrations
**Path:** Microsoft Entra ID > App registrations > Owned applications

You should see two applications:
- **PixieDust-API** (Application ID: from .env file)
- **PixieDust-Client** (Application ID: from .env file)

#### Verify PixieDust-API
1. Click on **PixieDust-API**
2. **Overview** - Confirm Application (client) ID
3. **Expose an API**
   - Application ID URI: `api://{your-api-app-id}`
   - Scopes defined: `access_as_user` (Status: Enabled)
4. **Manifest** (advanced)
   - `oauth2PermissionScopes` contains `access_as_user`
   - `requestedAccessTokenVersion`: 2

#### Verify PixieDust-Client
1. Click on **PixieDust-Client**
2. **Overview** - Confirm Application (client) ID
3. **Authentication**
   - Platform: **Single-page application**
   - Redirect URIs:
     - `https://localhost:5001/authentication/login-callback`
     - `https://localhost:5001/authentication/logout-callback`
4. **API permissions**
   - Should show: **PixieDust-API**
   - Delegated permission: `access_as_user`
   - Status: **Granted for {your-tenant}**
   - If not granted, click "Grant admin consent for {tenant}"

### View Enterprise Applications (Service Principals)
**Path:** Microsoft Entra ID > Enterprise applications > All applications

You should see the same two applications here (these are the Service Principal instances):
- **PixieDust-API**
- **PixieDust-Client**

**Note:** If you don't see them, remove any filters (like "Application type == Enterprise Applications").

#### What Service Principals Represent
- **App Registration** = the application definition (blueprint)
- **Service Principal** = the instance of the app in your tenant (where permissions and consent are stored)
- Without a Service Principal, Azure AD cannot issue tokens for that resource

## Teardown and Rebuild

### Complete Teardown

To completely remove the Azure AD setup and start fresh:

```powershell
# Get app IDs from .env or Azure Portal
$apiAppId = "your-api-app-id"
$clientAppId = "your-client-app-id"

# Delete service principals (Enterprise Applications)
az ad sp delete --id $apiAppId
az ad sp delete --id $clientAppId

# Delete app registrations
az ad app delete --id $apiAppId
az ad app delete --id $clientAppId
```

Or delete via Azure Portal:
1. **App registrations** > Select each app > **Delete**
2. **Enterprise applications** > Select each app > **Delete** (if not auto-deleted)

### Rebuild from Scratch

After teardown, rebuild everything:

```powershell
# 1. Clean local configuration
Remove-Item .env -ErrorAction SilentlyContinue
Remove-Item src/PixieDust.Api/appsettings.Development.json -ErrorAction SilentlyContinue
Remove-Item patch-api.json -ErrorAction SilentlyContinue

# 2. Re-run Azure AD setup script
cd scripts
.\setup-azure-ad.ps1

# 3. The script will:
#    - Create new API and Client app registrations
#    - Set Application ID URI for API (api://{api-app-id})
#    - Expose access_as_user scope
#    - Configure SPA redirect URIs for Client
#    - Create Service Principals for both apps
#    - Grant permissions and admin consent
#    - Generate new .env file with new IDs

# 4. Update local app configurations
# The script outputs instructions to update:
#    - src/PixieDust.Api/appsettings.Development.json
#    - src/PixieDust.BlazorPwa/wwwroot/appsettings.json
```

### Key Configuration Files to Update

After running the setup script, manually update these files with the new IDs:

**src/PixieDust.Api/appsettings.Development.json:**
```json
{
  "AzureAd": {
    "Instance": "https://login.microsoftonline.com/",
    "TenantId": "your-tenant-id",
    "ClientId": "your-api-app-id",
    "Audience": "api://your-api-app-id"
  }
}
```

**src/PixieDust.BlazorPwa/wwwroot/appsettings.json:**
```json
{
  "AzureAd": {
    "Authority": "https://login.microsoftonline.com/your-tenant-id",
    "ClientId": "your-client-app-id",
    "ValidateAuthority": true
  },
  "Api": {
    "BaseUrl": "https://localhost:5000",
    "Scopes": [
      "api://your-api-app-id/access_as_user"
    ]
  }
}
```

### Common Rebuild Issues

**Issue: AADSTS500011 - Resource principal not found**
- **Cause:** Application ID URI not set on API app
- **Fix:** Run `az ad app show --id {api-app-id} --query identifierUris` to verify
- **Solution:** Re-run setup script or manually set via Portal (Expose an API)

**Issue: AADSTS650052 - Service principal missing**
- **Cause:** Enterprise Application (Service Principal) not created
- **Fix:** Run `az ad sp show --id {app-id}` to check
- **Solution:** Create with `az ad sp create --id {app-id}`

**Issue: AADSTS65001 - No consent granted**
- **Cause:** Admin consent not granted for API permissions
- **Fix:** Portal > Client App > API permissions > Grant admin consent
- **Or CLI:** `az ad app permission admin-consent --id {client-app-id}`

## Development Tips

- **HTTPS is required** - Azure AD requires HTTPS for redirect URIs
- **Use separate terminals** - Run API and Blazor PWA in separate terminal windows
- **Check browser console** - MSAL logs helpful authentication debugging info
- **Test in incognito** - Clear auth state by testing in a private browser window
- **Service Principals auto-create** - When you grant consent or a user signs in, Azure AD creates the Service Principal automatically if it doesn't exist
- **Use GUID-based URIs** - Application ID URI `api://{app-id}` is more reliable than custom names

## Resources

- [Microsoft.Authentication.WebAssembly.Msal](https://www.nuget.org/packages/Microsoft.Authentication.WebAssembly.Msal/)
- [Microsoft.Identity.Web](https://www.nuget.org/packages/Microsoft.Identity.Web/)
- [Azure AD OAuth 2.0 PKCE Flow](https://docs.microsoft.com/azure/active-directory/develop/v2-oauth2-auth-code-flow)
- [Blazor WebAssembly Authentication](https://docs.microsoft.com/aspnet/core/blazor/security/webassembly/)

## License

MIT

## GitHub Copilot Support

This repository includes a Copilot prompt file at `.github/prompts/pixiedust.prompt.md` to guide code generation and suggestions. The prompt captures architecture, auth constraints, ports, coding conventions, and troubleshooting cues so Copilot stays consistent with the project's patterns.

## Contributing

This is a proof-of-concept demo. Feel free to fork and extend!

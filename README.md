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
- Expose an API scope (`api://pixiedust-api/access_as_user`)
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

## Development Tips

- **HTTPS is required** - Azure AD requires HTTPS for redirect URIs
- **Use separate terminals** - Run API and Blazor PWA in separate terminal windows
- **Check browser console** - MSAL logs helpful authentication debugging info
- **Test in incognito** - Clear auth state by testing in a private browser window

## Resources

- [Microsoft.Authentication.WebAssembly.Msal](https://www.nuget.org/packages/Microsoft.Authentication.WebAssembly.Msal/)
- [Microsoft.Identity.Web](https://www.nuget.org/packages/Microsoft.Identity.Web/)
- [Azure AD OAuth 2.0 PKCE Flow](https://docs.microsoft.com/azure/active-directory/develop/v2-oauth2-auth-code-flow)
- [Blazor WebAssembly Authentication](https://docs.microsoft.com/aspnet/core/blazor/security/webassembly/)

## License

MIT

## Contributing

This is a proof-of-concept demo. Feel free to fork and extend!

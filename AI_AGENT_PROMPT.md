# This is the prompt you need to use so that an AI Agent can accurately generate this code

Use this prompt verbatim (fill in the placeholders) to recreate the PixieDust demo: a Blazor WebAssembly PWA that authenticates with Microsoft Entra ID (Azure AD) using the PKCE flow and calls a protected ASP.NET Core API.

---

You are an expert coding agent. Generate a complete, runnable solution that meets the following contract.

## Contract

- Platform
  - .NET 9 SDK
  - Blazor WebAssembly PWA (standalone, not hosted)
  - ASP.NET Core Minimal API
- Authentication
  - Microsoft Entra ID (Azure AD) using Authorization Code Flow with PKCE (no client secret)
  - Client app: SPA using MSAL for the browser
  - API app: JWT Bearer validation via Microsoft.Identity.Web
- Local URLs and ports (must be fixed)
  - API: https://localhost:5000
  - PWA: https://localhost:5001
- Redirect URIs (must exactly match)
  - https://localhost:5001/authentication/login-callback
  - https://localhost:5001/authentication/logout-callback
- Application ID URI (critical)
  - Use GUID-based URI: api://{API_APP_ID}
  - Expose the delegated scope value access_as_user
- Scope used by the PWA when requesting tokens
  - api://{API_APP_ID}/access_as_user

## Inputs you can assume (fill with actual values or make the script output them)

- TenantId: <TENANT_ID>
- API App Id (clientId): <API_APP_ID>
- Client App Id (clientId): <CLIENT_APP_ID>

If values are unknown, produce a PowerShell script that creates/patches the registrations and prints them. Persist them in a root .env file.

## Deliverables

1) Solution layout

- scripts/setup-azure-ad.ps1
  - Idempotent PowerShell using Azure CLI and Graph API patches that:
    - Creates API and Client app registrations (signInAudience: AzureADMyOrg)
    - Sets API identifierUris to ["api://{API_APP_ID}"]
    - Exposes access_as_user in api.oauth2PermissionScopes (requestedAccessTokenVersion = 2)
    - Configures Client as SPA with redirect URIs (login/logout callbacks)
    - Enables ID and Access token issuance for the Client
    - Creates Service Principals for both apps if missing
    - Grants delegated permission for the Client to the API (scope: access_as_user) and attempts admin consent
    - Writes a .env with TENANT_ID, CLIENT_ID (PWA), API_CLIENT_ID (API), SCOPES

- src/PixieDust.Api (Minimal API)
  - Packages: Microsoft.Identity.Web
  - appsettings.Development.json contains:
    - AzureAd: Instance=https://login.microsoftonline.com/
    - AzureAd: TenantId=<TENANT_ID>
    - AzureAd: ClientId=<API_APP_ID>
    - AzureAd: Audience=api://<API_APP_ID>
  - Program.cs configures:
    - AddAuthentication().AddMicrosoftIdentityWebApi(section "AzureAd")
    - TokenValidationParameters.ValidAudiences includes [API_APP_ID, "api://"+API_APP_ID]
    - CORS to allow https://localhost:5001
    - Endpoints:
      - GET /api/hello (anonymous ok)
      - GET /api/weatherforecast (RequireAuthorization)
      - GET /api/user (RequireAuthorization) returning claims

- src/PixieDust.BlazorPwa (WASM PWA)
  - Packages: Microsoft.Authentication.WebAssembly.Msal
  - wwwroot/index.html must include:
    - <script src="_content/Microsoft.Authentication.WebAssembly.Msal/AuthenticationService.js"></script>
  - wwwroot/appsettings.json contains:
    - AzureAd.Authority=https://login.microsoftonline.com/<TENANT_ID>
    - AzureAd.ClientId=<CLIENT_APP_ID>
    - Api.BaseUrl=https://localhost:5000
    - Api.Scopes=["api://<API_APP_ID>/access_as_user"]
  - Program.cs:
    - builder.Services.AddMsalAuthentication(options =>
      - Bind AzureAd section to options.ProviderOptions.Authentication
      - For each scope in Api:Scopes, add to DefaultAccessTokenScopes
    - Add named HttpClient "PixieDust.Api" with BaseAddress from Api:BaseUrl
  - Services/ApiService.cs:
    - Uses IAccessTokenProvider
    - When calling protected endpoints, request token with:
      - RequestAccessToken(new AccessTokenRequestOptions { Scopes = configured scopes })
    - Adds Authorization: Bearer {token} to HttpClient requests
  - Pages/Authentication/Authentication.razor:
    - @page "/authentication/{action}"
    - <RemoteAuthenticatorView Action="@Action" />
  - Layout/MainLayout.razor:
    - Show Login/Logout depending on auth state
    - Log out using the official extension:
      - @using Microsoft.AspNetCore.Components.WebAssembly.Authentication
      - NavigationManager.NavigateToLogout("authentication/logout", returnUrl: "/")
  - Keep PWA template defaults; include a Weather page that calls /api/weatherforecast

- launchSettings (lock to fixed ports)
  - PixieDust.Api: https://localhost:5000
  - PixieDust.BlazorPwa: https://localhost:5001

- README.md: include setup, run, troubleshooting, teardown/rebuild

2) Teardown & Rebuild

- Provide commands to delete Service Principals and App Registrations by ID
- Re-run scripts/setup-azure-ad.ps1 to recreate
- Remind to update appsettings/appsettings.json with new IDs

## Acceptance criteria (must pass)

- PWA launches at https://localhost:5001, login completes via Entra ID
- Clicking “Load Weather Forecast” retrieves protected data from https://localhost:5000/api/weatherforecast
- Audience validation succeeds (no IDX10214)
- Logout works without: "The logout was not initiated from within the page"
- All redirects/ports match (no AADSTS50011)
- Service Principals exist or are created (no AADSTS650052)

## Guard rails and gotchas (do not regress)

- Never use a friendly Application ID URI (e.g., api://pixiedust-api). Always use api://{API_APP_ID}
- Always include AuthenticationService.js in index.html; otherwise MSAL init fails
- Always request tokens with explicit scopes; don't rely on defaults
- Lock ports in launchSettings to 5000/5001 and mirror them in redirect URIs
- Use CORS to allow https://localhost:5001 on the API
- Prefer delegated permission grant first, then admin-consent if permitted

## Quick verify (manual)

- Start API and PWA in separate terminals
- Visit https://localhost:5001 → Login → Weather → data appears
- Open DevTools: confirm access token audience = api://{API_APP_ID}
- Click Logout → no error → back to home unauthenticated

---

If any ambiguity remains, make the smallest reasonable assumptions, proceed, and print the assumptions at the top of the README.

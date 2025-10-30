```prompt
---
mode: agent
---

# PixieDust Repository Guidance

This prompt guides GitHub Copilot when working in this repository. It captures architecture, conventions, and constraints so generated code and explanations stay consistent and secure.

## Project overview

- Solution: Blazor WebAssembly PWA + ASP.NET Core Minimal API
- Auth: Microsoft Entra ID (Azure AD) with PKCE
- Client: MSAL for WebAssembly (Microsoft.Authentication.WebAssembly.Msal)
- API: Microsoft.Identity.Web (JWT bearer)
- Fixed local ports: API https://localhost:5000, PWA https://localhost:5001
- Key scope: api://{API_APP_ID}/access_as_user

Relevant paths:
- API: `src/PixieDust.Api/Program.cs`
- PWA: `src/PixieDust.BlazorPwa/Program.cs`
- PWA service: `src/PixieDust.BlazorPwa/Services/ApiService.cs`
- PWA layout (logout UX): `src/PixieDust.BlazorPwa/Layout/MainLayout.razor`
- PWA host page (MSAL script): `src/PixieDust.BlazorPwa/wwwroot/index.html`
- Azure AD provisioning: `scripts/setup-azure-ad.ps1`

## Inbound requirements for Copilot

- Use GUID-based Application ID URI strictly as `api://{API_APP_ID}`; do not suggest friendly URIs like `api://pixiedust-api`.
- When requesting tokens in the PWA, always include the explicit scope array: `["api://{API_APP_ID}/access_as_user"]`.
- API must accept tokens whose audience is either `{API_APP_ID}` or `api://{API_APP_ID}`. Configure `TokenValidationParameters.ValidAudiences` accordingly in `src/PixieDust.Api/Program.cs`.
- Keep ports stable by honoring existing `launchSettings.json`: API on 5000 (HTTPS), PWA on 5001 (HTTPS). Update CORS to allow `https://localhost:5001` for new endpoints if needed.
- For logout in the PWA, use `NavigationManager.NavigateToLogout("authentication/logout")` (handled via `RemoteAuthenticatorView`). Do not POST forms to logout endpoints.
- Ensure `AuthenticationService.js` is included in `wwwroot/index.html` for MSAL auth flows.

## Security and secrets

- Never introduce secrets into the repo. The file `.env` is git-ignored and created locally by `scripts/setup-azure-ad.ps1`.
- The SPA's `wwwroot/appsettings.json` must only contain public identifiers (tenantId, clientId, authority, API base URL, scopes). Do not place secrets there.
- `appsettings.Development.json` in the API may be used locally but must remain untracked.

## Coding conventions

- Language/runtime: .NET 9
- API style: Minimal API in `Program.cs` with attribute routing where appropriate.
- HTTP clients: Prefer named `HttpClient` instances for API calls from the PWA and attach `Authorization: Bearer {token}` acquired via MSAL.
- CORS: Restrict to the PWA origin (`https://localhost:5001`) unless explicitly justified.
- Error handling: Return proper problem details for API errors; surface user-friendly messages in the PWA.

## Acceptance criteria (default)

When Copilot implements a change, it should:
- Build cleanly with `dotnet build` for both projects.
- Preserve fixed ports and working redirect/logout flows.
- Maintain correct scopes and audience validation.
- Avoid committing any secrets or environment-specific values.
- Update or add minimal README notes if the developer experience changes.

## Common tasks Copilot should automate

1) Add a new protected API endpoint
- Add endpoint in `src/PixieDust.Api/Program.cs` under `/api/...` and decorate with `RequireAuthorization()`.
- Ensure response type is simple and JSON-serializable.
- If the PWA needs it, add a method in `Services/ApiService.cs` to call it with an access token.

2) Call the API from the PWA
- Acquire token using the configured scopes from app settings.
- Use the named `HttpClient` for the API base URL; add `Authorization` header.
- Handle 401/403 gracefully and prompt sign-in if necessary.

3) Logout flow
- Use `NavigationManager.NavigateToLogout("authentication/logout")`.
- Ensure redirect URIs include `.../authentication/login-callback` and `.../authentication/logout-callback`.

## Azure AD app registration ground rules

- Identifier URIs: `api://{API_APP_ID}`
- Exposed scope: `access_as_user`
- SPA redirect URIs (local):
  - `https://localhost:5001/authentication/login-callback`
  - `https://localhost:5001/authentication/logout-callback`
- Service principals must be created; grant the PWA permission to call the API scope.
- The provisioning script `scripts/setup-azure-ad.ps1` is idempotent and writes `.env` with: `AZURE_AD_TENANT_ID`, `PIXIEDUST_API_APP_ID`, `PIXIEDUST_CLIENT_APP_ID`, and scope string.

## Troubleshooting cues Copilot should use

- AADSTS50011 (redirect URI mismatch): Check ports and callback URIs.
- AADSTS650052 (service principal missing): Ensure SPs exist and admin consent is granted.
- 401 with audience errors: Confirm PWA requests correct scopes; API validates both `{API_APP_ID}` and `api://{API_APP_ID}` audiences.
- Logout 405 or "not initiated": Use `NavigateToLogout` and verify logout callback URI is configured.

## Example prompts (for Copilot Chat)

- "Add an authenticated GET `/api/profile` endpoint returning display name and tenant from claims; wire a `GetProfileAsync()` call in the PWA service and show it on the home page."
- "Introduce a new scope `read_data`, expose it in the API, update the provisioning script to grant it to the SPA, and have the PWA request it on-demand before calling `/api/data`."
- "Harden CORS to only allow the PWA origin and document the change in the README."

## Non-goals and don'ts

- Don't add secrets to tracked files.
- Don't change fixed ports unless explicitly requested; if changed, update AAD redirect URIs and CORS.
- Don't replace MSAL or Microsoft.Identity.Web with alternative auth libraries.
```

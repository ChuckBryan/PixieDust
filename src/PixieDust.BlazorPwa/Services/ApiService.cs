using System.Net.Http.Json;
using Microsoft.AspNetCore.Components.WebAssembly.Authentication;
using Microsoft.Extensions.Configuration;

namespace PixieDust.BlazorPwa.Services;

public class ApiService : IApiService
{
    private readonly HttpClient _httpClient;
    private readonly IAccessTokenProvider _tokenProvider;
    private readonly string[] _apiScopes;

    public ApiService(IHttpClientFactory httpClientFactory, IAccessTokenProvider tokenProvider, IConfiguration configuration)
    {
        _httpClient = httpClientFactory.CreateClient("PixieDust.Api");
        _tokenProvider = tokenProvider;
        _apiScopes = configuration.GetSection("Api:Scopes").Get<string[]>() ?? Array.Empty<string>();
    }

    public async Task<string> GetPublicMessageAsync()
    {
        try
        {
            var response = await _httpClient.GetFromJsonAsync<PublicMessageResponse>("/api/hello");
            return response?.Message ?? "No message received";
        }
        catch (Exception ex)
        {
            return $"Error: {ex.Message}";
        }
    }

    public async Task<WeatherForecastResponse?> GetWeatherForecastAsync()
    {
        try
        {
            // Get the access token with the specific API scope
            var tokenResult = await _tokenProvider.RequestAccessToken(
                new AccessTokenRequestOptions
                {
                    Scopes = _apiScopes
                });
            
            if (!tokenResult.TryGetToken(out var token))
            {
                throw new InvalidOperationException("Failed to acquire access token");
            }

            // Add the token to the request
            using var request = new HttpRequestMessage(HttpMethod.Get, "/api/weatherforecast");
            request.Headers.Authorization = new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", token.Value);

            var response = await _httpClient.SendAsync(request);
            response.EnsureSuccessStatusCode();

            return await response.Content.ReadFromJsonAsync<WeatherForecastResponse>();
        }
        catch (AccessTokenNotAvailableException ex)
        {
            ex.Redirect();
            return null;
        }
        catch (Exception ex)
        {
            Console.WriteLine($"Error calling API: {ex.Message}");
            throw;
        }
    }

    public async Task<UserInfoResponse?> GetUserInfoAsync()
    {
        try
        {
            // Get the access token with the specific API scope
            var tokenResult = await _tokenProvider.RequestAccessToken(
                new AccessTokenRequestOptions
                {
                    Scopes = _apiScopes
                });
            
            if (!tokenResult.TryGetToken(out var token))
            {
                throw new InvalidOperationException("Failed to acquire access token");
            }

            // Add the token to the request
            using var request = new HttpRequestMessage(HttpMethod.Get, "/api/user");
            request.Headers.Authorization = new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", token.Value);

            var response = await _httpClient.SendAsync(request);
            response.EnsureSuccessStatusCode();

            return await response.Content.ReadFromJsonAsync<UserInfoResponse>();
        }
        catch (AccessTokenNotAvailableException ex)
        {
            ex.Redirect();
            return null;
        }
        catch (Exception ex)
        {
            Console.WriteLine($"Error calling API: {ex.Message}");
            throw;
        }
    }

    private record PublicMessageResponse(string Message);
}

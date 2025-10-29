namespace PixieDust.BlazorPwa.Services;

public interface IApiService
{
    Task<string> GetPublicMessageAsync();
    Task<WeatherForecastResponse?> GetWeatherForecastAsync();
    Task<UserInfoResponse?> GetUserInfoAsync();
}

public record WeatherForecast(DateOnly Date, int TemperatureC, string? Summary)
{
    public int TemperatureF => 32 + (int)(TemperatureC / 0.5556);
}

public record WeatherForecastResponse(
    string Message,
    string Email,
    WeatherForecast[] Forecast
);

public record UserInfoResponse(
    bool IsAuthenticated,
    string? Name,
    string? Email,
    List<ClaimInfo> Claims
);

public record ClaimInfo(string Type, string Value);

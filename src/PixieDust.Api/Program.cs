using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.Identity.Web;

var builder = WebApplication.CreateBuilder(args);

// Add Azure AD authentication
builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddMicrosoftIdentityWebApi(options =>
    {
        builder.Configuration.Bind("AzureAd", options);
        
        // Configure token validation parameters
        options.TokenValidationParameters.ValidAudiences = new[]
        {
            builder.Configuration["AzureAd:ClientId"],
            $"api://{builder.Configuration["AzureAd:ClientId"]}"
        };
    },
    options =>
    {
        builder.Configuration.Bind("AzureAd", options);
    });

// Add authorization
builder.Services.AddAuthorization();

// Add CORS for local Blazor app
builder.Services.AddCors(options =>
{
    options.AddPolicy("AllowBlazorApp", policy =>
    {
        policy.WithOrigins("https://localhost:5001", "http://localhost:5001")
              .AllowAnyMethod()
              .AllowAnyHeader()
              .AllowCredentials();
    });
});

// Add services to the container.
builder.Services.AddOpenApi();

var app = builder.Build();

// Configure the HTTP request pipeline.
if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
}

app.UseHttpsRedirection();

// Enable CORS
app.UseCors("AllowBlazorApp");

// Enable authentication & authorization
app.UseAuthentication();
app.UseAuthorization();

var summaries = new[]
{
    "Freezing", "Bracing", "Chilly", "Cool", "Mild", "Warm", "Balmy", "Hot", "Sweltering", "Scorching"
};

// Public endpoint (no authentication required)
app.MapGet("/api/hello", () =>
{
    return Results.Ok(new { message = "Hello from PixieDust API! This endpoint is public." });
})
.WithName("Hello")
.WithOpenApi();

// Protected endpoint (requires authentication)
app.MapGet("/api/weatherforecast", (HttpContext context) =>
{
    var user = context.User;
    var userName = user.Identity?.Name ?? user.Claims.FirstOrDefault(c => c.Type == "name")?.Value ?? "Unknown User";
    var email = user.Claims.FirstOrDefault(c => c.Type == "preferred_username")?.Value ?? "No email";
    
    var forecast = Enumerable.Range(1, 5).Select(index =>
        new WeatherForecast
        (
            DateOnly.FromDateTime(DateTime.Now.AddDays(index)),
            Random.Shared.Next(-20, 55),
            summaries[Random.Shared.Next(summaries.Length)]
        ))
        .ToArray();
    
    return Results.Ok(new 
    { 
        message = $"Hello {userName}!",
        email = email,
        forecast = forecast
    });
})
.WithName("GetWeatherForecast")
.RequireAuthorization() // This endpoint requires a valid JWT token
.WithOpenApi();

// User info endpoint
app.MapGet("/api/user", (HttpContext context) =>
{
    var user = context.User;
    
    var claims = user.Claims.Select(c => new 
    { 
        type = c.Type, 
        value = c.Value 
    }).ToList();
    
    return Results.Ok(new
    {
        isAuthenticated = user.Identity?.IsAuthenticated ?? false,
        name = user.Identity?.Name ?? user.Claims.FirstOrDefault(c => c.Type == "name")?.Value,
        email = user.Claims.FirstOrDefault(c => c.Type == "preferred_username")?.Value,
        claims = claims
    });
})
.WithName("GetUser")
.RequireAuthorization()
.WithOpenApi();

app.Run();

record WeatherForecast(DateOnly Date, int TemperatureC, string? Summary)
{
    public int TemperatureF => 32 + (int)(TemperatureC / 0.5556);
}

using EduPlatform.API.Services;
using EduPlatform.API.Middleware;
using EduPlatform.Core.Services;
using EduPlatform.Data.Cache;
using EduPlatform.Data.Cassandra;
using EduPlatform.Data.Cassandra.Repositories;
using EduPlatform.Data.SqlServer;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.Extensions.Caching.Memory;
using System.Security.Claims;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi.Models;
using System.Net;
using System.Text;
using System.Threading.RateLimiting;
using EduPlatform.API.Logging;
using EduPlatform.API.Monitoring;
using EduPlatform.API.Hubs;
using OpenTelemetry.Resources;
using OpenTelemetry.Trace;

var builder = WebApplication.CreateBuilder(args);

builder.Logging.ClearProviders();
builder.Logging.AddConsole();
builder.Logging.AddProvider(new FileLoggerProvider(Path.Combine(AppContext.BaseDirectory, "Logs")));

var dataProtectionPath = builder.Configuration["DataProtection:KeysPath"];
if (!string.IsNullOrWhiteSpace(dataProtectionPath))
{
    builder.Services.AddDataProtection()
        .PersistKeysToFileSystem(new DirectoryInfo(dataProtectionPath));
}

var databaseProvider = builder.Configuration["Database:Provider"]?.Trim() ?? "SqlServer";
var usePostgreSql = string.Equals(databaseProvider, "PostgreSQL", StringComparison.OrdinalIgnoreCase)
    || string.Equals(databaseProvider, "Postgres", StringComparison.OrdinalIgnoreCase);
var useSqlServer = string.Equals(databaseProvider, "SqlServer", StringComparison.OrdinalIgnoreCase);
if (!usePostgreSql && !useSqlServer)
    throw new InvalidOperationException(
        $"Unsupported database provider '{databaseProvider}'. Use 'SqlServer' or 'PostgreSQL'.");

var sqlConnection = builder.Configuration.GetConnectionString("SqlServer");
if (useSqlServer && string.IsNullOrWhiteSpace(sqlConnection))
{
    builder.Configuration["ConnectionStrings:SqlServer"] =
        "Server=(localdb)\\MSSQLLocalDB;Database=EduPlatformDB;Trusted_Connection=True;TrustServerCertificate=True";
}
var postgreSqlConnection = builder.Configuration.GetConnectionString("PostgreSql");
if (usePostgreSql && string.IsNullOrWhiteSpace(postgreSqlConnection))
    throw new InvalidOperationException(
        "ConnectionStrings:PostgreSql must be configured when Database:Provider is PostgreSQL.");

if (string.IsNullOrWhiteSpace(builder.Configuration["Jwt:Key"]) && builder.Environment.IsDevelopment())
{
    builder.Configuration["Jwt:Key"] = "EduPlatformDevelopmentSecretKeyChangeMe2026!";
}

if (string.IsNullOrWhiteSpace(builder.Configuration["Jwt:Issuer"]))
{
    builder.Configuration["Jwt:Issuer"] = "EduPlatform";
}

if (string.IsNullOrWhiteSpace(builder.Configuration["Jwt:Audience"]))
{
    builder.Configuration["Jwt:Audience"] = "EduPlatformUsers";
}

if (string.IsNullOrWhiteSpace(builder.Configuration["Jwt:ExpirationMinutes"]))
{
    builder.Configuration["Jwt:ExpirationMinutes"] = "15";
}

var jwtKey = builder.Configuration["Jwt:Key"];
if (string.IsNullOrWhiteSpace(jwtKey) || jwtKey.Length < 32)
    throw new InvalidOperationException("Jwt:Key must be configured with at least 32 characters.");

var corsAllowedOrigins = builder.Configuration.GetSection("Cors:AllowedOrigins").Get<string[]>() ?? [];
if (builder.Environment.IsDevelopment() && corsAllowedOrigins.Length == 0)
{
    corsAllowedOrigins =
    [
        "https://localhost:7286",
        "http://localhost:5297",
        "https://localhost:7194",
        "http://localhost:5053"
    ];
}

if (corsAllowedOrigins.Length == 0)
    throw new InvalidOperationException("Cors:AllowedOrigins must contain the trusted web origin outside Development.");
if (!builder.Environment.IsDevelopment() && corsAllowedOrigins.Length != 1)
    throw new InvalidOperationException("Production CORS must allow exactly one trusted web origin.");

builder.Services.AddCors(options =>
{
    options.AddPolicy("AllowBlazor", policy =>
    {
        policy.WithOrigins(corsAllowedOrigins)
            .AllowAnyHeader()
            .AllowAnyMethod();
    });
});

// Select provider-specific migrations while keeping SQL Server available for rollback.
builder.Services.AddDbContext<EduDbContext>(options =>
{
    if (usePostgreSql)
    {
        options.UseNpgsql(postgreSqlConnection!, postgres =>
            postgres.MigrationsAssembly(typeof(Program).Assembly.GetName().Name));
    }
    else
    {
        options.UseSqlServer(builder.Configuration.GetConnectionString("SqlServer"));
    }
});

// Cassandra
builder.Services.AddSingleton<CassandraContext>();
builder.Services.AddSingleton<ActivityRepository>();
builder.Services.AddSingleton<TestResultRepository>();

// Redis
builder.Services.AddSingleton<CacheService>();
builder.Services.AddSingleton<ILoginAttemptProtector, RedisLoginAttemptProtector>();
builder.Services.AddScoped<AuthService>();
builder.Services.AddSingleton<IPaymentGateway>(services =>
{
    var configuration = services.GetRequiredService<IConfiguration>();
    return string.Equals(configuration["Payments:Provider"], "Stripe", StringComparison.OrdinalIgnoreCase)
        ? new StripePaymentGateway(configuration)
        : new DemoPaymentGateway();
});

// BigData Services
builder.Services.AddSingleton<EduPlatform.BigData.Kafka.EventProducer>();
builder.Services.AddScoped<EduPlatform.BigData.Analytics.AnalyticsService>();
builder.Services.AddScoped<EduPlatform.BigData.Analytics.RecommendationService>();
builder.Services.AddHostedService<EduPlatform.BigData.Kafka.ActivityConsumer>();

// Chatbot
builder.Services.AddHttpClient("openai");
builder.Services.AddScoped<ChatbotService>();
builder.Services.AddSingleton<ChatRepository>();

// JWT Authentication
builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.Events = new JwtBearerEvents
        {
            OnMessageReceived = context =>
            {
                var accessToken = context.Request.Query["access_token"];
                var path = context.HttpContext.Request.Path;
                if (!string.IsNullOrEmpty(accessToken) && path.StartsWithSegments("/hubs/notifications"))
                {
                    context.Token = accessToken;
                }

                return Task.CompletedTask;
            },
            // A signed token stays valid until it expires, so a suspended or demoted account would keep
            // its access. Re-check the account state (cached for a few seconds) on every request.
            OnTokenValidated = async context =>
            {
                var idClaim = context.Principal?.FindFirst(ClaimTypes.NameIdentifier)?.Value;
                var roleClaim = context.Principal?.FindFirst(ClaimTypes.Role)?.Value;
                if (!Guid.TryParse(idClaim, out var userId))
                {
                    context.Fail("Jeton invalide.");
                    return;
                }

                var services = context.HttpContext.RequestServices;
                var memoryCache = services.GetRequiredService<IMemoryCache>();
                var state = await memoryCache.GetOrCreateAsync($"account-state:{userId}", async entry =>
                {
                    entry.AbsoluteExpirationRelativeToNow = TimeSpan.FromSeconds(10);
                    var db = services.GetRequiredService<EduDbContext>();
                    var user = await db.Users.AsNoTracking()
                        .Where(item => item.Id == userId)
                        .Select(item => new AccountState(item.Role.ToString(), item.IsSuspended))
                        .FirstOrDefaultAsync();
                    return user;
                });

                if (state is null || state.IsSuspended
                    || !string.Equals(state.Role, roleClaim, StringComparison.OrdinalIgnoreCase))
                {
                    context.Fail("Compte suspendu, supprimé ou rôle modifié.");
                }
            },
            OnChallenge = async context =>
            {
                context.HandleResponse();
                context.Response.StatusCode = StatusCodes.Status401Unauthorized;
                context.Response.ContentType = "application/json";
                await context.Response.WriteAsJsonAsync(new
                {
                    message = "Authentification requise."
                });
            },
            OnForbidden = async context =>
            {
                context.Response.StatusCode = StatusCodes.Status403Forbidden;
                context.Response.ContentType = "application/json";
                await context.Response.WriteAsJsonAsync(new
                {
                    message = "Accès interdit."
                });
            }
        };
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuer = true,
            ValidateAudience = true,
            ValidateLifetime = true,
            ValidateIssuerSigningKey = true,
            ValidIssuer = builder.Configuration["Jwt:Issuer"],
            ValidAudience = builder.Configuration["Jwt:Audience"],
            IssuerSigningKey = new SymmetricSecurityKey(
                Encoding.UTF8.GetBytes(builder.Configuration["Jwt:Key"]!)),
            ClockSkew = TimeSpan.FromSeconds(30)
        };
    });

builder.Services.AddMemoryCache();
builder.Services.AddAuthorization();
builder.Services.AddControllers();
builder.Services.AddScoped<AuditLogService>();
builder.Services.AddScoped<NotificationDispatcher>();
builder.Services.AddSingleton<IAssetStorage>(services =>
{
    var configuration = services.GetRequiredService<IConfiguration>();
    return string.Equals(configuration["Storage:Provider"], "Minio", StringComparison.OrdinalIgnoreCase)
        ? new MinioAssetStorage(configuration)
        : new LocalAssetStorage(
            services.GetRequiredService<IWebHostEnvironment>(),
            configuration);
});
builder.Services.AddSignalR();
builder.Services.AddHealthChecks();
builder.Services.AddSingleton<ApiMetrics>();
builder.Services.AddHostedService<ApiTelemetryListener>();
builder.Services.AddOpenTelemetry()
    .ConfigureResource(resource => resource.AddService("EduPlatform.API"))
    .WithTracing(tracing =>
    {
        tracing.AddAspNetCoreInstrumentation();
        tracing.AddHttpClientInstrumentation();
        tracing.AddSource(ApiTelemetry.ActivitySourceName);
        var otlpEndpoint = builder.Configuration["OpenTelemetry:OtlpEndpoint"];
        if (!string.IsNullOrWhiteSpace(otlpEndpoint))
        {
            tracing.AddOtlpExporter(options => options.Endpoint = new Uri(otlpEndpoint));
        }
    });
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    options.AddPolicy("authentication", httpContext =>
        RateLimitPartition.GetFixedWindowLimiter(
            httpContext.Connection.RemoteIpAddress?.ToString() ?? "unknown",
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = 10,
                Window = TimeSpan.FromMinutes(1),
                QueueLimit = 0,
                AutoReplenishment = true
            }));
    options.OnRejected = async (context, cancellationToken) =>
    {
        context.HttpContext.Response.Headers.RetryAfter = "60";
        context.HttpContext.Response.ContentType = "application/json";
        await context.HttpContext.Response.WriteAsJsonAsync(
            new { message = "Trop de requêtes. Réessayez dans une minute." },
            cancellationToken);
    };
    options.GlobalLimiter = PartitionedRateLimiter.Create<HttpContext, string>(httpContext =>
    {
        var path = httpContext.Request.Path;
        if (path.StartsWithSegments("/health") || path.StartsWithSegments("/metrics"))
        {
            return RateLimitPartition.GetNoLimiter("monitoring");
        }

        var clientKey = httpContext.Connection.RemoteIpAddress?.ToString() ?? "unknown";
        return RateLimitPartition.GetFixedWindowLimiter(
            clientKey,
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = 120,
                Window = TimeSpan.FromMinutes(1),
                QueueLimit = 0,
                AutoReplenishment = true
            });
    });
});

// Swagger
builder.Services.AddSwaggerGen(c =>
{
    c.SwaggerDoc("v1", new() { Title = "EduPlatform API", Version = "v1" });
    c.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
    {
        Name = "Authorization",
        Type = SecuritySchemeType.Http,
        Scheme = "Bearer",
        BearerFormat = "JWT",
        In = ParameterLocation.Header,
        Description = "Entrer : Bearer {votre_token}"
    });
    c.AddSecurityRequirement(new OpenApiSecurityRequirement
    {
        {
            new OpenApiSecurityScheme
            {
                Reference = new OpenApiReference
                    { Type = ReferenceType.SecurityScheme, Id = "Bearer" }
            },
            Array.Empty<string>()
        }
    });
});

var app = builder.Build();

// Trust reverse-proxy headers (X-Forwarded-Proto/For) when behind Nginx/Traefik in production.
var forwardedHeadersOptions = new ForwardedHeadersOptions
{
    ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto
};
var knownProxyAddresses = builder.Configuration
    .GetSection("ForwardedHeaders:KnownProxies").Get<string[]>() ?? [];
var knownProxyIps = new HashSet<IPAddress>();
if (knownProxyAddresses.Length > 0)
{
    forwardedHeadersOptions.KnownIPNetworks.Clear();
    forwardedHeadersOptions.KnownProxies.Clear();
    foreach (var address in knownProxyAddresses)
    {
        if (!IPAddress.TryParse(address, out var proxyAddress))
            throw new InvalidOperationException($"Invalid forwarded-header proxy IP '{address}'.");
        forwardedHeadersOptions.KnownProxies.Add(proxyAddress);
        knownProxyIps.Add(proxyAddress.IsIPv4MappedToIPv6 ? proxyAddress.MapToIPv4() : proxyAddress);
    }
}
if (knownProxyIps.Count > 0)
{
    app.Use(async (context, next) =>
    {
        var remoteAddress = context.Connection.RemoteIpAddress;
        if (remoteAddress is null
            || !knownProxyIps.Contains(remoteAddress.IsIPv4MappedToIPv6
                ? remoteAddress.MapToIPv4()
                : remoteAddress))
        {
            context.Request.Headers.Remove("X-Forwarded-For");
            context.Request.Headers.Remove("X-Forwarded-Proto");
        }

        await next();
    });
}
app.UseForwardedHeaders(forwardedHeadersOptions);

if (!app.Environment.IsDevelopment())
{
    app.UseHsts();
}

app.UseHttpsRedirection();

if (builder.Configuration.GetValue<bool>("Database:ApplyMigrations"))
{
    using var scope = app.Services.CreateScope();
    var db = scope.ServiceProvider.GetRequiredService<EduDbContext>();
    db.Database.Migrate();
}

app.UseSwagger();
app.UseSwaggerUI();
app.UseStaticFiles();
app.UseMiddleware<SecurityHeadersMiddleware>();
app.UseRateLimiter();
app.UseMiddleware<ApiMetricsMiddleware>();
app.UseMiddleware<RequestCorrelationMiddleware>();
app.UseMiddleware<SecurityAuditMiddleware>();
app.UseCors("AllowBlazor");
app.UseAuthentication();
app.UseAuthorization();
app.MapHealthChecks("/health");
app.MapHub<NotificationsHub>("/hubs/notifications");
app.MapGet("/metrics", (ApiMetrics metrics) =>
{
    return Results.Text(metrics.ToPrometheus(), "text/plain; version=0.0.4; charset=utf-8");
}).AllowAnonymous();
app.MapControllers();

app.Run();

public partial class Program
{
}

internal sealed record AccountState(string Role, bool IsSuspended);

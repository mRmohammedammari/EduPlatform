using EduPlatform.API.Services;
using EduPlatform.BigData.Kafka;
using EduPlatform.Core.Models;
using EduPlatform.Core.Services;
using EduPlatform.Data.SqlServer;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Stripe;
using System.Net;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Xunit;

namespace EduPlatform.Tests;

public class ApiApplicationFactoryTests : IClassFixture<ApiApplicationFactory>
{
    private readonly HttpClient _client;
    private readonly ApiApplicationFactory _factory;

    public ApiApplicationFactoryTests(ApiApplicationFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    [Fact]
    public async Task HealthEndpoint_ReturnsSuccess()
    {
        var response = await _client.GetAsync("/health");

        Assert.True(response.IsSuccessStatusCode);
        Assert.True(response.Headers.Contains("X-Trace-Id"));
        Assert.Equal("nosniff", response.Headers.GetValues("X-Content-Type-Options").Single());
    }

    [Fact]
    public async Task ProductionCors_AllowsConfiguredOriginAndRejectsOtherOrigins()
    {
        const string trustedOrigin = "https://web.eduplatform.test";
        using var factory = new ApiApplicationFactory("Production", trustedOrigin);
        using var client = factory.CreateClient();

        using var allowedRequest = new HttpRequestMessage(HttpMethod.Options, "/api/auth/login");
        allowedRequest.Headers.Add("Origin", trustedOrigin);
        allowedRequest.Headers.Add("Access-Control-Request-Method", "POST");
        using var allowedResponse = await client.SendAsync(allowedRequest);
        Assert.Equal(trustedOrigin,
            allowedResponse.Headers.GetValues("Access-Control-Allow-Origin").Single());

        using var deniedRequest = new HttpRequestMessage(HttpMethod.Options, "/api/auth/login");
        deniedRequest.Headers.Add("Origin", "https://attacker.example");
        deniedRequest.Headers.Add("Access-Control-Request-Method", "POST");
        using var deniedResponse = await client.SendAsync(deniedRequest);
        Assert.False(deniedResponse.Headers.Contains("Access-Control-Allow-Origin"));
    }

    [Fact]
    public async Task UntrustedForwardedFor_CannotBypassAuthenticationRateLimit()
    {
        using var factory = new ApiApplicationFactory(
            "Testing", "http://localhost", "203.0.113.10");
        using var client = factory.CreateClient();

        for (var attempt = 1; attempt <= 10; attempt++)
        {
            using var request = new HttpRequestMessage(HttpMethod.Post, "/api/auth/login")
            {
                Content = new StringContent("{", Encoding.UTF8, "application/json")
            };
            request.Headers.Add("X-Forwarded-For", $"198.51.100.{attempt}");
            using var response = await client.SendAsync(request);
            Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        }

        using var blockedRequest = new HttpRequestMessage(HttpMethod.Post, "/api/auth/login")
        {
            Content = new StringContent("{", Encoding.UTF8, "application/json")
        };
        blockedRequest.Headers.Add("X-Forwarded-For", "198.51.100.11");
        using var blockedResponse = await client.SendAsync(blockedRequest);
        Assert.Equal(HttpStatusCode.TooManyRequests, blockedResponse.StatusCode);
    }

    [Theory]
    [InlineData("login", "register")]
    [InlineData("register", "login")]
    public async Task AuthenticationEndpoints_ShareRateLimitWithoutBlockingOtherRoutes(
        string firstEndpoint, string secondEndpoint)
    {
        using var factory = new ApiApplicationFactory();
        using var client = factory.CreateClient();

        for (var attempt = 0; attempt < 10; attempt++)
        {
            using var response = await client.PostAsync($"/api/auth/{firstEndpoint}",
                new StringContent("{", Encoding.UTF8, "application/json"));
            Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        }

        using var rejected = await client.PostAsync($"/api/auth/{secondEndpoint}",
            new StringContent("{", Encoding.UTF8, "application/json"));
        Assert.Equal(HttpStatusCode.TooManyRequests, rejected.StatusCode);
        Assert.Equal(TimeSpan.FromSeconds(60), rejected.Headers.RetryAfter?.Delta);
        Assert.Equal("application/json", rejected.Content.Headers.ContentType?.MediaType);
        using var body = JsonDocument.Parse(await rejected.Content.ReadAsStringAsync());
        Assert.False(string.IsNullOrWhiteSpace(body.RootElement.GetProperty("message").GetString()));

        using var profile = await client.GetAsync("/api/auth/me");
        Assert.Equal(HttpStatusCode.Unauthorized, profile.StatusCode);
        using var health = await client.GetAsync("/health");
        Assert.Equal(HttpStatusCode.OK, health.StatusCode);
    }

    [Fact]
    public async Task MetricsEndpoint_ReturnsPrometheusPayload()
    {
        var response = await _client.GetAsync("/metrics");
        var body = await response.Content.ReadAsStringAsync();

        Assert.True(response.IsSuccessStatusCode);
        Assert.Contains("eduplatform_http_requests_total", body);
        Assert.Contains("text/plain", response.Content.Headers.ContentType?.MediaType);
    }

    [Theory]
    [InlineData("register", "", "", "", "")]
    [InlineData("register", "not-an-email", "password123", "First", "Last")]
    [InlineData("register", "student@example.test", "short", "First", "Last")]
    [InlineData("register", "student@example.test", "password123", " ", "Last")]
    [InlineData("register", "student@example.test", "password123", "First", " ")]
    [InlineData("login", "", "", "", "")]
    [InlineData("login", "not-an-email", "password123", "", "")]
    [InlineData("login", "student@example.test", "", "", "")]
    public async Task AuthenticationEndpoints_RejectInvalidInputWithoutWritingData(
        string endpoint, string email, string password, string firstName, string lastName)
    {
        using var factory = new ApiApplicationFactory();
        using var client = factory.CreateClient();
        using var response = await client.PostAsJsonAsync($"/api/auth/{endpoint}",
            new { email, password, firstName, lastName });

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<EduDbContext>();
        Assert.False(await db.Users.AnyAsync());
        Assert.False(await db.RefreshTokens.AnyAsync());
    }

    [Fact]
    public async Task Login_LocksAccountAfterFiveFailuresAndUnlocksAfterWindow()
    {
        using var factory = new ApiApplicationFactory();
        using var client = factory.CreateClient();
        const string email = "lockout@example.test";
        const string password = "correct-password";
        await SeedLoginUserAsync(factory, email, password);

        for (var attempt = 0; attempt < 4; attempt++)
        {
            using var rejected = await client.PostAsJsonAsync("/api/auth/login",
                new { email, password = "wrong-password" });
            Assert.Equal(HttpStatusCode.Unauthorized, rejected.StatusCode);
        }

        using var locked = await client.PostAsJsonAsync("/api/auth/login", new { email, password = "wrong-password" });
        Assert.Equal(HttpStatusCode.TooManyRequests, locked.StatusCode);
        Assert.Equal(TimeSpan.FromMinutes(15), locked.Headers.RetryAfter?.Delta);

        using var stillLocked = await client.PostAsJsonAsync("/api/auth/login", new { email, password });
        Assert.Equal(HttpStatusCode.TooManyRequests, stillLocked.StatusCode);

        factory.LoginAttempts.Advance(TimeSpan.FromMinutes(15));
        using var unlocked = await client.PostAsJsonAsync("/api/auth/login", new { email, password });
        Assert.Equal(HttpStatusCode.OK, unlocked.StatusCode);
    }

    [Fact]
    public async Task Login_SuccessResetsPreviousFailures()
    {
        using var factory = new ApiApplicationFactory();
        using var client = factory.CreateClient();
        const string email = "reset-lockout@example.test";
        const string password = "correct-password";
        await SeedLoginUserAsync(factory, email, password);

        for (var attempt = 0; attempt < 4; attempt++)
        {
            using var rejected = await client.PostAsJsonAsync("/api/auth/login",
                new { email, password = "wrong-password" });
            Assert.Equal(HttpStatusCode.Unauthorized, rejected.StatusCode);
        }

        using var accepted = await client.PostAsJsonAsync("/api/auth/login", new { email, password });
        Assert.Equal(HttpStatusCode.OK, accepted.StatusCode);

        for (var attempt = 0; attempt < 4; attempt++)
        {
            using var rejected = await client.PostAsJsonAsync("/api/auth/login",
                new { email, password = "wrong-password" });
            Assert.Equal(HttpStatusCode.Unauthorized, rejected.StatusCode);
        }

        using var locked = await client.PostAsJsonAsync("/api/auth/login",
            new { email, password = "wrong-password" });
        Assert.Equal(HttpStatusCode.TooManyRequests, locked.StatusCode);
    }

    [Fact]
    public async Task LoginAttemptProtector_HandlesConcurrentFailuresAtomically()
    {
        using var factory = new ApiApplicationFactory();
        const string email = "concurrent-lockout@example.test";

        var results = await Task.WhenAll(Enumerable.Range(0, 32)
            .Select(_ => factory.LoginAttempts.RegisterFailureAsync(email)));

        Assert.Contains(results, result => result.HasValue);
        Assert.True(await factory.LoginAttempts.GetLockoutRemainingAsync(email) > TimeSpan.Zero);
    }

    [Fact]
    public async Task Refresh_ConcurrentRequestsConsumeTokenOnlyOnce()
    {
        using var factory = new ApiApplicationFactory();
        using var client = factory.CreateClient();
        var userId = Guid.NewGuid();
        const string refreshToken = "one-time-refresh-token-for-concurrency-test";
        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<EduDbContext>();
            db.Users.Add(new User
            {
                Id = userId,
                Email = $"refresh-{userId:N}@example.test",
                PasswordHash = "unused-test-hash",
                FirstName = "Refresh",
                LastName = "Test"
            });
            db.RefreshTokens.Add(new RefreshToken
            {
                UserId = userId,
                Token = refreshToken,
                ExpiresAt = DateTime.UtcNow.AddDays(1)
            });
            await db.SaveChangesAsync();
        }

        var responses = await Task.WhenAll(Enumerable.Range(0, 12).Select(async _ =>
        {
            using var response = await client.PostAsJsonAsync(
                "/api/auth/refresh", new { refreshToken });
            return response.StatusCode;
        }));

        Assert.Single(responses.Where(status => status == HttpStatusCode.OK));
        Assert.Equal(11, responses.Count(status => status == HttpStatusCode.Unauthorized));

        await using var verifyScope = factory.Services.CreateAsyncScope();
        var verifyDb = verifyScope.ServiceProvider.GetRequiredService<EduDbContext>();
        Assert.DoesNotContain(await verifyDb.RefreshTokens.ToListAsync(),
            token => token.Token == refreshToken);
        Assert.Equal(1, await verifyDb.RefreshTokens.CountAsync(token => token.RevokedAt == null));
    }

    [Fact]
    public async Task Logout_RevokesAndHashesRefreshToken()
    {
        using var factory = new ApiApplicationFactory();
        using var client = factory.CreateClient();
        var userId = Guid.NewGuid();
        const string refreshToken = "refresh-token-for-logout-test";
        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<EduDbContext>();
            db.Users.Add(new User
            {
                Id = userId,
                Email = $"logout-{userId:N}@example.test",
                PasswordHash = "unused-test-hash",
                FirstName = "Logout",
                LastName = "Test"
            });
            db.RefreshTokens.Add(new RefreshToken
            {
                UserId = userId,
                Token = refreshToken,
                ExpiresAt = DateTime.UtcNow.AddDays(1)
            });
            await db.SaveChangesAsync();
        }

        using var logout = await client.PostAsJsonAsync("/api/auth/logout", new { refreshToken });
        Assert.Equal(HttpStatusCode.OK, logout.StatusCode);
        using var replay = await client.PostAsJsonAsync("/api/auth/refresh", new { refreshToken });
        Assert.Equal(HttpStatusCode.Unauthorized, replay.StatusCode);

        await using var verifyScope = factory.Services.CreateAsyncScope();
        var verifyDb = verifyScope.ServiceProvider.GetRequiredService<EduDbContext>();
        var storedToken = await verifyDb.RefreshTokens.SingleAsync();
        Assert.NotEqual(refreshToken, storedToken.Token);
        Assert.NotNull(storedToken.RevokedAt);
    }

    [Fact]
    public async Task StripeWebhook_RejectsRequestsWithoutValidSignature()
    {
        var response = await _client.PostAsync("/api/webhooks/stripe", new StringContent("{}", System.Text.Encoding.UTF8, "application/json"));

        Assert.Equal(System.Net.HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    public async Task StripeWebhook_RejectsInvalidSignature()
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "/api/webhooks/stripe")
        {
            Content = new StringContent("{}", System.Text.Encoding.UTF8, "application/json")
        };
        request.Headers.Add("Stripe-Signature", "t=0,v1=invalid");

        var response = await _client.SendAsync(request);

        Assert.Equal(System.Net.HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    public async Task StripeWebhook_ConfirmsPendingEnrollmentForValidPaidSession()
    {
        var userId = Guid.NewGuid();
        var courseId = Guid.NewGuid();
        const string paymentId = "cs_test_signed_payment";
        await using (var scope = _factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<EduDbContext>();
            db.Users.Add(new User
            {
                Id = userId,
                Email = $"webhook-{userId:N}@example.test",
                PasswordHash = "test-hash",
                FirstName = "Webhook",
                LastName = "Student"
            });
            db.Courses.Add(new Course
            {
                Id = courseId,
                InstructorId = Guid.NewGuid(),
                Title = "Webhook integration course",
                Description = "Test course",
                Category = "Test",
                DurationMinutes = 30
            });
            db.Enrollments.Add(new Enrollment
            {
                UserId = userId,
                CourseId = courseId,
                Plan = "Standard",
                AmountPaid = 100m,
                PaymentStatus = "Pending",
                PaymentId = paymentId
            });
            await db.SaveChangesAsync();
            Assert.Equal(paymentId, (await db.Enrollments.SingleAsync()).PaymentId);
        }

                var payload = JsonSerializer.Serialize(new
                {
                        id = "evt_test_webhook",
                        @object = "event",
                        api_version = "2025-01-27.acacia",
                        created = 1791060000,
                        request = (object?)null,
                        data = new
                        {
                                @object = new
                                {
                                        id = paymentId,
                                        @object = "checkout.session",
                                        amount_total = 10000,
                                        currency = "dzd",
                                        payment_status = "paid",
                                        metadata = new { user_id = userId, course_id = courseId, plan = "Standard" }
                                }
                        },
                        livemode = false,
                        type = "checkout.session.completed"
                });
                    var parsedStripeEvent = EventUtility.ParseEvent(payload);
                    var parsedSession = Assert.IsType<Stripe.Checkout.Session>(parsedStripeEvent.Data.Object);
                    Assert.Equal(paymentId, parsedSession.Id);
                    Assert.Equal(userId.ToString(), parsedSession.Metadata["user_id"]);
                    Assert.Equal(courseId.ToString(), parsedSession.Metadata["course_id"]);
        const string webhookSecret = "whsec_dGVzdF9zZWNyZXQ=";
        var timestamp = DateTimeOffset.UtcNow.ToUnixTimeSeconds().ToString();
        var signingKey = Encoding.UTF8.GetBytes(webhookSecret);
        var signedPayload = Encoding.UTF8.GetBytes($"{timestamp}.{payload}");
        var signatureHash = Convert.ToHexString(HMACSHA256.HashData(signingKey, signedPayload)).ToLowerInvariant();
        var signature = $"t={timestamp},v1={signatureHash}";
        using var request = new HttpRequestMessage(HttpMethod.Post, "/api/webhooks/stripe")
        {
            Content = new StringContent(payload, System.Text.Encoding.UTF8, "application/json")
        };
        request.Headers.Add("Stripe-Signature", signature);

        var response = await _client.SendAsync(request);

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        using var retry = new HttpRequestMessage(HttpMethod.Post, "/api/webhooks/stripe")
        {
            Content = new StringContent(payload, Encoding.UTF8, "application/json")
        };
        retry.Headers.Add("Stripe-Signature", signature);
        var retryResponse = await _client.SendAsync(retry);
        Assert.Equal(HttpStatusCode.OK, retryResponse.StatusCode);

        await using var verifyScope = _factory.Services.CreateAsyncScope();
        var verifyDb = verifyScope.ServiceProvider.GetRequiredService<EduDbContext>();
        var enrollment = await verifyDb.Enrollments.SingleAsync(item => item.PaymentId == paymentId);
        Assert.Equal("Completed", enrollment.PaymentStatus);
        Assert.Equal(1, await verifyDb.Notifications.CountAsync(item => item.UserId == userId));
    }

    [Theory]
    [InlineData("/api/admin/audit-logs")]
    [InlineData("/api/admin/analytics")]
    [InlineData("/api/auth/me/export")]
    public async Task ProtectedAdminAndPersonalDataEndpoints_RejectAnonymousRequests(string path)
    {
        var response = await _client.GetAsync(path);

        Assert.Equal(System.Net.HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task PaymentConfirmation_RejectsAnonymousRequests()
    {
        var response = await _client.PostAsJsonAsync("/api/progress/confirm-payment", new
        {
            courseId = Guid.NewGuid(),
            paymentId = "cs_test_anonymous"
        });

        Assert.Equal(System.Net.HttpStatusCode.Unauthorized, response.StatusCode);
    }

    private static async Task SeedLoginUserAsync(
        ApiApplicationFactory factory, string email, string password)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<EduDbContext>();
        var auth = scope.ServiceProvider.GetRequiredService<AuthService>();
        db.Users.Add(new User
        {
            Email = email,
            PasswordHash = auth.HashPassword(password),
            FirstName = "Lockout",
            LastName = "Test"
        });
        await db.SaveChangesAsync();
    }
}

internal sealed class InMemoryLoginAttemptProtector : ILoginAttemptProtector
{
    private sealed record AttemptState(int Failures, DateTimeOffset WindowEndsAt, DateTimeOffset? LockedUntil);

    private readonly object _sync = new();
    private readonly Dictionary<string, AttemptState> _states = new(StringComparer.Ordinal);
    private DateTimeOffset _now = DateTimeOffset.UtcNow;

    public Task<TimeSpan?> GetLockoutRemainingAsync(string normalizedEmail)
    {
        lock (_sync)
        {
            if (!_states.TryGetValue(normalizedEmail, out var state)
                || !state.LockedUntil.HasValue
                || state.LockedUntil.Value <= _now)
            {
                if (state?.LockedUntil <= _now)
                    _states.Remove(normalizedEmail);
                return Task.FromResult<TimeSpan?>(null);
            }

            return Task.FromResult<TimeSpan?>(state.LockedUntil.Value - _now);
        }
    }

    public Task<TimeSpan?> RegisterFailureAsync(string normalizedEmail)
    {
        lock (_sync)
        {
            if (_states.TryGetValue(normalizedEmail, out var current)
                && current.LockedUntil is DateTimeOffset lockedUntil
                && lockedUntil > _now)
            {
                return Task.FromResult<TimeSpan?>(lockedUntil - _now);
            }

            var failures = current is null || current.WindowEndsAt <= _now
                ? 1
                : current.Failures + 1;
            var windowEndsAt = current is null || current.WindowEndsAt <= _now
                ? _now.AddMinutes(15)
                : current.WindowEndsAt;
            var newLockout = failures >= 5 ? _now.AddMinutes(15) : (DateTimeOffset?)null;
            _states[normalizedEmail] = new AttemptState(failures, windowEndsAt, newLockout);
            return Task.FromResult<TimeSpan?>(newLockout.HasValue ? newLockout.Value - _now : null);
        }
    }

    public Task ResetAsync(string normalizedEmail)
    {
        lock (_sync)
            _states.Remove(normalizedEmail);
        return Task.CompletedTask;
    }

    public void Advance(TimeSpan duration)
    {
        lock (_sync)
            _now += duration;
    }
}

public sealed class ApiApplicationFactory : WebApplicationFactory<Program>
{
    private readonly string _databaseName = $"api-integration-{Guid.NewGuid():N}";
    private readonly InMemoryLoginAttemptProtector _loginAttempts = new();
    private readonly string _environment;
    private readonly string _corsAllowedOrigin;
    private readonly string? _knownProxyAddress;

    internal InMemoryLoginAttemptProtector LoginAttempts => _loginAttempts;

    public ApiApplicationFactory() : this("Testing", "http://localhost")
    {
    }

    internal ApiApplicationFactory(
        string environment, string corsAllowedOrigin, string? knownProxyAddress = null)
    {
        _environment = environment;
        _corsAllowedOrigin = corsAllowedOrigin;
        _knownProxyAddress = knownProxyAddress;
    }

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment(_environment);
        builder.ConfigureLogging(logging => logging.ClearProviders());
        builder.UseSetting("Jwt:Key", "EduPlatformIntegrationTestSecretKey2026!");
        builder.UseSetting("Cors:AllowedOrigins:0", _corsAllowedOrigin);
        if (_knownProxyAddress is not null)
            builder.UseSetting("ForwardedHeaders:KnownProxies:0", _knownProxyAddress);
        builder.UseSetting("Stripe:WebhookSecret", "whsec_dGVzdF9zZWNyZXQ=");
        builder.ConfigureServices(services =>
        {
            services.RemoveAll<ILoginAttemptProtector>();
            services.AddSingleton<ILoginAttemptProtector>(_loginAttempts);
            services.RemoveAll<IDbContextOptionsConfiguration<EduDbContext>>();
            services.RemoveAll<DbContextOptions<EduDbContext>>();
            services.RemoveAll<EduDbContext>();
            services.AddDbContext<EduDbContext>(options =>
                options.UseInMemoryDatabase(_databaseName));

            var hostedServices = services
                .Where(descriptor => descriptor.ServiceType == typeof(IHostedService)
                    && descriptor.ImplementationType == typeof(ActivityConsumer))
                .ToList();
            foreach (var descriptor in hostedServices)
                services.Remove(descriptor);
        });
    }
}
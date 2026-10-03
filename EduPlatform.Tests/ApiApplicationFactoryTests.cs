using EduPlatform.BigData.Kafka;
using EduPlatform.Core.Models;
using EduPlatform.Data.SqlServer;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Hosting;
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
    public async Task MetricsEndpoint_ReturnsPrometheusPayload()
    {
        var response = await _client.GetAsync("/metrics");
        var body = await response.Content.ReadAsStringAsync();

        Assert.True(response.IsSuccessStatusCode);
        Assert.Contains("eduplatform_http_requests_total", body);
        Assert.Contains("text/plain", response.Content.Headers.ContentType?.MediaType);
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
}

public sealed class ApiApplicationFactory : WebApplicationFactory<Program>
{
    private readonly string _databaseName = $"api-integration-{Guid.NewGuid():N}";

    public ApiApplicationFactory()
    {
    }

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Testing");
        builder.UseSetting("Jwt:Key", "EduPlatformIntegrationTestSecretKey2026!");
        builder.UseSetting("Stripe:WebhookSecret", "whsec_dGVzdF9zZWNyZXQ=");
        builder.ConfigureServices(services =>
        {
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
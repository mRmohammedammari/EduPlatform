using EduPlatform.BigData.Kafka;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using System.Net.Http.Json;
using Xunit;

namespace EduPlatform.Tests;

public class ApiApplicationFactoryTests : IClassFixture<ApiApplicationFactory>
{
    private readonly HttpClient _client;

    public ApiApplicationFactoryTests(ApiApplicationFactory factory)
    {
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
    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Testing");
        builder.UseSetting("Jwt:Key", "EduPlatformIntegrationTestSecretKey2026!");
        builder.UseSetting("Stripe:WebhookSecret", "whsec_integration_test_secret");
        builder.ConfigureServices(services =>
        {
            var hostedServices = services
                .Where(descriptor => descriptor.ServiceType == typeof(IHostedService)
                    && descriptor.ImplementationType == typeof(ActivityConsumer))
                .ToList();
            foreach (var descriptor in hostedServices)
                services.Remove(descriptor);
        });
    }
}
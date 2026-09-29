using EduPlatform.BigData.Kafka;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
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
    }
}

public sealed class ApiApplicationFactory : WebApplicationFactory<Program>
{
    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Testing");
        builder.UseSetting("Jwt:Key", "EduPlatformIntegrationTestSecretKey2026!");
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
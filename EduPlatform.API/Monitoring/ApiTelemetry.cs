using System.Diagnostics;

namespace EduPlatform.API.Monitoring;

public static class ApiTelemetry
{
    public const string ActivitySourceName = "EduPlatform.API";
    public static readonly ActivitySource Source = new(ActivitySourceName);
}

public sealed class ApiTelemetryListener : IHostedService, IDisposable
{
    private readonly ILogger<ApiTelemetryListener> _logger;
    private ActivityListener? _listener;

    public ApiTelemetryListener(ILogger<ApiTelemetryListener> logger)
    {
        _logger = logger;
    }

    public Task StartAsync(CancellationToken cancellationToken)
    {
        _listener = new ActivityListener
        {
            ShouldListenTo = source => source.Name == ApiTelemetry.ActivitySourceName,
            Sample = static (ref ActivityCreationOptions<ActivityContext> _) => ActivitySamplingResult.AllData,
            ActivityStopped = activity =>
            {
                _logger.LogInformation(
                    "Trace {TraceId} span {SpanId} {ActivityName} completed in {DurationMs}ms with status {Status}",
                    activity.TraceId,
                    activity.SpanId,
                    activity.DisplayName,
                    activity.Duration.TotalMilliseconds,
                    activity.Status);
            }
        };
        ActivitySource.AddActivityListener(_listener);
        return Task.CompletedTask;
    }

    public Task StopAsync(CancellationToken cancellationToken)
    {
        Dispose();
        return Task.CompletedTask;
    }

    public void Dispose()
    {
        _listener?.Dispose();
        _listener = null;
    }
}

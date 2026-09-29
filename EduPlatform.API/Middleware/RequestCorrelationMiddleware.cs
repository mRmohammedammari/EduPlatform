using System.Diagnostics;
using EduPlatform.API.Monitoring;

namespace EduPlatform.API.Middleware;

public class RequestCorrelationMiddleware
{
    private readonly RequestDelegate _next;
    private readonly ILogger<RequestCorrelationMiddleware> _logger;

    public RequestCorrelationMiddleware(
        RequestDelegate next,
        ILogger<RequestCorrelationMiddleware> logger)
    {
        _next = next;
        _logger = logger;
    }

    public async Task InvokeAsync(HttpContext context)
    {
        var correlationId = context.Request.Headers.TryGetValue("X-Correlation-Id", out var header)
            ? header.ToString()
            : Guid.NewGuid().ToString("N");
        context.Response.Headers["X-Correlation-Id"] = correlationId;

        var stopwatch = Stopwatch.StartNew();
        using var activity = ApiTelemetry.Source.StartActivity(
            $"{context.Request.Method} {context.Request.Path}",
            ActivityKind.Server);
        activity?.SetTag("http.request.method", context.Request.Method);
        activity?.SetTag("url.path", context.Request.Path.ToString());
        activity?.SetTag("eduplatform.correlation_id", correlationId);
        if (activity is not null)
            context.Response.Headers["X-Trace-Id"] = activity.TraceId.ToString();
        try
        {
            await _next(context);
        }
        finally
        {
            stopwatch.Stop();
            activity?.SetTag("http.response.status_code", context.Response.StatusCode);
            activity?.SetTag("server.duration_ms", stopwatch.ElapsedMilliseconds);
            if (context.Response.StatusCode >= 500)
                activity?.SetStatus(ActivityStatusCode.Error);
            var logLevel = context.Response.StatusCode >= 500
                ? LogLevel.Error
                : context.Response.StatusCode >= 400
                    ? LogLevel.Warning
                    : LogLevel.Information;
            _logger.Log(
                logLevel,
                "HTTP {Method} {Path} -> {StatusCode} in {ElapsedMs}ms; CorrelationId={CorrelationId}; UserId={UserId}; SessionId={SessionId}",
                context.Request.Method,
                context.Request.Path,
                context.Response.StatusCode,
                stopwatch.ElapsedMilliseconds,
                correlationId,
                context.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value ?? "anonymous",
                context.Request.Headers["X-Session-Id"].ToString());
        }
    }
}
using System.Diagnostics;

namespace EduPlatform.API.Monitoring;

public static class ApiTelemetry
{
    public const string ActivitySourceName = "EduPlatform.API";
    public static readonly ActivitySource Source = new(ActivitySourceName);
}

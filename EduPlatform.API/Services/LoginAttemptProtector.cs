using StackExchange.Redis;
using System.Security.Cryptography;
using System.Text;

namespace EduPlatform.API.Services;

public interface ILoginAttemptProtector
{
    Task<TimeSpan?> GetLockoutRemainingAsync(string normalizedEmail);
    Task<TimeSpan?> RegisterFailureAsync(string normalizedEmail);
    Task ResetAsync(string normalizedEmail);
}

public sealed class RedisLoginAttemptProtector : ILoginAttemptProtector, IDisposable
{
    private const int DefaultThreshold = 5;
    private const int DefaultWindowMinutes = 15;

    private const string RegisterFailureScript = """
        if redis.call('EXISTS', KEYS[2]) == 1 then
            return math.max(redis.call('TTL', KEYS[2]), 1)
        end
        local failures = redis.call('INCR', KEYS[1])
        if failures == 1 then
            redis.call('EXPIRE', KEYS[1], ARGV[1])
        end
        if failures >= tonumber(ARGV[2]) then
            redis.call('SET', KEYS[2], '1', 'EX', ARGV[1])
            return tonumber(ARGV[1])
        end
        return 0
        """;

    private const string ResetScript = """
        redis.call('DEL', KEYS[1], KEYS[2])
        return 1
        """;

    private readonly ConnectionMultiplexer _connection;
    private readonly IDatabase _database;
    private readonly byte[] _emailHashKey;
    private readonly int _threshold;
    private readonly int _windowSeconds;

    public RedisLoginAttemptProtector(IConfiguration configuration)
    {
        _threshold = ReadPositiveSetting(configuration, "Auth:LockoutThreshold", DefaultThreshold);
        var windowMinutes = ReadPositiveSetting(
            configuration, "Auth:LockoutWindowMinutes", DefaultWindowMinutes);
        _windowSeconds = checked(windowMinutes * 60);
        var jwtKey = configuration["Jwt:Key"]
            ?? throw new InvalidOperationException("Jwt:Key must be configured for login lockout storage.");
        _emailHashKey = SHA256.HashData(Encoding.UTF8.GetBytes($"EduPlatform:LoginLockout:{jwtKey}"));

        var options = ConfigurationOptions.Parse(
            configuration["Redis:ConnectionString"] ?? "localhost:6379");
        options.AbortOnConnectFail = false;
        _connection = ConnectionMultiplexer.Connect(options);
        _database = _connection.GetDatabase();
    }

    public async Task<TimeSpan?> GetLockoutRemainingAsync(string normalizedEmail)
    {
        var (_, lockoutKey) = GetKeys(normalizedEmail);
        var remaining = await _database.KeyTimeToLiveAsync(lockoutKey);
        return remaining.HasValue && remaining.Value > TimeSpan.Zero ? remaining : null;
    }

    public async Task<TimeSpan?> RegisterFailureAsync(string normalizedEmail)
    {
        var (failureKey, lockoutKey) = GetKeys(normalizedEmail);
        var result = await _database.ScriptEvaluateAsync(
            RegisterFailureScript,
            [failureKey, lockoutKey],
            [ _windowSeconds, _threshold ]);
        var remainingSeconds = (long)result;
        return remainingSeconds > 0 ? TimeSpan.FromSeconds(remainingSeconds) : null;
    }

    public async Task ResetAsync(string normalizedEmail)
    {
        var (failureKey, lockoutKey) = GetKeys(normalizedEmail);
        await _database.ScriptEvaluateAsync(ResetScript, [failureKey, lockoutKey]);
    }

    public void Dispose() => _connection.Dispose();

    private (RedisKey Failure, RedisKey Lockout) GetKeys(string normalizedEmail)
    {
        var digest = Convert.ToHexString(
            HMACSHA256.HashData(_emailHashKey, Encoding.UTF8.GetBytes(normalizedEmail)));
        var prefix = $"auth:login:{{{digest}}}";
        return ($"{prefix}:failures", $"{prefix}:lockout");
    }

    private static int ReadPositiveSetting(IConfiguration configuration, string key, int fallback)
    {
        return int.TryParse(configuration[key], out var value) && value > 0
            ? value
            : fallback;
    }
}

using Minio;
using Minio.DataModel.Args;

namespace EduPlatform.API.Services;

public interface IAssetStorage
{
    Task SaveAsync(string key, Stream content, CancellationToken cancellationToken = default);
    Task DeleteAsync(string key, CancellationToken cancellationToken = default);
    bool Exists(string key);
    string GetPath(string key);
    Task<Stream?> OpenReadAsync(string key, CancellationToken cancellationToken = default);
    string GetPublicUrl(string key, string fallbackBaseUrl);
}

public sealed class LocalAssetStorage : IAssetStorage
{
    private readonly string _rootPath;

    public LocalAssetStorage(IWebHostEnvironment environment, IConfiguration configuration)
    {
        _rootPath = configuration["Storage:LocalRoot"]
            ?? environment.WebRootPath
            ?? Path.Combine(environment.ContentRootPath, "wwwroot");
    }

    public LocalAssetStorage(string rootPath)
    {
        _rootPath = rootPath;
    }

    public async Task SaveAsync(string key, Stream content, CancellationToken cancellationToken = default)
    {
        var path = GetPath(key);
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        await using var output = File.Create(path);
        await content.CopyToAsync(output, cancellationToken);
    }

    public Task DeleteAsync(string key, CancellationToken cancellationToken = default)
    {
        var path = GetPath(key);
        if (File.Exists(path))
            File.Delete(path);
        return Task.CompletedTask;
    }

    public bool Exists(string key) => File.Exists(GetPath(key));

    public Task<Stream?> OpenReadAsync(string key, CancellationToken cancellationToken = default)
    {
        var path = GetPath(key);
        return Task.FromResult<Stream?>(File.Exists(path) ? File.OpenRead(path) : null);
    }

    public string GetPublicUrl(string key, string fallbackBaseUrl) =>
        $"{fallbackBaseUrl.TrimEnd('/')}/{key.Replace('\\', '/')}";

    public string GetPath(string key)
    {
        var normalizedKey = key.Replace('/', Path.DirectorySeparatorChar).Replace('\\', Path.DirectorySeparatorChar);
        var root = Path.GetFullPath(_rootPath);
        var path = Path.GetFullPath(Path.Combine(root, normalizedKey));
        if (!path.StartsWith(root + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase))
            throw new ArgumentException("Asset key escapes the storage root.", nameof(key));
        return path;
    }
}

public sealed class MinioAssetStorage : IAssetStorage
{
    private readonly IMinioClient _client;
    private readonly string _bucket;
    private readonly string _publicBaseUrl;
    private readonly string? _publicMediaPolicy;

    public MinioAssetStorage(IConfiguration configuration)
    {
        var endpoint = configuration["Storage:S3:Endpoint"]
            ?? throw new InvalidOperationException("Storage:S3:Endpoint is required when Storage:Provider is Minio.");
        var accessKey = configuration["Storage:S3:AccessKey"]
            ?? throw new InvalidOperationException("Storage:S3:AccessKey is required when Storage:Provider is Minio.");
        var secretKey = configuration["Storage:S3:SecretKey"]
            ?? throw new InvalidOperationException("Storage:S3:SecretKey is required when Storage:Provider is Minio.");
        _bucket = configuration["Storage:S3:Bucket"] ?? "eduplatform-assets";
        _publicBaseUrl = configuration["Storage:S3:PublicBaseUrl"] ?? endpoint.TrimEnd('/');
        _publicMediaPolicy = configuration.GetValue<bool>("Storage:S3:PublicMediaRead")
            ? BuildPublicMediaPolicy(_bucket)
            : null;

        var builder = new MinioClient()
            .WithEndpoint(endpoint)
            .WithCredentials(accessKey, secretKey);
        if (configuration.GetValue<bool>("Storage:S3:UseSsl"))
            builder = builder.WithSSL();
        _client = builder.Build();
    }

    public async Task SaveAsync(string key, Stream content, CancellationToken cancellationToken = default)
    {
        if (!await _client.BucketExistsAsync(new BucketExistsArgs().WithBucket(_bucket), cancellationToken))
        {
            await _client.MakeBucketAsync(
                new MakeBucketArgs().WithBucket(_bucket), cancellationToken);
        }
        if (_publicMediaPolicy is not null)
        {
            await _client.SetPolicyAsync(
            new SetPolicyArgs().WithBucket(_bucket).WithPolicy(_publicMediaPolicy),
            cancellationToken);
        }

        await using var buffered = new MemoryStream();
        await content.CopyToAsync(buffered, cancellationToken);
        buffered.Position = 0;
        await _client.PutObjectAsync(new PutObjectArgs()
            .WithBucket(_bucket)
            .WithObject(key)
            .WithStreamData(buffered)
            .WithObjectSize(buffered.Length), cancellationToken);
    }

    public Task DeleteAsync(string key, CancellationToken cancellationToken = default) =>
        _client.RemoveObjectAsync(new RemoveObjectArgs().WithBucket(_bucket).WithObject(key), cancellationToken);

    public bool Exists(string key) => throw new NotSupportedException("Use OpenReadAsync for MinIO existence checks.");

    public string GetPath(string key) => throw new NotSupportedException("MinIO assets do not have a local path.");

    public async Task<Stream?> OpenReadAsync(string key, CancellationToken cancellationToken = default)
    {
        var output = new MemoryStream();
        try
        {
            await _client.GetObjectAsync(new GetObjectArgs()
                .WithBucket(_bucket)
                .WithObject(key)
                .WithCallbackStream(stream => stream.CopyTo(output)), cancellationToken);
            output.Position = 0;
            return output;
        }
        catch
        {
            await output.DisposeAsync();
            return null;
        }
    }

    public string GetPublicUrl(string key, string fallbackBaseUrl) =>
        $"{_publicBaseUrl.TrimEnd('/')}/{_bucket}/{key}";

        private static string BuildPublicMediaPolicy(string bucket) => $$"""
                {
                    "Version": "2012-10-17",
                    "Statement": [
                        {
                            "Effect": "Allow",
                            "Principal": { "AWS": ["*"] },
                            "Action": ["s3:GetObject"],
                            "Resource": [
                                "arn:aws:s3:::{{bucket}}/uploads/courses/*/thumbnail.jpg",
                                "arn:aws:s3:::{{bucket}}/uploads/courses/*/thumbnail.jpeg",
                                "arn:aws:s3:::{{bucket}}/uploads/courses/*/thumbnail.png",
                                "arn:aws:s3:::{{bucket}}/uploads/courses/*/thumbnail.webp",
                                "arn:aws:s3:::{{bucket}}/uploads/courses/*.mp4",
                                "arn:aws:s3:::{{bucket}}/uploads/courses/*.webm",
                                "arn:aws:s3:::{{bucket}}/uploads/courses/*.ogg",
                                "arn:aws:s3:::{{bucket}}/uploads/courses/*/subtitles/*.vtt"
                            ]
                        }
                    ]
                }
                """;
}

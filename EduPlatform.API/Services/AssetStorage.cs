namespace EduPlatform.API.Services;

public interface IAssetStorage
{
    Task SaveAsync(string key, Stream content, CancellationToken cancellationToken = default);
    Task DeleteAsync(string key, CancellationToken cancellationToken = default);
    bool Exists(string key);
    string GetPath(string key);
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

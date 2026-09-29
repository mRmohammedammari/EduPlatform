using EduPlatform.API.Services;
using Xunit;

namespace EduPlatform.Tests;

public class AssetStorageTests
{
    [Fact]
    public async Task SaveAsync_WritesAssetUnderStorageRoot()
    {
        var root = CreateTemporaryDirectory();
        try
        {
            var storage = new LocalAssetStorage(root);
            await using var content = new MemoryStream("asset-content"u8.ToArray());

            await storage.SaveAsync("uploads/course/file.txt", content);

            var path = storage.GetPath("uploads/course/file.txt");
            Assert.True(storage.Exists("uploads/course/file.txt"));
            Assert.Equal("asset-content", await File.ReadAllTextAsync(path));
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }
    }

    [Fact]
    public void GetPath_RejectsTraversalOutsideStorageRoot()
    {
        var storage = new LocalAssetStorage(CreateTemporaryDirectory());

        Assert.Throws<ArgumentException>(() => storage.GetPath("../outside.txt"));
    }

    private static string CreateTemporaryDirectory()
    {
        var path = Path.Combine(Path.GetTempPath(), "eduplatform-assets-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(path);
        return path;
    }
}
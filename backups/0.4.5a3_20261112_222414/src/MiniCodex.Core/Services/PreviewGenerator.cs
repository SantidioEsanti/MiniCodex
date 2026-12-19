using System.Text.Json;
using System.Text.Json.Serialization;

namespace MiniCodex.Core.Services;

public class PreviewGenerator : IPreviewGenerator
{
    // Bumped only when the render algorithm changes. Base orientation is tracked separately.
    private const string RendererVersion = "0.2.3c";

    private readonly IPreviewRenderer _renderer;
    private readonly IMeshGeometryLoader _loader;
    private readonly string _cacheDir;
    private readonly PreviewGeneratorOptions _options;

    public PreviewGenerator(
        IPreviewRenderer renderer,
        IMeshGeometryLoader loader,
        string cacheDir,
        PreviewGeneratorOptions? options = null)
    {
        _renderer = renderer;
        _loader = loader;
        _cacheDir = cacheDir;
        _options = options ?? new PreviewGeneratorOptions();
    }

    public async Task<IReadOnlyList<string?>> EnsurePreviewsAsync(
        string modelId,
        string meshPath,
        DateTime sourceUpdatedAt,
        float baseYawDegrees = 0f,
        float basePitchDegrees = 0f,
        bool forceRegenerate = false,
        CancellationToken ct = default)
    {
        return await Task.Run(
            () => GenerateAll(modelId, meshPath, sourceUpdatedAt,
                              baseYawDegrees, basePitchDegrees, forceRegenerate, ct),
            ct);
    }

    private IReadOnlyList<string?> GenerateAll(
        string modelId, string meshPath, DateTime sourceUpdatedAt,
        float baseYaw, float basePitch, bool forceRegenerate, CancellationToken ct)
    {
        var results = new string?[_options.YawDegrees.Length];
        var modelDir = Path.Combine(_cacheDir, modelId);
        Directory.CreateDirectory(modelDir);

        var metaPath = Path.Combine(modelDir, "metadata.json");
        CacheMetadata? meta = null;
        if (File.Exists(metaPath))
        {
            try { meta = JsonSerializer.Deserialize<CacheMetadata>(File.ReadAllText(metaPath)); } catch { }
        }

        var needsRegen =
            forceRegenerate ||
            meta == null ||
            meta.RendererVersion != RendererVersion ||
            meta.SourceUpdatedAt < sourceUpdatedAt ||
            Math.Abs(meta.BaseYaw - baseYaw) > 0.01f ||
            Math.Abs(meta.BasePitch - basePitch) > 0.01f;

        for (int i = 0; i < _options.YawDegrees.Length; i++)
        {
            if (ct.IsCancellationRequested) return results;
            var pngPath = Path.Combine(modelDir, $"{(int)_options.YawDegrees[i]}.png");
            if (needsRegen || !File.Exists(pngPath))
            {
                var yaw = _options.YawDegrees[i] + baseYaw;
                var pitch = _options.PitchDegrees + basePitch;
                pngPath = RenderOne(meshPath, yaw, pitch, pngPath, ct);
            }
            results[i] = File.Exists(pngPath) ? pngPath : null;
        }

        if (needsRegen)
        {
            var newMeta = new CacheMetadata
            {
                ModelId = modelId,
                SourcePath = meshPath,
                SourceUpdatedAt = sourceUpdatedAt,
                GeneratedAt = DateTime.UtcNow,
                RendererVersion = RendererVersion,
                BaseYaw = baseYaw,
                BasePitch = basePitch,
            };
            File.WriteAllText(metaPath, JsonSerializer.Serialize(newMeta, new JsonSerializerOptions { WriteIndented = true }));
        }
        return results;
    }

    private string RenderOne(string meshPath, float yaw, float pitch, string outPath, CancellationToken ct)
    {
        var geometry = _loader.LoadGeometry(meshPath);
        if (geometry == null || geometry.TriangleCount == 0) return outPath;
        if (ct.IsCancellationRequested) return outPath;

        var png = _renderer.Render(geometry, _options.Width, _options.Height, yaw, pitch);
        File.WriteAllBytes(outPath, png);
        return outPath;
    }

    private class CacheMetadata
    {
        [JsonPropertyName("modelId")] public string ModelId { get; set; } = string.Empty;
        [JsonPropertyName("sourcePath")] public string SourcePath { get; set; } = string.Empty;
        [JsonPropertyName("sourceUpdatedAt")] public DateTime SourceUpdatedAt { get; set; }
        [JsonPropertyName("generatedAt")] public DateTime GeneratedAt { get; set; }
        [JsonPropertyName("rendererVersion")] public string? RendererVersion { get; set; }
        [JsonPropertyName("baseYaw")] public float BaseYaw { get; set; }
        [JsonPropertyName("basePitch")] public float BasePitch { get; set; }
    }
}
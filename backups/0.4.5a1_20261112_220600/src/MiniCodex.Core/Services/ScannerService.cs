using MiniCodex.Core.Models;
using MiniCodex.Core.Repositories;

namespace MiniCodex.Core.Services;

public class ScannerService : IScannerService
{
    private readonly IMeshLoader _meshLoader;
    private readonly IModelRepository _modelRepo;
    private readonly IModelFileRepository _fileRepo;

    public ScannerService(IMeshLoader meshLoader, IModelRepository modelRepo, IModelFileRepository fileRepo)
    {
        _meshLoader = meshLoader;
        _modelRepo = modelRepo;
        _fileRepo = fileRepo;
    }

    public async Task ScanAsync(
        IEnumerable<string> rootFolders,
        IProgress<ScanProgress>? progress = null,
        CancellationToken ct = default)
    {
        var report = progress ?? new Progress<ScanProgress>();
        var state = new ScanProgress();

        var files = new List<FileInfo>();
        foreach (var root in rootFolders)
        {
            if (!Directory.Exists(root))
            {
                state.Errors++;
                state.LastError = $"Folder not found: {root}";
                report.Report(state);
                continue;
            }

            try
            {
                foreach (var file in Directory.EnumerateFiles(root, "*.*", SearchOption.AllDirectories))
                {
                    var ext = Path.GetExtension(file).TrimStart('.').ToLowerInvariant();
                    if (_meshLoader.SupportedExtensions.Contains(ext))
                    {
                        files.Add(new FileInfo(file));
                        if (ct.IsCancellationRequested) return;
                    }
                }
            }
            catch (Exception ex)
            {
                state.Errors++;
                state.LastError = ex.Message;
                report.Report(state);
            }
        }

        state.TotalFiles = files.Count;
        report.Report(state);

        foreach (var fi in files)
        {
            if (ct.IsCancellationRequested) return;

            state.CurrentFile = fi.FullName;
            try
            {
                var existing = await _fileRepo.GetByPathAsync(fi.FullName, ct);
                if (existing != null &&
                    existing.FileSizeBytes == fi.Length &&
                    existing.LastWriteTimeUtc == fi.LastWriteTimeUtc)
                {
                    state.Skipped++;
                }
                else
                {
                    var info = _meshLoader.Load(fi.FullName);
                    if (info == null)
                    {
                        state.Errors++;
                        state.LastError = $"Parse failed: {fi.FullName}";
                    }
                    else if (existing != null)
                    {
                        existing.FileSizeBytes = info.FileSizeBytes;
                        existing.LastWriteTimeUtc = fi.LastWriteTimeUtc;
                        existing.PolygonCount = info.PolygonCount;
                        await _fileRepo.UpsertAsync(existing, ct);

                        var model = await _modelRepo.GetAsync(existing.ModelId, ct);
                        if (model != null)
                        {
                            model.UpdatedAt = DateTime.UtcNow;
                            await _modelRepo.UpsertAsync(model, ct);
                        }
                        state.Updated++;
                    }
                    else
                    {
                        var model = new Model
                        {
                            Title = Path.GetFileNameWithoutExtension(fi.Name),
                            CreatedAt = DateTime.UtcNow,
                            UpdatedAt = DateTime.UtcNow,
                        };
                        await _modelRepo.UpsertAsync(model, ct);

                        var newFile = new ModelFile
                        {
                            ModelId = model.Id,
                            Path = fi.FullName,
                            FileRole = "main",
                            FileSizeBytes = info.FileSizeBytes,
                            PolygonCount = info.PolygonCount,
                            LastWriteTimeUtc = fi.LastWriteTimeUtc,
                        };
                        await _fileRepo.UpsertAsync(newFile, ct);

                        model.PrimaryModelFileId = newFile.Id;
                        await _modelRepo.UpsertAsync(model, ct);

                        state.Added++;
                    }
                }
            }
            catch (Exception ex)
            {
                state.Errors++;
                state.LastError = $"{fi.Name}: {ex.Message}";
            }

            state.ProcessedFiles++;
            report.Report(state);
        }
    }
}
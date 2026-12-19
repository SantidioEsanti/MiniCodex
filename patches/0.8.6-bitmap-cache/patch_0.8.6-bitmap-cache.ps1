# patch_0.8.6-bitmap-cache.ps1 - Fix: add BitmapCache (400MB LRU) to reduce warm reload 14s -> ~300ms

$version = '0.8.6-bitmap-cache'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.8.6-bitmap-cache STARTING ==="
$ErrorActionPreference = 'Stop'

function Log {
    param([string]$msg)
    $line = '[' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '] ' + $msg
    Write-Host $line
    [System.IO.File]::AppendAllText($logPath, $line + [Environment]::NewLine, [System.Text.Encoding]::UTF8)
}

function Assert {
    param([bool]$cond, [string]$msg)
    if (-not $cond) { throw ("ASSERT FAILED: " + $msg) }
}

function Replace-Exact {
    param([string]$path, [string]$old, [string]$new, [string]$label)
    if (-not (Test-Path -LiteralPath $path)) { throw ("file missing: " + $path) }
    $bytes = [System.IO.File]::ReadAllBytes($path)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $content = [System.IO.File]::ReadAllText($path)
    $isCrlf = $content.Contains("`r`n")
    $contentNorm = $content -replace "`r`n", "`n"
    $oldNorm = $old -replace "`r`n", "`n"
    $newNorm = $new -replace "`r`n", "`n"
    $cnt = [regex]::Matches($contentNorm, [regex]::Escape($oldNorm)).Count
    Assert ($cnt -eq 1) ("Replace-Exact [" + $label + "]: expected 1, found " + $cnt)
    $newContentNorm = $contentNorm.Replace($oldNorm, $newNorm)
    $newContent = $newContentNorm
    if ($isCrlf) { $newContent = $newContent -replace "`n", "`r`n" }
    $enc = [System.Text.UTF8Encoding]::new($hasBom)
    [System.IO.File]::WriteAllText($path, $newContent, $enc)
    Log ("  replaced [" + $label + "]")
}

if (-not (Test-Path -LiteralPath $patchDir)) { New-Item -ItemType Directory -Force -Path $patchDir | Out-Null }
if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Force -Path $backupDir | Out-Null }
Set-Location -LiteralPath $projectRoot

$servicesDir = Join-Path $projectRoot 'src\MiniCodex.App\Services'
$appServicesPath = Join-Path $projectRoot 'src\MiniCodex.App\AppServices.cs'
$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardViewModel.cs'
$libVmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\LibraryViewModel.cs'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$cachePath = Join-Path $servicesDir 'BitmapCache.cs'

Log ("projectRoot=" + $projectRoot + " version=" + $version)
Log ("backupDir=" + $backupDir)

Log "STEP 1: backup"
Assert (Test-Path -LiteralPath $appServicesPath) ("missing " + $appServicesPath)
Assert (Test-Path -LiteralPath $vmPath) ("missing " + $vmPath)
Assert (Test-Path -LiteralPath $libVmPath) ("missing " + $libVmPath)
Copy-Item -LiteralPath $appServicesPath -Destination (Join-Path $backupDir 'AppServices.cs') -Force
Copy-Item -LiteralPath $vmPath -Destination (Join-Path $backupDir 'ModelCardViewModel.cs') -Force
Copy-Item -LiteralPath $libVmPath -Destination (Join-Path $backupDir 'LibraryViewModel.cs') -Force
Log "  backup AppServices.cs"
Log "  backup ModelCardViewModel.cs"
Log "  backup LibraryViewModel.cs"
if (Test-Path -LiteralPath $changelogPath) {
    Copy-Item -LiteralPath $changelogPath -Destination (Join-Path $backupDir 'CHANGELOG.md') -Force
    Log "  backup CHANGELOG.md"
} else {
    Log "  CHANGELOG.md not found; skip backup"
}

Log "STEP 2: create BitmapCache service"
if (Test-Path -LiteralPath $cachePath) { throw "BitmapCache.cs already exists" }
$cacheContent = @'
using System;
using System.Collections.Generic;
using Avalonia.Media.Imaging;

namespace MiniCodex.App.Services;

public class BitmapCache
{
    private sealed class CacheEntry
    {
        public string Key = string.Empty;
        public Bitmap Bitmap = null!;
        public long Size;
    }

    private readonly object _lock = new object();
    private readonly Dictionary<string, LinkedListNode<CacheEntry>> _dict = new Dictionary<string, LinkedListNode<CacheEntry>>();
    private readonly LinkedList<CacheEntry> _lru = new LinkedList<CacheEntry>();
    private readonly long _maxSize;
    private long _currentSize;

    public BitmapCache(long maxSizeBytes = 400L * 1024L * 1024L)
    {
        _maxSize = maxSizeBytes;
    }

    public bool TryGet(string key, out Bitmap? bmp)
    {
        lock (_lock)
        {
            if (_dict.TryGetValue(key, out var node))
            {
                _lru.Remove(node);
                _lru.AddFirst(node);
                bmp = node.Value.Bitmap;
                return true;
            }
        }
        bmp = null;
        return false;
    }

    public void Add(string key, Bitmap bitmap)
    {
        if (bitmap == null) return;
        long size = (long)bitmap.PixelSize.Width * bitmap.PixelSize.Height * 4L;

        lock (_lock)
        {
            if (_dict.ContainsKey(key)) return;

            var entry = new CacheEntry { Key = key, Bitmap = bitmap, Size = size };
            var node = _lru.AddFirst(entry);
            _dict[key] = node;
            _currentSize += size;

            while (_currentSize > _maxSize && _lru.Last != null)
            {
                var last = _lru.Last;
                _lru.RemoveLast();
                _dict.Remove(last.Value.Key);
                _currentSize -= last.Value.Size;
                // Do NOT Dispose() here: UI may still reference it. GC will collect.
            }
        }
    }
}
'@
if (-not (Test-Path -LiteralPath $servicesDir)) { New-Item -ItemType Directory -Force -Path $servicesDir | Out-Null }
[System.IO.File]::WriteAllText($cachePath, $cacheContent, [System.Text.UTF8Encoding]::new($false))
Log "  created BitmapCache.cs"

Log "STEP 3: register BitmapCache in AppServices"
$asOld1 = @'
    public static IIntegrationService? IntegrationService { get; private set; }
    public static AppPaths? Paths { get; private set; }
'@
$asNew1 = @'
    public static IIntegrationService? IntegrationService { get; private set; }
    public static AppPaths? Paths { get; private set; }
    public static BitmapCache? BitmapCache { get; private set; }
'@
Replace-Exact $appServicesPath $asOld1 $asNew1 "AppServices BitmapCache property"

$asOld2 = @'
        TagService = new TagService(new TagRepository(Factory), ModelTags);
        CollectionService = new CollectionService(new CollectionRepository(Factory));
'@
$asNew2 = @'
        TagService = new TagService(new TagRepository(Factory), ModelTags);
        CollectionService = new CollectionService(new CollectionRepository(Factory));
        BitmapCache = new BitmapCache();
'@
Replace-Exact $appServicesPath $asOld2 $asNew2 "AppServices BitmapCache init"

Log "STEP 4: add bitmapCache param to ModelCardViewModel and use in LoadDetailsAsync"
$vmOld1 = @'
    private readonly IIntegrationService? _integration;

    public ModelCardViewModel(
        Model model,
        Action<Model> onOpen,
        Action<Model> onAddTag,
        Action<Model> onRemoveFromLibrary,
        IIntegrationService? integration,
        bool hasSlicer,
        bool hasEditor,
        Action<ModelCardViewModel, bool, bool>? onClick = null)
    {
'@
$vmNew1 = @'
    private readonly IIntegrationService? _integration;
    private readonly BitmapCache? _bitmapCache;

    public ModelCardViewModel(
        Model model,
        Action<Model> onOpen,
        Action<Model> onAddTag,
        Action<Model> onRemoveFromLibrary,
        IIntegrationService? integration,
        bool hasSlicer,
        bool hasEditor,
        Action<ModelCardViewModel, bool, bool>? onClick = null,
        BitmapCache? bitmapCache = null)
    {
'@
Replace-Exact $vmPath $vmOld1 $vmNew1 "ModelCardViewModel ctor bitmapCache param"

$vmOld2 = @'
        _integration = integration;
        _onClick = onClick;
'@
$vmNew2 = @'
        _integration = integration;
        _bitmapCache = bitmapCache;
        _onClick = onClick;
'@
Replace-Exact $vmPath $vmOld2 $vmNew2 "ModelCardViewModel assign bitmapCache"

$vmOld3 = @'
                var bmp = await System.Threading.Tasks.Task.Run(() =>
                {
                    try
                    {
                        using var stream = File.OpenRead(localPath);
                        return new Bitmap(stream);
                    }
                    catch (Exception ex)
                    {
                        MiniCodex.Core.Logging.Log.Exception("[ModelCard] Failed to load preview: " + localPath, ex);
                        return (Bitmap?)null;
                    }
                }, ct);
'@
$vmNew3 = @'
                var bmp = await System.Threading.Tasks.Task.Run(() =>
                {
                    if (_bitmapCache != null && _bitmapCache.TryGet(localPath, out var cachedBmp))
                    {
                        return cachedBmp;
                    }
                    try
                    {
                        using var stream = File.OpenRead(localPath);
                        var newBmp = new Bitmap(stream);
                        if (_bitmapCache != null) _bitmapCache.Add(localPath, newBmp);
                        return newBmp;
                    }
                    catch (Exception ex)
                    {
                        MiniCodex.Core.Logging.Log.Exception("[ModelCard] Failed to load preview: " + localPath, ex);
                        return (Bitmap?)null;
                    }
                }, ct);
'@
Replace-Exact $vmPath $vmOld3 $vmNew3 "LoadDetailsAsync BitmapCache lookup and add"

Log "STEP 5: pass AppServices.BitmapCache in LibraryViewModel"
$libOld = @'
                var card = new ModelCardViewModel(m, OnOpenRequested, OnAddTagForModel, OnRemoveFromLibrary,
                    _integration, _hasSlicer, _hasEditor, OnCardClickedInternal);
'@
$libNew = @'
                var card = new ModelCardViewModel(m, OnOpenRequested, OnAddTagForModel, OnRemoveFromLibrary,
                    _integration, _hasSlicer, _hasEditor, OnCardClickedInternal, AppServices.BitmapCache);
'@
Replace-Exact $libVmPath $libOld $libNew "LibraryViewModel pass BitmapCache"

Log "STEP 6: build gatekeeper (App.csproj R22)"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1 | Out-String
Log $buildOut
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 7: CHANGELOG prepend entry and marker"
if (Test-Path -LiteralPath $changelogPath) {
    $changelog = [System.IO.File]::ReadAllText($changelogPath)
    $marker = "<!-- patch 0.8.6-bitmap-cache applied -->"
    if ($changelog.Contains($marker)) {
        Log "  marker already present; skip"
    } else {
        $date = Get-Date -Format 'yyyy-MM-dd'
        $entry = "## [$version] - $date`r`n`r`n### Added`r`n- BitmapCache service (400MB LRU) for preview Bitmaps. Warm reload of 1000 cards expected to drop from 2.5-5s to ~300ms. Cache eviction removes reference without Dispose to avoid UI ObjectDisposedException; GC handles cleanup.`r`n`r`n$marker`r`n`r`n"
        $bytes = [System.IO.File]::ReadAllBytes($changelogPath)
        $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
        $enc = [System.Text.UTF8Encoding]::new($hasBom)
        [System.IO.File]::WriteAllText($changelogPath, ($entry + $changelog), $enc)
        Log "  prepend entry + marker"
    }
} else {
    Log "  CHANGELOG.md not found; skip"
}

Log ""
Log "=== patch 0.8.6-bitmap-cache DONE ==="
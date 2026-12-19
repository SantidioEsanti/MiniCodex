# patch_0.7.0b.ps1 - Modularize ModelCardPageViewModel: extract Assets domain to .Assets.cs partial

$version = '0.7.0b'
$projectRoot = 'D:\AI\MiniCodex'
if ($PSScriptRoot) {
    $candidate = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    if (Test-Path -LiteralPath (Join-Path $candidate 'CHANGELOG.md')) { $projectRoot = $candidate }
}
Set-Location -LiteralPath $projectRoot
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $patchDir)) { New-Item -ItemType Directory -Path $patchDir -Force | Out-Null }

function Log {
    param([string]$Message)
    $ts = Get-Date -Format 'HH:mm:ss'
    $line = '[' + $ts + '] ' + $Message
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Assert {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw ('Assert failed: ' + $Message) }
}

function Remove-Block {
    param([string]$Path, [string]$StartPattern, [string]$EndPattern)
    $text = [System.IO.File]::ReadAllText($Path)
    $startMatches = [regex]::Matches($text, $StartPattern)
    $endMatches = [regex]::Matches($text, $EndPattern)
    if ($startMatches.Count -ne 1) { throw ('Remove-Block start not unique in ' + $Path + ', count=' + $startMatches.Count) }
    if ($endMatches.Count -ne 1) { throw ('Remove-Block end not unique in ' + $Path + ', count=' + $endMatches.Count) }
    $startIdx = $startMatches[0].Index
    $endIdx = $endMatches[0].Index
    if ($endIdx -le $startIdx) { throw 'Remove-Block: end before start' }
    $removed = $text.Substring($startIdx, $endIdx - $startIdx)
    $newText = $text.Substring(0, $startIdx) + $text.Substring($endIdx)
    [System.IO.File]::WriteAllText($Path, $newText, [System.Text.UTF8Encoding]::new($false))
    $removedLines = ([regex]::Matches($removed, "`n")).Count
    Log ('  removed: ' + $removed.Length + ' chars, ~' + $removedLines + ' lines')
}

Write-Host '=== MiniCodex patch 0.7.0b STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.cs'
$assetsPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.Assets.cs'
$testsCsproj = Join-Path $projectRoot 'src\MiniCodex.Tests\MiniCodex.Tests.csproj'
Assert (Test-Path -LiteralPath $changelogPath) 'CHANGELOG.md missing'
Assert (Test-Path -LiteralPath $vmPath) 'ModelCardPageViewModel.cs missing'
Assert (Test-Path -LiteralPath $testsCsproj) 'MiniCodex.Tests.csproj missing'
if (Test-Path -LiteralPath $assetsPath) { throw ('Assets partial already exists: ' + $assetsPath) }
Copy-Item -LiteralPath $changelogPath -Destination $backupDir
Copy-Item -LiteralPath $vmPath -Destination $backupDir
Log ('  backup: ' + $changelogPath)
Log ('  backup: ' + $vmPath)
$vmLinesBefore = (Get-Content -LiteralPath $vmPath).Count
Log ('  main file lines before: ' + $vmLinesBefore)

# STEP 2: Create .Assets.cs partial
Log 'STEP 2: Create ModelCardPageViewModel.Assets.cs'
$assetsContent = @'
// ModelCardPageViewModel.Assets.cs - Assets domain (partial class)
using System.Collections.ObjectModel;
using System.Diagnostics;
using Avalonia;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Media.Imaging;

namespace MiniCodex.App.ViewModels;

public partial class ModelCardPageViewModel
{
    // Asset texts (group 1)
    public string AddFileButtonText => Loc("Card.Assoc.AddFile", "Add file");
    public string AutoLinkButtonText => Loc("Card.Assoc.AutoLink", "Auto-link");
    public string DropHintText => Loc("Card.Assoc.DropHint", "Drop files here to attach");
    public string RemoveAssetText => Loc("Card.Assoc.Remove", "Remove");
    public string AssetStatusText { get; private set; } = string.Empty;

    // Asset collections
    public ObservableCollection<AssetRowViewModel> AssetRows { get; } = new();
    public ObservableCollection<AssetRowViewModel> ReferenceAssets { get; } = new();
    public ObservableCollection<AssetRowViewModel> PhotoAssets { get; } = new();
    public ObservableCollection<AssetRowViewModel> OtherAssets { get; } = new();

    public bool HasReferenceAssets => ReferenceAssets.Count > 0;
    public bool HasPhotoAssets => PhotoAssets.Count > 0;
    public bool HasOtherAssets => OtherAssets.Count > 0;

    // Column headers / drop hints
    public string ReferenceColumnHeader => Loc("Card.AssetType.Reference", "Reference");
    public string PhotoColumnHeader => Loc("Card.AssetType.Photo", "Photo");
    public string OtherColumnHeader => Loc("Card.Asset.OtherHeader", "Other");
    public string DropReferenceHintText => Loc("Card.Assoc.DropReference", "Drop reference here");
    public string DropPhotoHintText => Loc("Card.Assoc.DropPhoto", "Drop photo here");
    public string DropOtherHintText => Loc("Card.Asset.DropOther", "Drop other files here");

    // Asset context menu labels
    public string AssetOpenText => Loc("Card.Asset.Context.Open", "Open (full screen)");
    public string AssetOpenExternalText => Loc("Card.Asset.Context.OpenExternal", "Open with default viewer");
    public string AssetOpenInExplorerText => Loc("Card.Asset.Context.OpenInExplorer", "Open in Explorer");
    public string AssetCopyPathText => Loc("Card.Asset.Context.CopyPath", "Copy path");
    public string AssetReplaceText => Loc("Card.Asset.Context.Replace", "Replace...");
    public string AssetRemoveText => Loc("Card.Asset.Context.Remove", "Remove");

    // Full screen state
    private bool _isFullScreenOpen;
    public bool IsFullScreenOpen
    {
        get => _isFullScreenOpen;
        private set { _isFullScreenOpen = value; Raise(); Raise(nameof(FullScreenCounterText)); }
    }

    private Bitmap? _fullScreenBitmap;
    public Bitmap? FullScreenBitmap
    {
        get => _fullScreenBitmap;
        private set { _fullScreenBitmap = value; Raise(); }
    }

    private string _fullScreenTitle = string.Empty;
    public string FullScreenTitle
    {
        get => _fullScreenTitle;
        private set { _fullScreenTitle = value; Raise(); }
    }

    private int _fullScreenIndex;
    public int FullScreenIndex
    {
        get => _fullScreenIndex;
        private set { _fullScreenIndex = value; Raise(); Raise(nameof(FullScreenCounterText)); Raise(nameof(CanNavigateFullScreen)); }
    }

    private int _fullScreenTotal;
    public int FullScreenTotal
    {
        get => _fullScreenTotal;
        private set { _fullScreenTotal = value; Raise(); Raise(nameof(FullScreenCounterText)); Raise(nameof(CanNavigateFullScreen)); }
    }

    public bool CanNavigateFullScreen => _fullScreenTotal > 1;
    public string FullScreenCounterText => string.Format(
        Loc("Card.Asset.FullScreen.Counter", "{0} / {1}"),
        _fullScreenTotal > 0 ? _fullScreenIndex + 1 : 0,
        _fullScreenTotal);
    public string FullScreenCloseText => Loc("Card.Asset.FullScreen.Close", "Close");

    private List<AssetRowViewModel> _fullScreenList = new List<AssetRowViewModel>();

    // Remove-confirm state
    private bool _showRemoveAssetConfirm;
    public bool ShowRemoveAssetConfirm
    {
        get => _showRemoveAssetConfirm;
        private set { _showRemoveAssetConfirm = value; Raise(); }
    }

    private AssetRowViewModel? _pendingRemoveAsset;
    public string RemoveAssetConfirmTitle => Loc("Card.Asset.ConfirmRemove.Title", "Remove asset?");
    public string RemoveAssetConfirmMessage => _pendingRemoveAsset == null
        ? string.Empty
        : string.Format(Loc("Card.Asset.ConfirmRemove.Message", "Remove {0}?"), _pendingRemoveAsset.DisplayName);
    public string RemoveAssetConfirmButton => Loc("Card.Asset.ConfirmRemove.Remove", "Remove");
    public string RemoveAssetCancelButton => Loc("Card.Asset.ConfirmRemove.Cancel", "Cancel");

    // ---------- Assets ----------

    private async Task ReloadAssetsAsync(CancellationToken ct)
    {
        if (AppServices.Assets == null || AppServices.AssetService == null) return;
        var assets = await AppServices.Assets.GetByModelAsync(Model.Id, ct);
        AssetRows.Clear();
        foreach (var a in assets)
        {
            var row = new AssetRowViewModel(
                a,
                OnRemoveAssetRequested,
                OpenFullScreenAsync,
                OpenExternalAsync,
                OpenInExplorerAsync,
                CopyPathAsync,
                RequestReplaceAsync);
            AssetRows.Add(row);
            _ = LoadThumbnailAsync(row, ct);
        }
        RebuildAssetColumns();
    }

    private async Task LoadThumbnailAsync(AssetRowViewModel row, CancellationToken ct)
    {
        if (AppServices.AssetService == null) return;
        try
        {
            var path = await AppServices.AssetService.EnsureThumbnailAsync(row.Asset, ct);
            if (path == null) return;
            await Avalonia.Threading.Dispatcher.UIThread.InvokeAsync(() =>
            {
                try { using var stream = File.OpenRead(path); row.SetThumbnail(new Bitmap(stream)); }
                catch { }
            });
        }
        catch { }
    }

    private void RebuildAssetColumns()
    {
        ReferenceAssets.Clear();
        PhotoAssets.Clear();
        OtherAssets.Clear();
        foreach (var r in AssetRows)
        {
            var t = (r.Asset.AssetType ?? string.Empty).ToLowerInvariant();
            if (t == "photo") PhotoAssets.Add(r);
            else if (t == "reference" || t.Length == 0) ReferenceAssets.Add(r);
            else OtherAssets.Add(r);
        }
        Raise(nameof(HasReferenceAssets));
        Raise(nameof(HasPhotoAssets));
        Raise(nameof(HasOtherAssets));
    }

    private void SetAssetStatus(string text) { AssetStatusText = text; Raise(nameof(AssetStatusText)); }

    public async Task ImportAssetsAsync(IEnumerable<string> sourcePaths, string assetType)
    {
        if (AppServices.AssetService == null) return;
        var count = 0;
        foreach (var p in sourcePaths)
        {
            try { await AppServices.AssetService.ImportAsync(Model.Id, p, assetType); count++; }
            catch { }
        }
        SetAssetStatus(string.Format(Loc("Card.Assoc.Imported", "Imported: {0}"), count));
        await ReloadAssetsAsync(CancellationToken.None);
    }

    private async Task AutoLinkAsync()
    {
        if (AppServices.AssetService == null) return;
        SetAssetStatus(Loc("Card.Assoc.AutoLinkRunning", "Searching..."));
        try
        {
            var found = await AppServices.AssetService.AutoLinkAsync(Model.Id);
            SetAssetStatus(string.Format(Loc("Card.Assoc.AutoLinkResult", "Linked: {0}"), found.Count));
            await ReloadAssetsAsync(CancellationToken.None);
        }
        catch (Exception ex) { SetAssetStatus("Error: " + ex.Message); }
    }

    // ---------- Asset action handlers ----------

    private Task OnRemoveAssetRequested(AssetRowViewModel row)
    {
        _pendingRemoveAsset = row;
        ShowRemoveAssetConfirm = true;
        Raise(nameof(RemoveAssetConfirmMessage));
        return Task.CompletedTask;
    }

    private async Task ConfirmRemoveAssetAsync()
    {
        var row = _pendingRemoveAsset;
        ShowRemoveAssetConfirm = false;
        _pendingRemoveAsset = null;
        if (row == null || AppServices.AssetService == null) return;
        try
        {
            await AppServices.AssetService.RemoveFromCardAsync(row.Asset.Id);
            AssetRows.Remove(row);
            RebuildAssetColumns();
            if (IsFullScreenOpen && _fullScreenList.Contains(row))
                CloseFullScreen();
            SetAssetStatus(Loc("Card.Asset.Status.Removed", "Asset removed"));
        }
        catch (Exception ex) { SetAssetStatus("Error: " + ex.Message); }
    }

    private void CancelRemoveAsset()
    {
        ShowRemoveAssetConfirm = false;
        _pendingRemoveAsset = null;
    }

    private Task OpenExternalAsync(AssetRowViewModel row)
    {
        try
        {
            Process.Start(new ProcessStartInfo
            {
                FileName = row.Asset.AbsolutePath,
                UseShellExecute = true,
            });
        }
        catch (Exception ex)
        {
            SetAssetStatus(Loc("Card.Asset.Error.OpenFailed", "Failed to open file") + ": " + ex.Message);
        }
        return Task.CompletedTask;
    }

    private Task OpenInExplorerAsync(AssetRowViewModel row)
    {
        try
        {
            Process.Start(new ProcessStartInfo
            {
                FileName = "explorer.exe",
                Arguments = "/select,\"" + row.Asset.AbsolutePath + "\"",
                UseShellExecute = true,
            });
        }
        catch (Exception ex)
        {
            SetAssetStatus(Loc("Card.Asset.Error.OpenFailed", "Failed to open file") + ": " + ex.Message);
        }
        return Task.CompletedTask;
    }

    private async Task CopyPathAsync(AssetRowViewModel row)
    {
        try
        {
            if (Application.Current?.ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop
                && desktop.MainWindow?.Clipboard != null)
            {
                await desktop.MainWindow.Clipboard.SetTextAsync(row.Asset.AbsolutePath);
                SetAssetStatus(Loc("Card.Asset.Status.Copied", "Path copied"));
            }
        }
        catch (Exception ex)
        {
            SetAssetStatus(Loc("Card.Asset.Error.CopyFailed", "Failed to copy path") + ": " + ex.Message);
        }
    }

    private Task RequestReplaceAsync(AssetRowViewModel row)
    {
        ReplaceRequested?.Invoke(this, row);
        return Task.CompletedTask;
    }

    public async Task ReplaceAssetAsync(AssetRowViewModel row, string newSourcePath)
    {
        if (AppServices.AssetService == null) return;
        try
        {
            var assetType = row.Asset.AssetType ?? "reference";
            await AppServices.AssetService.RemoveFromCardAsync(row.Asset.Id);
            await AppServices.AssetService.ImportAsync(Model.Id, newSourcePath, assetType);
            SetAssetStatus(Loc("Card.Asset.Status.Replaced", "Asset replaced"));
            await ReloadAssetsAsync(CancellationToken.None);
        }
        catch (Exception ex) { SetAssetStatus("Error: " + ex.Message); }
    }

    // ---------- Full screen ----------

    private async Task OpenFullScreenAsync(AssetRowViewModel row)
    {
        if (!row.IsImage) return;
        _fullScreenList = AssetRows.Where(a => a.IsImage).ToList();
        var idx = _fullScreenList.IndexOf(row);
        if (idx < 0) idx = 0;
        FullScreenIndex = idx;
        FullScreenTotal = _fullScreenList.Count;
        FullScreenTitle = row.DisplayName;
        FullScreenBitmap = row.FullBitmap;
        IsFullScreenOpen = true;
        if (row.FullBitmap == null)
            await row.LoadFullBitmapAsync(FullScreenMaxDecodeWidth);
        if (IsFullScreenOpen) FullScreenBitmap = row.FullBitmap;
    }

    private void CloseFullScreen()
    {
        IsFullScreenOpen = false;
        FullScreenBitmap = null;
        FullScreenTitle = string.Empty;
        _fullScreenList = new List<AssetRowViewModel>();
        FullScreenIndex = 0;
        FullScreenTotal = 0;
        // free memory from decoded full bitmaps
        foreach (var r in AssetRows) r.ClearFullBitmap();
    }

    private async Task NavigateFullScreenAsync(int delta)
    {
        if (!IsFullScreenOpen) return;
        if (_fullScreenList.Count < 2) return;
        var next = (_fullScreenIndex + delta + _fullScreenList.Count) % _fullScreenList.Count;
        var row = _fullScreenList[next];
        FullScreenIndex = next;
        FullScreenTitle = row.DisplayName;
        FullScreenBitmap = row.FullBitmap;
        if (row.FullBitmap == null)
            await row.LoadFullBitmapAsync(FullScreenMaxDecodeWidth);
        if (IsFullScreenOpen && ReferenceEquals(_fullScreenList[next], row))
            FullScreenBitmap = row.FullBitmap;
    }
}
'@
[System.IO.File]::WriteAllText($assetsPath, $assetsContent, $utf8NoBom)
$assetsVerify = [System.IO.File]::ReadAllText($assetsPath)
Assert ($assetsVerify -match 'public partial class ModelCardPageViewModel') 'Assets.cs not partial'
Assert ($assetsVerify -match 'ReloadAssetsAsync') 'Assets.cs ReloadAssetsAsync missing'
Assert ($assetsVerify -match 'OpenFullScreenAsync') 'Assets.cs OpenFullScreenAsync missing'
Log ('  written: ' + $assetsPath + ' (' + $assetsContent.Length + ' chars)')

# STEP 3: Remove asset texts (group 1)
Log 'STEP 3: remove asset texts group 1'
Remove-Block -Path $vmPath -StartPattern '(?m)^    public string AddFileButtonText' -EndPattern '(?m)^    public string SlicerLabel'

# STEP 4: Remove asset collections + fullscreen + remove-confirm
Log 'STEP 4: remove asset collections/fullscreen/remove-confirm'
Remove-Block -Path $vmPath -StartPattern '(?m)^    public ObservableCollection<AssetRowViewModel> AssetRows' -EndPattern '(?m)^    public ObservableCollection<IntegrationApp> AvailableSlicers'

# STEP 5: Remove asset methods
Log 'STEP 5: remove asset methods'
Remove-Block -Path $vmPath -StartPattern '(?m)^    private async Task ReloadAssetsAsync\(CancellationToken ct\)' -EndPattern '(?m)^    public void RefreshLocalized\(\)'

# STEP 6: Verify main clean (definition-anchored)
Log 'STEP 6: verify main clean'
$vmVerify = [System.IO.File]::ReadAllText($vmPath)

$defPatterns = @(
    '(?m)^\s+private\s+async\s+Task\s+ReloadAssetsAsync',
    '(?m)^\s+private\s+async\s+Task\s+LoadThumbnailAsync',
    '(?m)^\s+private\s+void\s+RebuildAssetColumns',
    '(?m)^\s+private\s+void\s+SetAssetStatus',
    '(?m)^\s+public\s+async\s+Task\s+ImportAssetsAsync',
    '(?m)^\s+private\s+async\s+Task\s+AutoLinkAsync',
    '(?m)^\s+private\s+Task\s+OnRemoveAssetRequested',
    '(?m)^\s+private\s+async\s+Task\s+ConfirmRemoveAssetAsync',
    '(?m)^\s+private\s+void\s+CancelRemoveAsset',
    '(?m)^\s+private\s+Task\s+OpenExternalAsync',
    '(?m)^\s+private\s+Task\s+OpenInExplorerAsync',
    '(?m)^\s+private\s+async\s+Task\s+CopyPathAsync',
    '(?m)^\s+private\s+Task\s+RequestReplaceAsync',
    '(?m)^\s+public\s+async\s+Task\s+ReplaceAssetAsync',
    '(?m)^\s+private\s+async\s+Task\s+OpenFullScreenAsync',
    '(?m)^\s+private\s+void\s+CloseFullScreen',
    '(?m)^\s+private\s+async\s+Task\s+NavigateFullScreenAsync'
)
foreach ($p in $defPatterns) {
    $c = [regex]::Matches($vmVerify, $p).Count
    Assert ($c -eq 0) ('main still has definition: ' + $p)
}

$propPatterns = @(
    '(?m)^\s+public\s+string\s+AddFileButtonText\s*=>',
    '(?m)^\s+public\s+string\s+AutoLinkButtonText\s*=>',
    '(?m)^\s+public\s+string\s+DropHintText\s*=>',
    '(?m)^\s+public\s+string\s+RemoveAssetText\s*=>',
    '(?m)^\s+public\s+string\s+AssetStatusText\s*\{',
    '(?m)^\s+public\s+ObservableCollection<AssetRowViewModel>\s+AssetRows',
    '(?m)^\s+public\s+ObservableCollection<AssetRowViewModel>\s+ReferenceAssets',
    '(?m)^\s+public\s+ObservableCollection<AssetRowViewModel>\s+PhotoAssets',
    '(?m)^\s+public\s+ObservableCollection<AssetRowViewModel>\s+OtherAssets',
    '(?m)^\s+public\s+bool\s+IsFullScreenOpen',
    '(?m)^\s+public\s+Bitmap\?\s+FullScreenBitmap',
    '(?m)^\s+public\s+string\s+FullScreenTitle',
    '(?m)^\s+public\s+int\s+FullScreenIndex',
    '(?m)^\s+public\s+int\s+FullScreenTotal',
    '(?m)^\s+private\s+AssetRowViewModel\?\s+_pendingRemoveAsset'
)
foreach ($p in $propPatterns) {
    $c = [regex]::Matches($vmVerify, $p).Count
    Assert ($c -eq 0) ('main still has property: ' + $p)
}

$vmLinesAfter = (Get-Content -LiteralPath $vmPath).Count
Log ('  main clean: ' + $vmLinesBefore + ' -> ' + $vmLinesAfter + ' lines (removed ' + ($vmLinesBefore - $vmLinesAfter) + ')')

# STEP 7: Build
Log 'STEP 7: dotnet build Tests.csproj'
$buildOutput = & dotnet build $testsCsproj -c Debug --nologo 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    Log 'BUILD FAILED'
    $buildOutput -split "`r?`n" | Select-Object -Last 40 | ForEach-Object { Log ('  ' + $_) }
    throw ('dotnet build failed - roll back from: ' + $backupDir)
}
Log '  build OK (0 errors)'

# STEP 8: CHANGELOG
Log 'STEP 8: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $assetsLines = (Get-Content -LiteralPath $assetsPath).Count
    $entry = "## [$version] - $dateStr`r`n`r`n### Changed`r`n- ModelCardPageViewModel: extracted Assets domain to ModelCardPageViewModel.Assets.cs (partial class).`r`n- Main file: $vmLinesBefore -> $vmLinesAfter lines. Assets partial: $assetsLines lines.`r`n- Moved: AddFileButtonText..AssetRemoveText, AssetRows/ReferenceAssets/PhotoAssets/OtherAssets, HasReference/Photo/OtherAssets, column headers, AssetContext menu labels, fullscreen state (IsFullScreenOpen, FullScreenBitmap, FullScreenIndex/Total/CounterText, FullScreenCloseText, _fullScreenList), remove-confirm state, and 17 methods (ReloadAssetsAsync..NavigateFullScreenAsync).`r`n- Remained in main: Integration texts (SlicerLabel..NoEditorText), Integration collections/state, command declarations (init in ctor), ctor, RefreshLocalized, SaveAsync, SetPrimaryAsync, helpers.`r`n- Build verified: 0 errors.`r`n`r`n### Modularization plan (remaining)`r`n- 0.7.0c Localization getters (~60 lines)`r`n- 0.7.0d Scale (~130 lines)`r`n- 0.7.0e ThreeDViewer (~100 lines)`r`n- 0.7.0f Save + Previews (~130 lines)`r`n- 0.7.0g Files + RefreshLocalized cleanup (target main ~200-250 lines)`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.7.0b applied ==='
Log ('Backup: ' + $backupDir)
Log 'NEXT: dotnet test --no-build -c Debug src\MiniCodex.Tests\MiniCodex.Tests.csproj (expect 60/60)'
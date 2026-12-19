# patch_0.8.16a1-asset-thumbnail-vm.ps1 - Asset thumbnails (fixed)
Write-Host "=== MiniCodex patch 0.8.16a1-asset-thumbnail-vm STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.16a1-asset-thumbnail-vm'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$mvmFile       = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardViewModel.cs'
$libFile       = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\LibraryViewModel.cs'
$tileCsFile    = Join-Path $projectRoot 'src\MiniCodex.App\Views\ModelCardTile.axaml.cs'
$thumbFile     = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\CardAssetThumbnail.cs'

New-Item -ItemType Directory -Path $patchDir  -Force | Out-Null
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
if (Test-Path $logPath) { Remove-Item -LiteralPath $logPath -Force }

function Log {
    param([string]$Message)
    $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Message"
    Write-Host $line
    [System.IO.File]::AppendAllText($logPath, "$line`r`n", (New-Object System.Text.UTF8Encoding($false)))
}

function Assert {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) {
        Log "ASSERT FAILED: $Message"
        throw $Message
    }
}

function Replace-Exact {
    param([string]$Content, [string]$Old, [string]$New, [int]$ExpectedCount = 1)
    $cnt = [regex]::Matches($Content, [regex]::Escape($Old)).Count
    if ($cnt -ne $ExpectedCount) {
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount (first 40 of anchor: '$($Old.Substring(0,[Math]::Min(40,$Old.Length)))')"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"

# STEP 1: Backup (R5, R6)
Log "STEP 1: backup 3 files"
Copy-Item -LiteralPath $mvmFile    -Destination (Join-Path $backupDir "ModelCardViewModel.cs.bak_$version") -Force
Copy-Item -LiteralPath $libFile    -Destination (Join-Path $backupDir "LibraryViewModel.cs.bak_$version") -Force
Copy-Item -LiteralPath $tileCsFile -Destination (Join-Path $backupDir "ModelCardTile.axaml.cs.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"

$thumbExists = Test-Path -LiteralPath $thumbFile
Log "  gate0: CardAssetThumbnail.cs exists = $thumbExists (must be False - deleted before this patch)"
Assert (-not $thumbExists) "CardAssetThumbnail.cs still present - run recovery first"

$mvm = [System.IO.File]::ReadAllText($mvmFile)
$lib = [System.IO.File]::ReadAllText($libFile)
$tcs = [System.IO.File]::ReadAllText($tileCsFile)

$cntCmd = [regex]::Matches($mvm, [regex]::Escape('    public ICommand ToSlicerCommand { get; }')).Count
Log "  gate1: ToSlicerCommand anchor count = $cntCmd (must be 1)"
Assert ($cntCmd -eq 1) "ToSlicerCommand anchor count=$cntCmd"

$cntBmp = [regex]::Matches($mvm, [regex]::Escape('    private readonly BitmapCache? _bitmapCache;')).Count
Log "  gate2: _bitmapCache field count = $cntBmp (must be 1)"
Assert ($cntBmp -eq 1) "_bitmapCache field count=$cntBmp"

$cntParam = [regex]::Matches($mvm, [regex]::Escape('        BitmapCache? bitmapCache = null)')).Count
Log "  gate3: ctor param tail count = $cntParam (must be 1)"
Assert ($cntParam -eq 1) "ctor param tail count=$cntParam"

$cntAssign = [regex]::Matches($mvm, [regex]::Escape('        _bitmapCache = bitmapCache;')).Count
Log "  gate4: _bitmapCache assignment count = $cntAssign (must be 1)"
Assert ($cntAssign -eq 1) "_bitmapCache assignment count=$cntAssign"

$cntCtorEnd = [regex]::Matches($mvm, [regex]::Escape('        ToEditorCommand = new RelayCommand(async () => await LaunchAsync(IntegrationAppKind.Editor));' + "`r`n" + '    }')).Count
Log "  gate5: ctor end anchor count = $cntCtorEnd (must be 1)"
Assert ($cntCtorEnd -eq 1) "ctor end anchor count=$cntCtorEnd"

$cntLibCall = [regex]::Matches($lib, [regex]::Escape('_integration, _hasSlicer, _hasEditor, OnCardClickedInternal, AppServices.BitmapCache);')).Count
Log "  gate6: LibraryViewModel ctor call count = $cntLibCall (must be 1)"
Assert ($cntLibCall -eq 1) "LibraryViewModel ctor call count=$cntLibCall"

$cntHover = [regex]::Matches($tcs, [regex]::Escape('        if (DataContext is ModelCardViewModel vm)' + "`r`n" + '            vm.IsHovered = true;')).Count
Log "  gate7: OnPointerEntered body count = $cntHover (must be 1)"
Assert ($cntHover -eq 1) "OnPointerEntered body count=$cntHover"

# STEP 3: Write CardAssetThumbnail.cs (FIXED: File.OpenRead -> DecodeToWidth)
Log "STEP 3: write CardAssetThumbnail.cs"
$thumbContent = @'
using System.ComponentModel;
using System.Runtime.CompilerServices;
using System.Windows.Input;
using Avalonia.Media.Imaging;
using MiniCodex.Core.Models;

namespace MiniCodex.App.ViewModels;

public class CardAssetThumbnail : INotifyPropertyChanged
{
    public event PropertyChangedEventHandler? PropertyChanged;
    private void Raise([CallerMemberName] string? name = null) => PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));

    public Asset Asset { get; }
    public ICommand OpenCommand { get; }
    private Bitmap? _thumbnail;
    public Bitmap? Thumbnail { get => _thumbnail; private set { _thumbnail = value; Raise(); } }

    public CardAssetThumbnail(Asset asset, Action<Asset> onOpen)
    {
        Asset = asset;
        OpenCommand = new RelayCommand(() => onOpen(Asset));
        _ = LoadThumbnailAsync();
    }

    private async Task LoadThumbnailAsync()
    {
        if (!System.IO.File.Exists(Asset.AbsolutePath)) return;
        try
        {
            var bmp = await Task.Run(() =>
            {
                using var stream = System.IO.File.OpenRead(Asset.AbsolutePath);
                return Bitmap.DecodeToWidth(stream, 128);
            });
            if (bmp != null) Thumbnail = bmp;
        }
        catch { }
    }
}
'@
[System.IO.File]::WriteAllText($thumbFile, $thumbContent, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote CardAssetThumbnail.cs"

# STEP 4: Modify ModelCardViewModel.cs
Log "STEP 4: modify ModelCardViewModel.cs"

# 4a. Add field
$mvm = Replace-Exact -Content $mvm -Old '    private readonly BitmapCache? _bitmapCache;' -New '    private readonly BitmapCache? _bitmapCache;
    private readonly IAssetRepository? _assets;
    private bool _assetsLoaded;' -ExpectedCount 1
Log "  step4a: added _assets + _assetsLoaded"

# 4b. Add HoverAssets property
$mvm = Replace-Exact -Content $mvm -Old '    public ICommand ToSlicerCommand { get; }' -New '    public ObservableCollection<CardAssetThumbnail> HoverAssets { get; } = new();
    public ICommand ToSlicerCommand { get; }' -ExpectedCount 1
Log "  step4b: added HoverAssets"

# 4c. Add ctor param
$mvm = Replace-Exact -Content $mvm -Old '        BitmapCache? bitmapCache = null)' -New '        BitmapCache? bitmapCache = null,
        IAssetRepository? assets = null)' -ExpectedCount 1
Log "  step4c: added ctor param"

# 4d. Add ctor assignment
$mvm = Replace-Exact -Content $mvm -Old '        _bitmapCache = bitmapCache;' -New '        _bitmapCache = bitmapCache;
        _assets = assets;' -ExpectedCount 1
Log "  step4d: added assignment"

# 4e. Add EnsureHoverAssetsLoaded + LoadHoverAssetsAsync after ctor
$ctorEnd = '        ToEditorCommand = new RelayCommand(async () => await LaunchAsync(IntegrationAppKind.Editor));' + "`r`n" + '    }'
$newMethod = $ctorEnd + "`r`n" + @'

    public void EnsureHoverAssetsLoaded()
    {
        if (_assetsLoaded || _assets == null) return;
        _assetsLoaded = true;
        _ = LoadHoverAssetsAsync();
    }

    private async Task LoadHoverAssetsAsync()
    {
        try
        {
            var all = await _assets!.GetByModelAsync(Model.Id);
            var images = all.Where(a =>
                a.AbsolutePath.EndsWith(".png", StringComparison.OrdinalIgnoreCase) ||
                a.AbsolutePath.EndsWith(".jpg", StringComparison.OrdinalIgnoreCase) ||
                a.AbsolutePath.EndsWith(".jpeg", StringComparison.OrdinalIgnoreCase) ||
                a.AbsolutePath.EndsWith(".webp", StringComparison.OrdinalIgnoreCase))
                .Take(4).ToList();

            if (images.Count == 0) return;

            await Avalonia.Threading.Dispatcher.UIThread.InvokeAsync(() =>
            {
                foreach (var img in images)
                {
                    HoverAssets.Add(new CardAssetThumbnail(img, _ => OpenCommand.Execute(null)));
                }
            });
        }
        catch (Exception ex)
        {
            MiniCodex.Core.Logging.Log.Exception("[ModelCardViewModel] LoadHoverAssetsAsync failed", ex);
        }
    }
'@
$mvm = Replace-Exact -Content $mvm -Old $ctorEnd -New $newMethod -ExpectedCount 1
Log "  step4e: added EnsureHoverAssetsLoaded + LoadHoverAssetsAsync"

[System.IO.File]::WriteAllText($mvmFile, $mvm, (New-Object System.Text.UTF8Encoding($false)))

# STEP 5: Modify LibraryViewModel.cs
Log "STEP 5: modify LibraryViewModel.cs"
$lib = Replace-Exact -Content $lib -Old '_integration, _hasSlicer, _hasEditor, OnCardClickedInternal, AppServices.BitmapCache);' -New '_integration, _hasSlicer, _hasEditor, OnCardClickedInternal, AppServices.BitmapCache, AppServices.Assets);' -ExpectedCount 1
[System.IO.File]::WriteAllText($libFile, $lib, (New-Object System.Text.UTF8Encoding($false)))
Log "  step5: passed AppServices.Assets"

# STEP 6: Modify ModelCardTile.axaml.cs
Log "STEP 6: modify ModelCardTile.axaml.cs"
$oldEntered = '        if (DataContext is ModelCardViewModel vm)' + "`r`n" + '            vm.IsHovered = true;'
$newEntered = '        if (DataContext is ModelCardViewModel vm)' + "`r`n" + '        {' + "`r`n" + '            vm.IsHovered = true;' + "`r`n" + '            vm.EnsureHoverAssetsLoaded();' + "`r`n" + '        }'
$tcs = Replace-Exact -Content $tcs -Old $oldEntered -New $newEntered -ExpectedCount 1
[System.IO.File]::WriteAllText($tileCsFile, $tcs, (New-Object System.Text.UTF8Encoding($false)))
Log "  step6: called EnsureHoverAssetsLoaded from OnPointerEntered"

# STEP 7: Build
Log "STEP 7: build gatekeeper (App.csproj, Debug)"
Push-Location $projectRoot
try {
    $buildOut = & dotnet build 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1
    $buildExit = $LASTEXITCODE
    foreach ($ln in $buildOut) {
        Write-Host $ln
        [System.IO.File]::AppendAllText($logPath, "$ln`r`n", (New-Object System.Text.UTF8Encoding($false)))
    }
} finally {
    Pop-Location
}
Assert ($buildExit -eq 0) "dotnet build failed (exit=$buildExit)"
Log "  build OK"

# STEP 8: CHANGELOG
Log "STEP 8: CHANGELOG"
$marker = '<!-- patch 0.8.16a1-asset-thumbnail-vm applied -->'
$entry = @'
## 0.8.16a1 - Asset thumbnails (lazy, hover-driven) - v2

- New CardAssetThumbnail.cs (Bitmap.DecodeToWidth via File.OpenRead stream - CS1503 fix).
- ModelCardViewModel: inject IAssetRepository, add HoverAssets + EnsureHoverAssetsLoaded.
- Lazy load on first hover, not on card creation (P1 preserved).
- ModelCardTile.axaml.cs: OnPointerEntered calls EnsureHoverAssetsLoaded.
- LibraryViewModel: passes AppServices.Assets to ModelCardViewModel.

'@
$cl = [System.IO.File]::ReadAllText($changelogPath)
if (-not $cl.Contains($marker)) {
    $cl2 = $entry + $marker + "`r`n`r`n" + $cl
    [System.IO.File]::WriteAllText($changelogPath, $cl2, (New-Object System.Text.UTF8Encoding($false)))
}
Log "=== patch $version DONE ==="
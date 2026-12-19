# patch_0.8.17a-lightbox-logic.ps1 - Backend for asset lightbox
Write-Host "=== MiniCodex patch 0.8.17a-lightbox-logic STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.17a-lightbox-logic'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$thumbFile     = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\CardAssetThumbnail.cs'
$mvmFile       = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardViewModel.cs'
$libFile       = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\LibraryViewModel.cs'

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
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount (first 40: '$($Old.Substring(0,[Math]::Min(40,$Old.Length)))')"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"

# STEP 1: Backup
Log "STEP 1: backup 3 files"
foreach ($f in @($thumbFile, $mvmFile, $libFile)) {
    Copy-Item -LiteralPath $f -Destination (Join-Path $backupDir "$(Split-Path -Leaf $f).bak_$version") -Force
}
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$thumb = [System.IO.File]::ReadAllText($thumbFile)
$mvm = [System.IO.File]::ReadAllText($mvmFile)
$lib = [System.IO.File]::ReadAllText($libFile)

$cnt1 = [regex]::Matches($thumb, [regex]::Escape('public CardAssetThumbnail(Asset asset)')).Count
Assert ($cnt1 -eq 1) "CardAssetThumbnail old ctor count=$cnt1"

$cnt2 = [regex]::Matches($mvm, [regex]::Escape('IAssetRepository? assets = null)')).Count
Assert ($cnt2 -eq 1) "ModelCardViewModel ctor tail count=$cnt2"

$cnt3 = [regex]::Matches($mvm, [regex]::Escape('HoverAssets.Add(new CardAssetThumbnail(img));')).Count
Assert ($cnt3 -eq 1) "ModelCardViewModel HoverAssets.Add count=$cnt3"

$cnt4 = [regex]::Matches($lib, [regex]::Escape('private void OnOpenRequested(Model m) => OpenCardRequested?.Invoke(this, m);')).Count
Assert ($cnt4 -eq 1) "LibraryViewModel OnOpenRequested count=$cnt4"

$cnt5 = [regex]::Matches($lib, [regex]::Escape('public ObservableCollection<ModelCardViewModel> Cards { get; } = new()')).Count
Assert ($cnt5 -eq 1) "LibraryViewModel Cards property count=$cnt5"

$hasAvaloniaImaging = $lib.Contains('using Avalonia.Media.Imaging;')
Log "  has Avalonia.Media.Imaging = $hasAvaloniaImaging"

# STEP 3: Update CardAssetThumbnail.cs
Log "STEP 3: update CardAssetThumbnail.cs"
$thumb = Replace-Exact -Content $thumb `
    -Old 'public CardAssetThumbnail(Asset asset)
    {
        Asset = asset;
        OpenCommand = new RelayCommand(() =>
        {
            try
            {
                System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(Asset.AbsolutePath) { UseShellExecute = true });
            }
            catch { }
        });
        _ = LoadThumbnailAsync();
    }' `
    -New 'public CardAssetThumbnail(Asset asset, Action<Asset> onOpen)
    {
        Asset = asset;
        OpenCommand = new RelayCommand(() => onOpen(Asset));
        _ = LoadThumbnailAsync();
    }' -ExpectedCount 1
[System.IO.File]::WriteAllText($thumbFile, $thumb, (New-Object System.Text.UTF8Encoding($false)))
Log "  step3: CardAssetThumbnail updated"

# STEP 4: Update ModelCardViewModel.cs
Log "STEP 4: update ModelCardViewModel.cs"
$mvm = Replace-Exact -Content $mvm `
    -Old '        IAssetRepository? assets = null)' `
    -New '        IAssetRepository? assets = null,
        Action<Asset>? onOpenAsset = null)' -ExpectedCount 1
$mvm = Replace-Exact -Content $mvm `
    -Old 'HoverAssets.Add(new CardAssetThumbnail(img));' `
    -New 'HoverAssets.Add(new CardAssetThumbnail(img, onOpenAsset ?? (_ => { })));' -ExpectedCount 1
[System.IO.File]::WriteAllText($mvmFile, $mvm, (New-Object System.Text.UTF8Encoding($false)))
Log "  step4: ModelCardViewModel updated"

# STEP 5: Update LibraryViewModel.cs
Log "STEP 5: update LibraryViewModel.cs"
if (-not $hasAvaloniaImaging) {
    $lib = Replace-Exact -Content $lib -Old 'using Avalonia.Threading;' -New 'using Avalonia.Threading;
using Avalonia.Media.Imaging;' -ExpectedCount 1
    Log "  added Avalonia.Media.Imaging using"
}

$lib = Replace-Exact -Content $lib `
    -Old '    public ObservableCollection<ModelCardViewModel> Cards { get; } = new()' `
    -New '    public ObservableCollection<ModelCardViewModel> Cards { get; } = new()

    private bool _isLightboxOpen;
    public bool IsLightboxOpen { get => _isLightboxOpen; private set { _isLightboxOpen = value; Raise(); } }

    private Bitmap? _lightboxImage;
    public Bitmap? LightboxImage { get => _lightboxImage; private set { _lightboxImage = value; Raise(); } }

    private ICommand? _closeLightboxCommand;
    public ICommand CloseLightboxCommand => _closeLightboxCommand ??= new RelayCommand(CloseLightbox);' -ExpectedCount 1
Log "  step5a: added properties"

$lib = Replace-Exact -Content $lib `
    -Old '    private void OnOpenRequested(Model m) => OpenCardRequested?.Invoke(this, m);' `
    -New '    private void OnOpenRequested(Model m) => OpenCardRequested?.Invoke(this, m);

    private async void OpenAssetLightbox(Asset asset)
    {
        if (asset == null || !System.IO.File.Exists(asset.AbsolutePath)) return;
        try
        {
            IsLightboxOpen = true;
            LightboxImage = await Task.Run(() =>
            {
                using var stream = System.IO.File.OpenRead(asset.AbsolutePath);
                return Bitmap.DecodeToWidth(stream, 1920);
            });
        }
        catch (Exception ex)
        {
            Log.Exception("[LibraryViewModel] OpenAssetLightbox failed", ex);
            IsLightboxOpen = false;
        }
    }

    private void CloseLightbox()
    {
        LightboxImage?.Dispose();
        LightboxImage = null;
        IsLightboxOpen = false;
    }' -ExpectedCount 1
Log "  step5b: added methods"

$lib = Replace-Exact -Content $lib `
    -Old '_integration, _hasSlicer, _hasEditor, OnCardClickedInternal, AppServices.BitmapCache, AppServices.Assets);' `
    -New '_integration, _hasSlicer, _hasEditor, OnCardClickedInternal, AppServices.BitmapCache, AppServices.Assets, OpenAssetLightbox);' -ExpectedCount 1
[System.IO.File]::WriteAllText($libFile, $lib, (New-Object System.Text.UTF8Encoding($false)))
Log "  step5c: passed OpenAssetLightbox to ModelCardViewModel"

# STEP 6: Build
Log "STEP 6: build gatekeeper (App.csproj, Debug)"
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

# STEP 7: CHANGELOG
Log "STEP 7: CHANGELOG"
$marker = '<!-- patch 0.8.17a-lightbox-logic applied -->'
$entry = @'
## 0.8.17a - Lightbox backend (asset thumbnails open in overlay)

- LibraryViewModel: added IsLightboxOpen, LightboxImage, CloseLightboxCommand, OpenAssetLightbox.
- ModelCardViewModel: ctor accepts Action<Asset>? onOpenAsset.
- CardAssetThumbnail: ctor accepts Action<Asset> onOpen, invokes it instead of Process.Start.
- UI overlay (0.8.17b) will bind to IsLightboxOpen and LightboxImage.

'@
if (Test-Path $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    if ($cl.Contains($marker)) { Log "  marker already present - skipping CHANGELOG" }
    else {
        $cl2 = $entry + $marker + "`r`n`r`n" + $cl
        [System.IO.File]::WriteAllText($changelogPath, $cl2, (New-Object System.Text.UTF8Encoding($false)))
        Log "  prepended entry + marker"
    }
}

Log ""
Log "=== patch $version DONE ==="
Write-Host ""
Write-Host "Smoke (run manually, R24 absolute path):"
Write-Host "  dotnet run --project 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'"
Write-Host ""
Write-Host "Expected: no visual change yet. Hover popup works as before, but clicking a thumbnail"
Write-Host "now sets IsLightboxOpen=true and loads LightboxImage (no overlay rendered until 0.8.17b)."
# patch_0.7.0d.ps1 - Modularize ModelCardPageViewModel: extract ThreeDViewer domain to .ThreeDViewer.cs partial

$version = '0.7.0d'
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

Write-Host '=== MiniCodex patch 0.7.0d STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.cs'
$viewerPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.ThreeDViewer.cs'
$testsCsproj = Join-Path $projectRoot 'src\MiniCodex.Tests\MiniCodex.Tests.csproj'
Assert (Test-Path -LiteralPath $changelogPath) 'CHANGELOG.md missing'
Assert (Test-Path -LiteralPath $vmPath) 'ModelCardPageViewModel.cs missing'
Assert (Test-Path -LiteralPath $testsCsproj) 'MiniCodex.Tests.csproj missing'
if (Test-Path -LiteralPath $viewerPath) { throw ('ThreeDViewer partial already exists: ' + $viewerPath) }
Copy-Item -LiteralPath $changelogPath -Destination $backupDir
Copy-Item -LiteralPath $vmPath -Destination $backupDir
Log ('  backup: ' + $changelogPath)
Log ('  backup: ' + $vmPath)
$vmLinesBefore = (Get-Content -LiteralPath $vmPath).Count
Log ('  main file lines before: ' + $vmLinesBefore)

# STEP 2: Create .ThreeDViewer.cs partial
Log 'STEP 2: Create ModelCardPageViewModel.ThreeDViewer.cs'
$viewerContent = @'
// ModelCardPageViewModel.ThreeDViewer.cs - 3D viewer, orientation, previews regeneration (partial class)
using System.Globalization;
using MiniCodex.Core.Models;

namespace MiniCodex.App.ViewModels;

public partial class ModelCardPageViewModel
{
    // ---------- 3D viewer / orientation state ----------

    private float _minLambert = 0.45f;
    public float MinLambertValue
    {
        get => _minLambert;
        set
        {
            if (Math.Abs(_minLambert - value) < 0.001f) return;
            _minLambert = value;
            Raise();
            _ = SaveSettingAsync("Render.MinLambert", value.ToString("F2", CultureInfo.InvariantCulture));
        }
    }

    private bool _wireframeMode;
    public bool WireframeMode
    {
        get => _wireframeMode;
        set { if (_wireframeMode != value) { _wireframeMode = value; Raise(); } }
    }

    private float _viewerYaw = 180f;
    public float ViewerYaw
    {
        get => _viewerYaw;
        set { if (Math.Abs(_viewerYaw - value) > 0.001f) { _viewerYaw = value; Raise(); } }
    }

    private float _viewerPitch = 15f;
    public float ViewerPitch
    {
        get => _viewerPitch;
        set { if (Math.Abs(_viewerPitch - value) > 0.001f) { _viewerPitch = value; Raise(); } }
    }

    private string _orientationStatusText = string.Empty;
    public string OrientationStatusText
    {
        get => _orientationStatusText;
        private set { _orientationStatusText = value; Raise(); }
    }

    private bool _isRegenerating;
    public bool IsRegenerating
    {
        get => _isRegenerating;
        private set { _isRegenerating = value; Raise(); Raise(nameof(CanRegeneratePreviews)); }
    }

    public bool CanRegeneratePreviews => !_isRegenerating && !string.IsNullOrEmpty(MeshFilePath);

    private ThreeDViewState _threeDViewState = ThreeDViewState.FileNotChosen;
    public ThreeDViewState ThreeDViewState
    {
        get => _threeDViewState;
        set { _threeDViewState = value; Raise(); Raise(nameof(ThreeDStatusText)); Raise(nameof(ThreeDStatusVisible)); }
    }

    private string? _threeDErrorMessage;
    public string? ThreeDErrorMessage
    {
        get => _threeDErrorMessage;
        set { _threeDErrorMessage = value; Raise(); Raise(nameof(ThreeDStatusText)); }
    }

    public string ThreeDStatusText => ThreeDViewState switch
    {
        ThreeDViewState.Loading => Loc("Card.ThreeD.Loading", "Loading 3D..."),
        ThreeDViewState.FileNotChosen => Loc("Card.ThreeD.FileNotChosen", "No model file selected"),
        ThreeDViewState.ParseFailed => Loc("Card.ThreeD.ParseFailed", "Failed to parse model"),
        ThreeDViewState.Error => Loc("Card.ThreeD.ErrorPrefix", "Error: ") + (ThreeDErrorMessage ?? ""),
        _ => string.Empty,
    };
    public bool ThreeDStatusVisible => ThreeDViewState != ThreeDViewState.Loaded;

    // ---------- 3D viewer / orientation methods ----------

    private async Task SaveOrientationAsync()
    {
        try
        {
            var o = new ModelOrientation { Yaw = ViewerYaw, Pitch = ViewerPitch };
            Model.OrientationJson = o.Serialize();
            await _models.UpsertAsync(Model);
            OrientationStatusText = Loc("Card.Orientation.Saved", "Orientation saved");
        }
        catch (Exception ex)
        {
            OrientationStatusText = Loc("Card.Status.ErrorPrefix", "Error: ") + ex.Message;
        }
    }

    private void ResetOrientation()
    {
        ViewerYaw = 180f;
        ViewerPitch = 15f;
        OrientationStatusText = string.Empty;
    }

    private async Task RegeneratePreviewsAsync()
    {
        if (AppServices.PreviewGenerator == null) return;
        if (string.IsNullOrEmpty(MeshFilePath)) return;
        if (IsRegenerating) return;
        try
        {
            IsRegenerating = true;
            OrientationStatusText = Loc("Card.Status.Regenerating", "Regenerating...");

            var o = new ModelOrientation { Yaw = ViewerYaw, Pitch = ViewerPitch };
            Model.OrientationJson = o.Serialize();
            await _models.UpsertAsync(Model);

            var yawOff = ViewerYaw - 180f;
            var pitchOff = ViewerPitch - 15f;

            await AppServices.PreviewGenerator.EnsurePreviewsAsync(
                Model.Id, MeshFilePath, Model.UpdatedAt, yawOff, pitchOff, true);

            OrientationStatusText = Loc("Card.Status.Regenerated", "Previews updated");
            PreviewsRegenerated?.Invoke(this, Model.Id);
        }
        catch (Exception ex)
        {
            OrientationStatusText = Loc("Card.Status.ErrorPrefix", "Error: ") + ex.Message;
        }
        finally { IsRegenerating = false; }
    }
}
'@
[System.IO.File]::WriteAllText($viewerPath, $viewerContent, $utf8NoBom)
$viewerVerify = [System.IO.File]::ReadAllText($viewerPath)
Assert ($viewerVerify -match 'public partial class ModelCardPageViewModel') 'ThreeDViewer.cs not partial'
Assert ($viewerVerify -match 'SaveOrientationAsync') 'ThreeDViewer.cs SaveOrientationAsync missing'
Assert ($viewerVerify -match 'RegeneratePreviewsAsync') 'ThreeDViewer.cs RegeneratePreviewsAsync missing'
Log ('  written: ' + $viewerPath + ' (' + $viewerContent.Length + ' chars)')

# STEP 3: Remove Block A (3D viewer state)
Log 'STEP 3: remove 3D viewer state'
Remove-Block -Path $vmPath -StartPattern '(?m)^    private float _minLambert = 0\.45f;' -EndPattern '(?m)^    private SaveState _saveState = SaveState\.None;'

# STEP 4: Remove Block B (SaveOrientationAsync + ResetOrientation + RegeneratePreviewsAsync)
Log 'STEP 4: remove 3D viewer methods'
Remove-Block -Path $vmPath -StartPattern '(?m)^    private async Task SaveOrientationAsync\(\)' -EndPattern '(?m)^    private async Task ReloadIntegrationsAsync\(CancellationToken ct\)'

# STEP 5: Verify main clean (definition-anchored)
Log 'STEP 5: verify main clean'
$vmVerify = [System.IO.File]::ReadAllText($vmPath)

$defPatterns = @(
    '(?m)^    private async Task SaveOrientationAsync',
    '(?m)^    private void ResetOrientation',
    '(?m)^    private async Task RegeneratePreviewsAsync'
)
foreach ($p in $defPatterns) {
    $c = [regex]::Matches($vmVerify, $p).Count
    Assert ($c -eq 0) ('main still has definition: ' + $p)
}

$propPatterns = @(
    '(?m)^    private float _minLambert',
    '(?m)^    public float MinLambertValue',
    '(?m)^    private bool _wireframeMode',
    '(?m)^    public bool WireframeMode',
    '(?m)^    private float _viewerYaw',
    '(?m)^    public float ViewerYaw',
    '(?m)^    private float _viewerPitch',
    '(?m)^    public float ViewerPitch',
    '(?m)^    private string _orientationStatusText',
    '(?m)^    public string OrientationStatusText',
    '(?m)^    private bool _isRegenerating',
    '(?m)^    public bool IsRegenerating',
    '(?m)^    public bool CanRegeneratePreviews',
    '(?m)^    private ThreeDViewState _threeDViewState',
    '(?m)^    public ThreeDViewState ThreeDViewState',
    '(?m)^    private string\? _threeDErrorMessage',
    '(?m)^    public string\? ThreeDErrorMessage',
    '(?m)^    public string ThreeDStatusText',
    '(?m)^    public bool ThreeDStatusVisible'
)
foreach ($p in $propPatterns) {
    $c = [regex]::Matches($vmVerify, $p).Count
    Assert ($c -eq 0) ('main still has property: ' + $p)
}

$callSave = [regex]::Matches($vmVerify, 'SaveOrientationAsync\s*\(').Count
$callReset = [regex]::Matches($vmVerify, 'ResetOrientation\s*\(').Count
$callRegen = [regex]::Matches($vmVerify, 'RegeneratePreviewsAsync\s*\(').Count
Log ('  main clean; cross-boundary calls remain: SaveOrientation=' + $callSave + ', ResetOrientation=' + $callReset + ', RegeneratePreviews=' + $callRegen)

$vmLinesAfter = (Get-Content -LiteralPath $vmPath).Count
Log ('  main: ' + $vmLinesBefore + ' -> ' + $vmLinesAfter + ' lines (removed ' + ($vmLinesBefore - $vmLinesAfter) + ')')

# STEP 6: Build
Log 'STEP 6: dotnet build Tests.csproj'
$buildOutput = & dotnet build $testsCsproj -c Debug --nologo 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    Log 'BUILD FAILED'
    $buildOutput -split "`r?`n" | Select-Object -Last 40 | ForEach-Object { Log ('  ' + $_) }
    throw ('dotnet build failed - roll back from: ' + $backupDir)
}
Log '  build OK (0 errors)'

# STEP 7: CHANGELOG
Log 'STEP 7: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $viewerLines = (Get-Content -LiteralPath $viewerPath).Count
    $entry = "## [$version] - $dateStr`r`n`r`n### Changed`r`n- ModelCardPageViewModel: extracted ThreeDViewer domain to ModelCardPageViewModel.ThreeDViewer.cs (partial class).`r`n- Main file: $vmLinesBefore -> $vmLinesAfter lines. ThreeDViewer partial: $viewerLines lines.`r`n- Moved: MinLambertValue, WireframeMode, ViewerYaw, ViewerPitch, OrientationStatusText, IsRegenerating, CanRegeneratePreviews, ThreeDViewState/ThreeDStatusText/ThreeDStatusVisible/ThreeDErrorMessage, SaveOrientationAsync, ResetOrientation, RegeneratePreviewsAsync.`r`n- Remained in main: MeshFilePath (cross-cutting: Integration, Files, CanRegeneratePreviews via reference), _selectedTabIndex (general UI), LoadAsync, RefreshLocalized, SaveSettingAsync (static helper used by MinLambertValue), ctor.`r`n- Build verified: 0 errors.`r`n`r`n### Modularization plan (remaining)`r`n- 0.7.0e Integration (~55 lines)`r`n- 0.7.0f Save (~80 lines)`r`n- 0.7.0g Localization getters + Files + RefreshLocalized + version bump 0.1.3 -> 0.2.0`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.7.0d applied ==='
Log ('Backup: ' + $backupDir)
Log 'NEXT: dotnet test --no-build -c Debug src\MiniCodex.Tests\MiniCodex.Tests.csproj (expect 60/60)'
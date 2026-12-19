# patch_0.7.0c.ps1 - Modularize ModelCardPageViewModel: extract Scale domain to .Scale.cs partial

$version = '0.7.0c'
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

Write-Host '=== MiniCodex patch 0.7.0c STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.cs'
$scalePath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.Scale.cs'
$testsCsproj = Join-Path $projectRoot 'src\MiniCodex.Tests\MiniCodex.Tests.csproj'
Assert (Test-Path -LiteralPath $changelogPath) 'CHANGELOG.md missing'
Assert (Test-Path -LiteralPath $vmPath) 'ModelCardPageViewModel.cs missing'
Assert (Test-Path -LiteralPath $testsCsproj) 'MiniCodex.Tests.csproj missing'
if (Test-Path -LiteralPath $scalePath) { throw ('Scale partial already exists: ' + $scalePath) }
Copy-Item -LiteralPath $changelogPath -Destination $backupDir
Copy-Item -LiteralPath $vmPath -Destination $backupDir
Log ('  backup: ' + $changelogPath)
Log ('  backup: ' + $vmPath)
$vmLinesBefore = (Get-Content -LiteralPath $vmPath).Count
Log ('  main file lines before: ' + $vmLinesBefore)

# STEP 2: Create .Scale.cs partial
Log 'STEP 2: Create ModelCardPageViewModel.Scale.cs'
$scaleContent = @'
// ModelCardPageViewModel.Scale.cs - Scale domain (partial class)
using System.Collections.ObjectModel;
using System.Globalization;
using MiniCodex.Core.Models;
using MiniCodex.Core.Services;

namespace MiniCodex.App.ViewModels;

public partial class ModelCardPageViewModel
{
    // ---------- Scale ----------
    private string _prototypeType = "any";
    public string PrototypeType
    {
        get => _prototypeType;
        set { if (_prototypeType != value) { _prototypeType = value; Raise(); RefreshScaleChoices(); } }
    }

    public ObservableCollection<string> PrototypeTypeChoices { get; } = new() { "any", "figure", "vehicle", "building", "ship" };
    public ObservableCollection<ScalePreset> ScaleChoices { get; } = new();

    private ScalePreset? _selectedScale;
    public ScalePreset? SelectedScale
    {
        get => _selectedScale;
        set
        {
            if (Equals(_selectedScale, value)) return;
            _selectedScale = value;
            Raise();
            Raise(nameof(SelectedScaleLabel));
            OnScaleChanged();
        }
    }

    public string SelectedScaleLabel => _selectedScale?.Label ?? "";

    private string _manualScaleText = string.Empty;
    public string ManualScaleText
    {
        get => _manualScaleText;
        set { if (_manualScaleText != value) { _manualScaleText = value; Raise(); } }
    }

    private string _realHeightMmText = string.Empty;
    public string RealHeightMmText
    {
        get => _realHeightMmText;
        set
        {
            if (_realHeightMmText == value) return;
            _realHeightMmText = value;
            Raise();
            if (_updatingHeights) return;
            if (float.TryParse(value, NumberStyles.Float, CultureInfo.InvariantCulture, out var mm)
                && mm > 0 && TryGetDenom(out var d))
            {
                var mh = ScaleCatalog.CalculateModelHeightMm(mm, d);
                if (mh != null) SetHeightsInternal(null, mh.Value);
            }
            ScheduleSave();
        }
    }

    private string _modelHeightMmText = string.Empty;
    public string ModelHeightMmText
    {
        get => _modelHeightMmText;
        set
        {
            if (_modelHeightMmText == value) return;
            _modelHeightMmText = value;
            Raise();
            if (_updatingHeights) return;
            if (float.TryParse(value, NumberStyles.Float, CultureInfo.InvariantCulture, out var mm)
                && mm > 0 && TryGetDenom(out var d))
            {
                var ph = ScaleCatalog.CalculatePrototypeHeightMm(mm, d);
                if (ph != null) SetHeightsInternal(ph.Value, null);
            }
        }
    }

    private bool _updatingHeights;

    private string _scaleStatus = string.Empty;
    public string ScaleStatus { get => _scaleStatus; private set { _scaleStatus = value; Raise(); } }

    // ---------- Scale methods ----------

    private void RefreshScaleChoices()
    {
        var current = _selectedScale?.Label;
        ScaleChoices.Clear();
        foreach (var s in ScaleCatalog.ForPrototype(_prototypeType)) ScaleChoices.Add(s);
        _selectedScale = current != null
            ? ScaleChoices.FirstOrDefault(s => s.Label == current)
            : ScaleChoices.FirstOrDefault();
        Raise(nameof(SelectedScale));
        Raise(nameof(SelectedScaleLabel));
    }

    private void OnScaleChanged()
    {
        if (_updatingHeights) return;
        if (float.TryParse(_realHeightMmText, NumberStyles.Float, CultureInfo.InvariantCulture, out var realMm)
            && realMm > 0 && TryGetDenom(out var d))
        {
            var mh = ScaleCatalog.CalculateModelHeightMm(realMm, d);
            if (mh != null) SetHeightsInternal(null, mh.Value);
        }
        ScheduleSave();
    }

    private void ApplyManualScale()
    {
        var m = ScaleCatalog.ParseManual(_manualScaleText);
        if (!m.HasValue) { ScaleStatus = Loc("Card.Scale.InvalidManual", "Invalid scale format"); return; }
        _selectedScale = null;
        Raise(nameof(SelectedScale));
        Raise(nameof(SelectedScaleLabel));
        ScaleStatus = string.Format(Loc("Card.Scale.AppliedFormat", "Applied: 1:{0}"), m.Value.ToString("0.##", CultureInfo.InvariantCulture));
        OnScaleChanged();
    }

    private bool TryGetDenom(out float denom)
    {
        if (_selectedScale != null) { denom = _selectedScale.Denominator; return true; }
        var m = ScaleCatalog.ParseManual(_manualScaleText);
        if (m.HasValue) { denom = m.Value; return true; }
        denom = 0; return false;
    }

    private void SetHeightsInternal(float? realMm, float? modelMm)
    {
        _updatingHeights = true;
        try
        {
            if (realMm.HasValue) RealHeightMmText = realMm.Value.ToString("F2", CultureInfo.InvariantCulture);
            if (modelMm.HasValue) ModelHeightMmText = modelMm.Value.ToString("F2", CultureInfo.InvariantCulture);
        }
        finally { _updatingHeights = false; }
    }
}
'@
[System.IO.File]::WriteAllText($scalePath, $scaleContent, $utf8NoBom)
$scaleVerify = [System.IO.File]::ReadAllText($scalePath)
Assert ($scaleVerify -match 'public partial class ModelCardPageViewModel') 'Scale.cs not partial'
Assert ($scaleVerify -match 'RefreshScaleChoices') 'Scale.cs RefreshScaleChoices missing'
Assert ($scaleVerify -match 'SetHeightsInternal') 'Scale.cs SetHeightsInternal missing'
Log ('  written: ' + $scalePath + ' (' + $scaleContent.Length + ' chars)')

# STEP 3: Remove Block A (Scale state 85-161)
Log 'STEP 3: remove Scale state'
Remove-Block -Path $vmPath -StartPattern '(?m)^    // ---------- Scale ----------' -EndPattern '(?m)^    public ObservableCollection<ModelFileRowViewModel> FileRows'

# STEP 4: Remove Block B (RefreshScaleChoices + OnScaleChanged)
Log 'STEP 4: remove RefreshScaleChoices + OnScaleChanged'
Remove-Block -Path $vmPath -StartPattern '(?m)^    private void RefreshScaleChoices\(\)' -EndPattern '(?m)^    private void ScheduleSave\(\)'

# STEP 5: Remove Block C (ApplyManualScale)
Log 'STEP 5: remove ApplyManualScale'
Remove-Block -Path $vmPath -StartPattern '(?m)^    private void ApplyManualScale\(\)' -EndPattern '(?m)^    private async void SetStatus\(string\? s\)'

# STEP 6: Remove Block D (TryGetDenom + SetHeightsInternal)
Log 'STEP 6: remove TryGetDenom + SetHeightsInternal'
Remove-Block -Path $vmPath -StartPattern '(?m)^    private bool TryGetDenom\(out float denom\)' -EndPattern '(?m)^    public async Task LoadAsync\(CancellationToken ct = default\)'

# STEP 7: Verify main clean (definition-anchored)
Log 'STEP 7: verify main clean'
$vmVerify = [System.IO.File]::ReadAllText($vmPath)

$defPatterns = @(
    '(?m)^\s+private\s+void\s+RefreshScaleChoices',
    '(?m)^\s+private\s+void\s+OnScaleChanged',
    '(?m)^\s+private\s+void\s+ApplyManualScale',
    '(?m)^\s+private\s+bool\s+TryGetDenom',
    '(?m)^\s+private\s+void\s+SetHeightsInternal'
)
foreach ($p in $defPatterns) {
    $c = [regex]::Matches($vmVerify, $p).Count
    Assert ($c -eq 0) ('main still has definition: ' + $p)
}

$propPatterns = @(
    '(?m)^\s+private\s+string\s+_prototypeType',
    '(?m)^\s+public\s+string\s+PrototypeType\s*\{',
    '(?m)^\s+public\s+ObservableCollection<string>\s+PrototypeTypeChoices',
    '(?m)^\s+public\s+ObservableCollection<ScalePreset>\s+ScaleChoices',
    '(?m)^\s+private\s+ScalePreset\?\s+_selectedScale',
    '(?m)^\s+public\s+ScalePreset\?\s+SelectedScale\s*\{',
    '(?m)^\s+public\s+string\s+SelectedScaleLabel\s*=>',
    '(?m)^\s+private\s+string\s+_manualScaleText',
    '(?m)^\s+public\s+string\s+ManualScaleText\s*\{',
    '(?m)^\s+private\s+string\s+_realHeightMmText',
    '(?m)^\s+public\s+string\s+RealHeightMmText\s*\{',
    '(?m)^\s+private\s+string\s+_modelHeightMmText',
    '(?m)^\s+public\s+string\s+ModelHeightMmText\s*\{',
    '(?m)^\s+private\s+bool\s+_updatingHeights',
    '(?m)^\s+private\s+string\s+_scaleStatus',
    '(?m)^\s+public\s+string\s+ScaleStatus\s*\{'
)
foreach ($p in $propPatterns) {
    $c = [regex]::Matches($vmVerify, $p).Count
    Assert ($c -eq 0) ('main still has property: ' + $p)
}

# Verify cross-boundary calls remain (expected)
$callRefresh = [regex]::Matches($vmVerify, 'RefreshScaleChoices\s*\(').Count
$callOnScale = [regex]::Matches($vmVerify, 'OnScaleChanged\s*\(').Count
$callHeights = [regex]::Matches($vmVerify, 'SetHeightsInternal\s*\(').Count
Log ('  main clean; cross-boundary calls remain: RefreshScaleChoices=' + $callRefresh + ', OnScaleChanged=' + $callOnScale + ', SetHeightsInternal=' + $callHeights)

$vmLinesAfter = (Get-Content -LiteralPath $vmPath).Count
Log ('  main: ' + $vmLinesBefore + ' -> ' + $vmLinesAfter + ' lines (removed ' + ($vmLinesBefore - $vmLinesAfter) + ')')

# STEP 8: Build
Log 'STEP 8: dotnet build Tests.csproj'
$buildOutput = & dotnet build $testsCsproj -c Debug --nologo 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    Log 'BUILD FAILED'
    $buildOutput -split "`r?`n" | Select-Object -Last 40 | ForEach-Object { Log ('  ' + $_) }
    throw ('dotnet build failed - roll back from: ' + $backupDir)
}
Log '  build OK (0 errors)'

# STEP 9: CHANGELOG
Log 'STEP 9: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $scaleLines = (Get-Content -LiteralPath $scalePath).Count
    $entry = "## [$version] - $dateStr`r`n`r`n### Changed`r`n- ModelCardPageViewModel: extracted Scale domain to ModelCardPageViewModel.Scale.cs (partial class).`r`n- Main file: $vmLinesBefore -> $vmLinesAfter lines. Scale partial: $scaleLines lines.`r`n- Moved: PrototypeType/PrototypeTypeChoices, ScaleChoices, SelectedScale/SelectedScaleLabel, ManualScaleText, RealHeightMmText, ModelHeightMmText, _updatingHeights, ScaleStatus, RefreshScaleChoices, OnScaleChanged, ApplyManualScale, TryGetDenom, SetHeightsInternal.`r`n- Remained in main: Save/DebouncedSaveAsync, SetStatus/SetDifficulty/SaveFieldAsync, ctor (calls partial methods - valid), LoadAsync (references RealHeightMmText/ModelHeightMmText via Raise - valid).`r`n- Note: private fields cross partial boundaries (same class).`r`n- Build verified: 0 errors.`r`n`r`n### Modularization plan (remaining)`r`n- 0.7.0d ThreeDViewer (~130 lines)`r`n- 0.7.0e Integration (~55 lines)`r`n- 0.7.0f Save (~80 lines)`r`n- 0.7.0g Localization getters + Files + RefreshLocalized + version bump 0.1.3 -> 0.2.0`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.7.0c applied ==='
Log ('Backup: ' + $backupDir)
Log 'NEXT: dotnet test --no-build -c Debug src\MiniCodex.Tests\MiniCodex.Tests.csproj (expect 60/60)'
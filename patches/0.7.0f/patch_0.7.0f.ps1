# patch_0.7.0f.ps1 - Modularize ModelCardPageViewModel: extract Save domain to .Save.cs partial

$version = '0.7.0f'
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

Write-Host '=== MiniCodex patch 0.7.0f STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.cs'
$savePath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.Save.cs'
$testsCsproj = Join-Path $projectRoot 'src\MiniCodex.Tests\MiniCodex.Tests.csproj'
Assert (Test-Path -LiteralPath $changelogPath) 'CHANGELOG.md missing'
Assert (Test-Path -LiteralPath $vmPath) 'ModelCardPageViewModel.cs missing'
Assert (Test-Path -LiteralPath $testsCsproj) 'MiniCodex.Tests.csproj missing'
if (Test-Path -LiteralPath $savePath) { throw ('Save partial already exists: ' + $savePath) }
Copy-Item -LiteralPath $changelogPath -Destination $backupDir
Copy-Item -LiteralPath $vmPath -Destination $backupDir
Log ('  backup: ' + $changelogPath)
Log ('  backup: ' + $vmPath)
$vmLinesBefore = (Get-Content -LiteralPath $vmPath).Count
Log ('  main file lines before: ' + $vmLinesBefore)

# STEP 2: Create .Save.cs partial
Log 'STEP 2: Create ModelCardPageViewModel.Save.cs'
$saveContent = @'
// ModelCardPageViewModel.Save.cs - Save debounce + autosave (partial class)
using System.Globalization;
using MiniCodex.Core.Logging;
using MiniCodex.Core.Services;

namespace MiniCodex.App.ViewModels;

public partial class ModelCardPageViewModel
{
    // ---------- Save state ----------
    private CancellationTokenSource? _saveDebounceCts;

    private SaveState _saveState = SaveState.None;
    public SaveState SaveState
    {
        get => _saveState;
        private set { _saveState = value; Raise(); Raise(nameof(SaveStatusText)); }
    }

    private string? _saveErrorMessage;
    public string? SaveErrorMessage
    {
        get => _saveErrorMessage;
        private set { _saveErrorMessage = value; Raise(); Raise(nameof(SaveStatusText)); }
    }

    public string SaveStatusText => SaveState switch
    {
        SaveState.Saved => Loc("Card.Status.Saved", "Saved"),
        SaveState.Error => Loc("Card.Status.ErrorPrefix", "Error: ") + (SaveErrorMessage ?? ""),
        _ => string.Empty,
    };

    // ---------- Save debounce ----------

    private void ScheduleSave()
    {
        _saveDebounceCts?.Cancel();
        _saveDebounceCts = new CancellationTokenSource();
        _ = DebouncedSaveAsync(_saveDebounceCts.Token);
    }

    private async Task DebouncedSaveAsync(CancellationToken ct)
    {
        try
        {
            await Task.Delay(500, ct);
            await SaveAsync();
        }
        catch (OperationCanceledException) { }
        catch (Exception ex) { Log.Exception("[ModelCardPageViewModel] autosave failed", ex); }
    }

    // ---------- Save ----------

    private async Task SaveAsync()
    {
        try
        {
            Model.Title = string.IsNullOrWhiteSpace(Title) ? "Untitled" : Title;
            Model.Author = NullIfEmpty(Author);
            Model.SourceUrl = NullIfEmpty(SourceUrl);
            Model.Status = NullIfEmpty(Status);
            Model.Difficulty = _difficultyValue > 0 ? (int?)_difficultyValue : null;
            Model.Notes = NullIfEmpty(Notes);

            if (float.TryParse(_realHeightMmText, NumberStyles.Float, CultureInfo.InvariantCulture, out var rh) && rh > 0)
                Model.RealHeightMm = rh;
            else
                Model.RealHeightMm = null;

            if (float.TryParse(_modelHeightMmText, NumberStyles.Float, CultureInfo.InvariantCulture, out var mh) && mh > 0)
                Model.ModelHeightMm = mh;
            else
                Model.ModelHeightMm = null;

            if (_selectedScale != null) Model.ScaleRatio = _selectedScale.Label;
            else if (ScaleCatalog.ParseManual(_manualScaleText) is float dm)
                Model.ScaleRatio = "1:" + dm.ToString("0.##", CultureInfo.InvariantCulture);
            else
                Model.ScaleRatio = null;

            await _models.UpsertAsync(Model);
            SaveErrorMessage = null;
            SaveState = SaveState.Saved;
        }
        catch (Exception ex) { SaveErrorMessage = ex.Message; SaveState = SaveState.Error; }
    }
}
'@
[System.IO.File]::WriteAllText($savePath, $saveContent, $utf8NoBom)
$saveVerify = [System.IO.File]::ReadAllText($savePath)
Assert ($saveVerify -match 'public partial class ModelCardPageViewModel') 'Save.cs not partial'
Assert ($saveVerify -match 'ScheduleSave') 'Save.cs ScheduleSave missing'
Assert ($saveVerify -match 'SaveAsync') 'Save.cs SaveAsync missing'
Log ('  written: ' + $savePath + ' (' + $saveContent.Length + ' chars)')

# STEP 3: Remove Block A (_saveDebounceCts)
Log 'STEP 3: remove _saveDebounceCts'
Remove-Block -Path $vmPath -StartPattern '(?m)^    private CancellationTokenSource\? _saveDebounceCts;' -EndPattern '(?m)^    public Model Model \{ get; \}'

# STEP 4: Remove Block B (SaveState + SaveErrorMessage + SaveStatusText)
Log 'STEP 4: remove SaveState block'
Remove-Block -Path $vmPath -StartPattern '(?m)^    private SaveState _saveState = SaveState\.None;' -EndPattern '(?m)^    public string SaveButtonText'

# STEP 5: Remove Block C (ScheduleSave + DebouncedSaveAsync)
Log 'STEP 5: remove ScheduleSave + DebouncedSaveAsync'
Remove-Block -Path $vmPath -StartPattern '(?m)^    private void ScheduleSave\(\)' -EndPattern '(?m)^    private async void SetStatus\(string\? s\)'

# STEP 6: Remove Block D (SaveAsync)
Log 'STEP 6: remove SaveAsync'
Remove-Block -Path $vmPath -StartPattern '(?m)^    private async Task SaveAsync\(\)' -EndPattern '(?m)^    private async Task SetPrimaryAsync'

# STEP 7: Verify main clean (definition-anchored)
Log 'STEP 7: verify main clean'
$vmVerify = [System.IO.File]::ReadAllText($vmPath)

$defPatterns = @(
    '(?m)^    private void ScheduleSave',
    '(?m)^    private async Task DebouncedSaveAsync',
    '(?m)^    private async Task SaveAsync'
)
foreach ($p in $defPatterns) {
    $c = [regex]::Matches($vmVerify, $p).Count
    Assert ($c -eq 0) ('main still has definition: ' + $p)
}

$fieldPatterns = @(
    '(?m)^    private CancellationTokenSource\? _saveDebounceCts',
    '(?m)^    private SaveState _saveState',
    '(?m)^    public SaveState SaveState',
    '(?m)^    private string\? _saveErrorMessage',
    '(?m)^    public string\? SaveErrorMessage',
    '(?m)^    public string SaveStatusText'
)
foreach ($p in $fieldPatterns) {
    $c = [regex]::Matches($vmVerify, $p).Count
    Assert ($c -eq 0) ('main still has field/property: ' + $p)
}

# Reverse checks: these MUST stay in main
$cSaveBtn = [regex]::Matches($vmVerify, '(?m)^    public string SaveButtonText').Count
Assert ($cSaveBtn -eq 1) 'SaveButtonText missing from main (should remain - Localization, 0.7.0g)'
$cSaveCmd = [regex]::Matches($vmVerify, '(?m)^    public ICommand SaveCommand').Count
Assert ($cSaveCmd -eq 1) 'SaveCommand declaration missing (should remain - command init in ctor)'
$cSetStatus = [regex]::Matches($vmVerify, '(?m)^    private async void SetStatus\(string\? s\)').Count
Assert ($cSetStatus -eq 1) 'SetStatus missing from main (should remain - Status/Difficulty domain)'
$cSaveField = [regex]::Matches($vmVerify, '(?m)^    private async Task SaveFieldAsync').Count
Assert ($cSaveField -eq 1) 'SaveFieldAsync missing from main (should remain - Status/Difficulty domain)'

# Cross-boundary calls that remain in main
$callSchedule = [regex]::Matches($vmVerify, 'ScheduleSave\s*\(').Count
$callSave = [regex]::Matches($vmVerify, 'SaveAsync\s*\(').Count
Log ('  main clean; cross-boundary calls remain: ScheduleSave=' + $callSchedule + ', SaveAsync=' + $callSave)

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
    $saveLines = (Get-Content -LiteralPath $savePath).Count
    $entry = "## [$version] - $dateStr`r`n`r`n### Changed`r`n- ModelCardPageViewModel: extracted Save domain to ModelCardPageViewModel.Save.cs (partial class).`r`n- Main file: $vmLinesBefore -> $vmLinesAfter lines. Save partial: $saveLines lines.`r`n- Moved: _saveDebounceCts, SaveState/_saveState, SaveErrorMessage/_saveErrorMessage, SaveStatusText, ScheduleSave, DebouncedSaveAsync, SaveAsync.`r`n- Remained in main: SaveButtonText (Localization, 0.7.0g), SaveCommand declaration (ctor init), SetStatus/SetDifficulty/SaveFieldAsync (Status/Difficulty domain), Status/Difficulty/IsPlanned/IsPrinted/IsPainted/StarGlyphs fields.`r`n- Cross-boundary: ScheduleSave called from Title/Author/SourceUrl/Notes/RealHeightMm setters (main + .Scale.cs); SaveAsync called from ctor (SaveCommand) + DebouncedSaveAsync (partial).`r`n- Build verified: 0 errors.`r`n`r`n### Modularization plan (remaining)`r`n- 0.7.0g Final: Localization getters + Files (SetPrimaryAsync, FileRows, MeshFilePath) + RefreshLocalized + Status/Difficulty + ctor trim + version bump 0.1.3 -> 0.2.0 + PATCH_FORMAT R19/R20/R21 + HANDOFF section 2.2/5`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.7.0f applied ==='
Log ('Backup: ' + $backupDir)
Log 'NEXT: dotnet test --no-build -c Debug src\MiniCodex.Tests\MiniCodex.Tests.csproj (expect 60/60)'
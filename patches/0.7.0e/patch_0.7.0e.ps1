# patch_0.7.0e.ps1 - Modularize ModelCardPageViewModel: extract Integration domain to .Integration.cs partial

$version = '0.7.0e'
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

Write-Host '=== MiniCodex patch 0.7.0e STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.cs'
$intPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.Integration.cs'
$testsCsproj = Join-Path $projectRoot 'src\MiniCodex.Tests\MiniCodex.Tests.csproj'
Assert (Test-Path -LiteralPath $changelogPath) 'CHANGELOG.md missing'
Assert (Test-Path -LiteralPath $vmPath) 'ModelCardPageViewModel.cs missing'
Assert (Test-Path -LiteralPath $testsCsproj) 'MiniCodex.Tests.csproj missing'
if (Test-Path -LiteralPath $intPath) { throw ('Integration partial already exists: ' + $intPath) }
Copy-Item -LiteralPath $changelogPath -Destination $backupDir
Copy-Item -LiteralPath $vmPath -Destination $backupDir
Log ('  backup: ' + $changelogPath)
Log ('  backup: ' + $vmPath)
$vmLinesBefore = (Get-Content -LiteralPath $vmPath).Count
Log ('  main file lines before: ' + $vmLinesBefore)

# STEP 2: Create .Integration.cs partial
Log 'STEP 2: Create ModelCardPageViewModel.Integration.cs'
$intContent = @'
// ModelCardPageViewModel.Integration.cs - Slicer/editor integrations (partial class)
using System.Collections.ObjectModel;
using MiniCodex.Core.Models;

namespace MiniCodex.App.ViewModels;

public partial class ModelCardPageViewModel
{
    // ---------- Integration UI text ----------
    public string SlicerLabel => Loc("Card.Launch.SlicerLabel", "Slicer:");
    public string EditorLabel => Loc("Card.Launch.EditorLabel", "Editor:");
    public string OpenInSlicerText => Loc("Card.Launch.OpenInSlicer", "Open in slicer");
    public string OpenInEditorText => Loc("Card.Launch.OpenInEditor", "Open in editor");
    public string NoSlicerText => Loc("Card.Launch.NoSlicer", "No slicers configured (Settings)");
    public string NoEditorText => Loc("Card.Launch.NoEditor", "No editors configured (Settings)");

    // ---------- Integration state ----------
    public ObservableCollection<IntegrationApp> AvailableSlicers { get; } = new();
    public ObservableCollection<IntegrationApp> AvailableEditors { get; } = new();

    private IntegrationApp? _selectedSlicer;
    public IntegrationApp? SelectedSlicer { get => _selectedSlicer; set { _selectedSlicer = value; Raise(); Raise(nameof(CanLaunchSlicer)); } }

    private IntegrationApp? _selectedEditor;
    public IntegrationApp? SelectedEditor { get => _selectedEditor; set { _selectedEditor = value; Raise(); Raise(nameof(CanLaunchEditor)); } }

    public bool HasSlicers => AvailableSlicers.Count > 0;
    public bool HasEditors => AvailableEditors.Count > 0;
    public bool HasAnyIntegration => HasSlicers || HasEditors;
    public bool CanLaunchSlicer => SelectedSlicer != null && !string.IsNullOrEmpty(MeshFilePath);
    public bool CanLaunchEditor => SelectedEditor != null && !string.IsNullOrEmpty(MeshFilePath);
    public bool CanLaunch => !string.IsNullOrEmpty(MeshFilePath);

    // ---------- Integration methods ----------

    private async Task ReloadIntegrationsAsync(CancellationToken ct)
    {
        if (AppServices.IntegrationService == null) return;
        try
        {
            var apps = await AppServices.IntegrationService.GetAppsAsync(ct);
            AvailableSlicers.Clear();
            AvailableEditors.Clear();
            foreach (var a in apps)
            {
                if (!a.IsAvailable) continue;
                if (a.Kind == IntegrationAppKind.Slicer) AvailableSlicers.Add(a);
                else AvailableEditors.Add(a);
            }
            SelectedSlicer = AvailableSlicers.FirstOrDefault();
            SelectedEditor = AvailableEditors.FirstOrDefault();
            Raise(nameof(HasSlicers));
            Raise(nameof(HasEditors));
            Raise(nameof(HasAnyIntegration));
            Raise(nameof(CanLaunchSlicer));
            Raise(nameof(CanLaunchEditor));
        }
        catch { }
    }

    private async Task LaunchAsync(IntegrationApp? app)
    {
        if (app == null || string.IsNullOrEmpty(MeshFilePath)) return;
        if (AppServices.IntegrationService == null) return;
        await AppServices.IntegrationService.LaunchAsync(app.Id, MeshFilePath);
    }
}
'@
[System.IO.File]::WriteAllText($intPath, $intContent, $utf8NoBom)
$intVerify = [System.IO.File]::ReadAllText($intPath)
Assert ($intVerify -match 'public partial class ModelCardPageViewModel') 'Integration.cs not partial'
Assert ($intVerify -match 'ReloadIntegrationsAsync') 'Integration.cs ReloadIntegrationsAsync missing'
Assert ($intVerify -match 'LaunchAsync') 'Integration.cs LaunchAsync missing'
Log ('  written: ' + $intPath + ' (' + $intContent.Length + ' chars)')

# STEP 3: Remove Block A (Integration state 137-158)
Log 'STEP 3: remove Integration state'
Remove-Block -Path $vmPath -StartPattern '(?m)^    public string SlicerLabel' -EndPattern '(?m)^    public ICommand SaveCommand'

# STEP 4: Remove Block B (Integration methods)
Log 'STEP 4: remove Integration methods'
Remove-Block -Path $vmPath -StartPattern '(?m)^    private async Task ReloadIntegrationsAsync\(CancellationToken ct\)' -EndPattern '(?m)^    public void RefreshLocalized\(\)'

# STEP 5: Verify main clean (definition-anchored)
Log 'STEP 5: verify main clean'
$vmVerify = [System.IO.File]::ReadAllText($vmPath)

$defPatterns = @(
    '(?m)^    private async Task ReloadIntegrationsAsync',
    '(?m)^    private async Task LaunchAsync\(IntegrationApp'
)
foreach ($p in $defPatterns) {
    $c = [regex]::Matches($vmVerify, $p).Count
    Assert ($c -eq 0) ('main still has definition: ' + $p)
}

$propPatterns = @(
    '(?m)^    public string SlicerLabel',
    '(?m)^    public string EditorLabel',
    '(?m)^    public string OpenInSlicerText',
    '(?m)^    public string OpenInEditorText',
    '(?m)^    public string NoSlicerText',
    '(?m)^    public string NoEditorText',
    '(?m)^    public ObservableCollection<IntegrationApp> AvailableSlicers',
    '(?m)^    public ObservableCollection<IntegrationApp> AvailableEditors',
    '(?m)^    private IntegrationApp\? _selectedSlicer',
    '(?m)^    public IntegrationApp\? SelectedSlicer',
    '(?m)^    private IntegrationApp\? _selectedEditor',
    '(?m)^    public IntegrationApp\? SelectedEditor',
    '(?m)^    public bool HasSlicers',
    '(?m)^    public bool HasEditors',
    '(?m)^    public bool HasAnyIntegration',
    '(?m)^    public bool CanLaunchSlicer',
    '(?m)^    public bool CanLaunchEditor',
    '(?m)^    public bool CanLaunch\s*=>'
)
foreach ($p in $propPatterns) {
    $c = [regex]::Matches($vmVerify, $p).Count
    Assert ($c -eq 0) ('main still has property: ' + $p)
}

# MeshFilePath must stay in main (cross-cutting)
$cMesh = [regex]::Matches($vmVerify, '(?m)^    public string\? MeshFilePath').Count
Assert ($cMesh -eq 1) 'MeshFilePath missing from main (should remain cross-cutting)'

$callReload = [regex]::Matches($vmVerify, 'ReloadIntegrationsAsync\s*\(').Count
$callLaunch = [regex]::Matches($vmVerify, 'LaunchAsync\s*\(').Count
Log ('  main clean; cross-boundary calls remain: ReloadIntegrations=' + $callReload + ', Launch=' + $callLaunch + '; MeshFilePath kept in main')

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
    $intLines = (Get-Content -LiteralPath $intPath).Count
    $entry = "## [$version] - $dateStr`r`n`r`n### Changed`r`n- ModelCardPageViewModel: extracted Integration domain to ModelCardPageViewModel.Integration.cs (partial class).`r`n- Main file: $vmLinesBefore -> $vmLinesAfter lines. Integration partial: $intLines lines.`r`n- Moved: SlicerLabel/EditorLabel/OpenInSlicer/OpenInEditor/NoSlicer/NoEditor texts, AvailableSlicers/Editors, SelectedSlicer/Editor, HasSlicers/Editors/AnyIntegration, CanLaunchSlicer/Editor/CanLaunch, ReloadIntegrationsAsync, LaunchAsync.`r`n- Remained in main: MeshFilePath (cross-cutting: Files, 3D, Integration - referenced by CanLaunchSlicer/Editor in partial), LaunchInSlicer/EditorCommand declarations + ctor init, LoadAsync (calls ReloadIntegrationsAsync), RefreshLocalized (cross-cutting).`r`n- Build verified: 0 errors.`r`n`r`n### Modularization plan (remaining)`r`n- 0.7.0f Save (SaveAsync, ScheduleSave, DebouncedSaveAsync, SaveFieldAsync, SaveState, SaveErrorMessage, SaveStatusText, _saveDebounceCts) ~80 lines`r`n- 0.7.0g Localization getters + Files (SetPrimaryAsync, FileRows) + RefreshLocalized + version bump 0.1.3 -> 0.2.0 + PATCH_FORMAT R19/R20/R21 + HANDOFF updates`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.7.0e applied ==='
Log ('Backup: ' + $backupDir)
Log 'NEXT: dotnet test --no-build -c Debug src\MiniCodex.Tests\MiniCodex.Tests.csproj (expect 60/60)'
# patch_0.7.0a.ps1 - Modularize ModelCardPageViewModel: extract Tags domain to .Tags.cs partial

$version = '0.7.0a'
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
    if ($startMatches.Count -ne 1) { throw ('Remove-Block: start not unique in ' + $Path + ', count=' + $startMatches.Count) }
    if ($endMatches.Count -ne 1) { throw ('Remove-Block: end not unique in ' + $Path + ', count=' + $endMatches.Count) }
    $startIdx = $startMatches[0].Index
    $endIdx = $endMatches[0].Index
    if ($endIdx -le $startIdx) { throw 'Remove-Block: end before start' }
    $removed = $text.Substring($startIdx, $endIdx - $startIdx)
    $newText = $text.Substring(0, $startIdx) + $text.Substring($endIdx)
    [System.IO.File]::WriteAllText($Path, $newText, [System.Text.UTF8Encoding]::new($false))
    $removedLines = ([regex]::Matches($removed, "`n")).Count
    Log ('  removed: ' + $removed.Length + ' chars, ~' + $removedLines + ' lines')
}

Write-Host '=== MiniCodex patch 0.7.0a STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.cs'
$tagsPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.Tags.cs'
Assert (Test-Path -LiteralPath $changelogPath) 'CHANGELOG.md missing'
Assert (Test-Path -LiteralPath $vmPath) 'ModelCardPageViewModel.cs missing'
if (Test-Path -LiteralPath $tagsPath) { throw ('Tags partial already exists: ' + $tagsPath) }
Copy-Item -LiteralPath $changelogPath -Destination $backupDir
Copy-Item -LiteralPath $vmPath -Destination $backupDir
Log ('  backup: ' + $changelogPath)
Log ('  backup: ' + $vmPath)
$vmLinesBefore = (Get-Content -LiteralPath $vmPath).Count
Log ('  main file lines before: ' + $vmLinesBefore)

# STEP 2: Create .Tags.cs partial
Log 'STEP 2: Create ModelCardPageViewModel.Tags.cs'
$tagsContent = @'
// ModelCardPageViewModel.Tags.cs - Tags domain (partial class)
using System.Collections.ObjectModel;
using System.Threading;
using System.Threading.Tasks;

namespace MiniCodex.App.ViewModels;

public partial class ModelCardPageViewModel
{
    // Tag UI text
    public string TagPlaceholderText => Loc("Card.Tags.Placeholder", "Enter tag...");
    public string AddTagButtonText => Loc("Card.Tags.Add", "Add");
    public string EmptyTagsText => Loc("Card.Tags.Empty", "No tags yet");

    // Tag state
    public ObservableCollection<TagRowViewModel> TagRows { get; } = new();
    public ObservableCollection<string> TagCandidates { get; } = new();
    private string _newTagName = string.Empty;
    public string NewTagName { get => _newTagName; set { _newTagName = value; Raise(); } }

    // ---------- Tags ----------

    private async Task ReloadTagsAsync(CancellationToken ct)
    {
        if (AppServices.TagService == null) return;
        try
        {
            TagRows.Clear();
            var tags = await AppServices.TagService.GetTagsForModelAsync(Model.Id, ct);
            foreach (var t in tags) TagRows.Add(new TagRowViewModel(t, OnRemoveTagAsync));
        }
        catch { }
    }

    private async Task RefreshTagCandidatesAsync(CancellationToken ct = default)
    {
        if (AppServices.TagService == null) return;
        try
        {
            var all = await AppServices.TagService.GetAllWithUsageAsync(ct);
            TagCandidates.Clear();
            foreach (var t in all) TagCandidates.Add(t.Name);
        }
        catch { }
    }

    private async Task AddTagAsync()
    {
        if (AppServices.TagService == null) return;
        if (string.IsNullOrWhiteSpace(NewTagName)) return;
        try
        {
            await AppServices.TagService.AddToModelAsync(Model.Id, NewTagName.Trim());
            NewTagName = string.Empty;
            await ReloadTagsAsync(CancellationToken.None);
            await RefreshTagCandidatesAsync();
        }
        catch { }
    }

    private async Task OnRemoveTagAsync(TagRowViewModel row)
    {
        if (AppServices.TagService == null) return;
        try { await AppServices.TagService.RemoveFromModelAsync(Model.Id, row.Tag.Id); TagRows.Remove(row); }
        catch { }
    }
}
'@
[System.IO.File]::WriteAllText($tagsPath, $tagsContent, $utf8NoBom)
$tagsVerify = [System.IO.File]::ReadAllText($tagsPath)
Assert ($tagsVerify -match 'partial class ModelCardPageViewModel') 'Tags.cs partial class declaration missing'
Assert ($tagsVerify -match 'ReloadTagsAsync') 'Tags.cs ReloadTagsAsync missing'
Assert ($tagsVerify -match 'OnRemoveTagAsync') 'Tags.cs OnRemoveTagAsync missing'
Log ('  written: ' + $tagsPath + ' (' + $tagsContent.Length + ' chars)')

# STEP 3: Main class -> partial
Log 'STEP 3: main class -> partial'
$vmText = [System.IO.File]::ReadAllText($vmPath)
$classRx = [regex]::Matches($vmText, 'public\s+class\s+ModelCardPageViewModel\b')
Assert ($classRx.Count -eq 1) ('class declaration count: ' + $classRx.Count)
$vmText = [regex]::Replace($vmText, 'public\s+class\s+ModelCardPageViewModel\b', 'public partial class ModelCardPageViewModel')
[System.IO.File]::WriteAllText($vmPath, $vmText, $utf8NoBom)
$vmVerify = [System.IO.File]::ReadAllText($vmPath)
Assert ($vmVerify -match 'public partial class ModelCardPageViewModel') 'main class not partial'
Log '  replaced: public class -> public partial class'

# STEP 4: Remove tag texts
Log 'STEP 4: remove tag texts'
Remove-Block -Path $vmPath -StartPattern '(?m)^    public string TagPlaceholderText' -EndPattern '(?m)^    public string SlicerLabel'

# STEP 5: Remove tag collections
Log 'STEP 5: remove tag collections'
Remove-Block -Path $vmPath -StartPattern '(?m)^    public ObservableCollection<TagRowViewModel> TagRows' -EndPattern '(?m)^    public ObservableCollection<IntegrationApp> AvailableSlicers'

# STEP 6: Remove tag methods section
Log 'STEP 6: remove tag methods'
Remove-Block -Path $vmPath -StartPattern '(?m)^    // ---------- Tags ----------' -EndPattern '(?m)^    public void RefreshLocalized\(\)'

# STEP 7: Verify main no longer has tag members
Log 'STEP 7: verify main clean'
$vmVerify = [System.IO.File]::ReadAllText($vmPath)
Assert ($vmVerify -notmatch 'ReloadTagsAsync') 'main still has ReloadTagsAsync'
Assert ($vmVerify -notmatch 'OnRemoveTagAsync') 'main still has OnRemoveTagAsync'
Assert ($vmVerify -notmatch 'TagPlaceholderText') 'main still has TagPlaceholderText'
Assert ($vmVerify -notmatch 'ObservableCollection<TagRowViewModel>') 'main still has TagRows'
Assert ($vmVerify -notmatch '// ---------- Tags ----------') 'main still has tags section header'
$vmLinesAfter = (Get-Content -LiteralPath $vmPath).Count
Log ('  main file lines after: ' + $vmLinesAfter + ' (removed ' + ($vmLinesBefore - $vmLinesAfter) + ')')

# STEP 8: Build verification
Log 'STEP 8: dotnet build'
$buildOutput = & dotnet build -c Debug --nologo 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    Log 'BUILD FAILED'
    $buildOutput -split "`r?`n" | Select-Object -Last 40 | ForEach-Object { Log ('  ' + $_) }
    throw ('dotnet build failed - roll back from: ' + $backupDir)
}
Log '  build OK'

# STEP 9: CHANGELOG
Log 'STEP 9: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $entry = "## [$version] - $dateStr`r`n`r`n### Changed`r`n- ModelCardPageViewModel: extracted Tags domain to ModelCardPageViewModel.Tags.cs (partial class). Main file: $vmLinesBefore -> $vmLinesAfter lines.`r`n- Moved: TagPlaceholderText, AddTagButtonText, EmptyTagsText, TagRows, TagCandidates, _newTagName, NewTagName, ReloadTagsAsync, RefreshTagCandidatesAsync, AddTagAsync, OnRemoveTagAsync.`r`n- Main class: public -> public partial (no API change).`r`n- Build verified: 0 errors.`r`n`r`n### Modularization plan (remaining)`r`n- 0.7.0b Assets (largest, ~310 lines)`r`n- 0.7.0c Localization getters (~60 lines)`r`n- 0.7.0d Scale (~130 lines)`r`n- 0.7.0e ThreeDViewer (~100 lines)`r`n- 0.7.0f Save + Previews (~130 lines)`r`n- 0.7.0g Files + RefreshLocalized cleanup (target main ~200-250 lines)`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.7.0a applied ==='
Log ('Backup: ' + $backupDir)
Log 'NEXT: run dotnet test manually to verify 60/60 before 0.7.0b'
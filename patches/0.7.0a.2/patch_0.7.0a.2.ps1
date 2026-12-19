# patch_0.7.0a.2.ps1 - Finish 0.7.0a: fix dotnet build target (Tests.csproj), CHANGELOG

$version = '0.7.0a.2'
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

Write-Host '=== MiniCodex patch 0.7.0a.2 STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.cs'
$tagsPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.Tags.cs'
$testsCsproj = Join-Path $projectRoot 'src\MiniCodex.Tests\MiniCodex.Tests.csproj'
Assert (Test-Path -LiteralPath $changelogPath) 'CHANGELOG.md missing'
Assert (Test-Path -LiteralPath $vmPath) 'ModelCardPageViewModel.cs missing'
Assert (Test-Path -LiteralPath $tagsPath) 'ModelCardPageViewModel.Tags.cs missing'
Assert (Test-Path -LiteralPath $testsCsproj) 'MiniCodex.Tests.csproj missing'
Copy-Item -LiteralPath $changelogPath -Destination $backupDir
Log ('  backup: ' + $changelogPath)

# STEP 2: Verify state (same checks as 0.7.0a.1, should all pass)
Log 'STEP 2: Verify state'
$vmText = [System.IO.File]::ReadAllText($vmPath)
$tagsText = [System.IO.File]::ReadAllText($tagsPath)
Assert ($vmText -match 'public partial class ModelCardPageViewModel') 'main not partial'
Assert ($tagsText -match 'public partial class ModelCardPageViewModel') 'Tags.cs not partial'
foreach ($m in @('ReloadTagsAsync', 'RefreshTagCandidatesAsync', 'AddTagAsync', 'OnRemoveTagAsync', 'TagRows', 'TagCandidates', 'NewTagName')) {
    Assert ($tagsText -match [regex]::Escape($m)) ('Tags.cs missing: ' + $m)
}
foreach ($p in @(
    '(?m)^\s+private\s+async\s+Task\s+ReloadTagsAsync',
    '(?m)^\s+private\s+async\s+Task\s+RefreshTagCandidatesAsync',
    '(?m)^\s+private\s+async\s+Task\s+AddTagAsync',
    '(?m)^\s+private\s+async\s+Task\s+OnRemoveTagAsync',
    '(?m)^\s+public\s+ObservableCollection<TagRowViewModel>\s+TagRows',
    '(?m)^\s+public\s+ObservableCollection<string>\s+TagCandidates',
    '(?m)^\s+private\s+string\s+_newTagName'
)) {
    $c = [regex]::Matches($vmText, $p).Count
    Assert ($c -eq 0) ('main still has: ' + $p)
}
Log '  state OK'

# STEP 3: Build Tests.csproj (transitively builds App/Core/Data/Render)
Log 'STEP 3: dotnet build Tests.csproj'
Log ('  target: ' + $testsCsproj)
$buildOutput = & dotnet build $testsCsproj -c Debug --nologo 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    Log 'BUILD FAILED'
    $buildOutput -split "`r?`n" | Select-Object -Last 40 | ForEach-Object { Log ('  ' + $_) }
    throw ('dotnet build failed - roll back from: ' + $backupDir + ' AND 0.7.0a backup dir')
}
Log '  build OK (0 errors)'

# STEP 4: CHANGELOG
Log 'STEP 4: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch 0.7.0a applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $vmLines = (Get-Content -LiteralPath $vmPath).Count
    $tagsLines = (Get-Content -LiteralPath $tagsPath).Count
    $entry = "## [0.7.0a] - $dateStr`r`n`r`n### Changed`r`n- ModelCardPageViewModel: extracted Tags domain to ModelCardPageViewModel.Tags.cs (partial class).`r`n- Main file: $vmLines lines (was 1091). Tags partial: $tagsLines lines.`r`n- Moved: TagPlaceholderText, AddTagButtonText, EmptyTagsText, TagRows, TagCandidates, _newTagName, NewTagName, ReloadTagsAsync, RefreshTagCandidatesAsync, AddTagAsync, OnRemoveTagAsync.`r`n- Main class: public -> public partial. No API change.`r`n- Build verified: 0 errors.`r`n`r`n### Notes`r`n- 0.7.0a STEP 7 false-positive: -notmatch 'ReloadTagsAsync' hit call sites, not definitions. Lesson: use definition-anchored regex when verifying member moves.`r`n- 0.7.0a.1 STEP 3: dotnet build without target failed (MSB1003, no .sln at root). 0.7.0a.2 targets src/MiniCodex.Tests/MiniCodex.Tests.csproj (transitive). Lesson: patches must target explicit .csproj.`r`n`r`n### Modularization plan (remaining)`r`n- 0.7.0b Assets (~310 lines)`r`n- 0.7.0c Localization getters (~60 lines)`r`n- 0.7.0d Scale (~130 lines)`r`n- 0.7.0e ThreeDViewer (~100 lines)`r`n- 0.7.0f Save + Previews (~130 lines)`r`n- 0.7.0g Files + RefreshLocalized cleanup (target main ~200-250 lines)`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated (marker: 0.7.0a)'
}

# Final
Log '=== Patch 0.7.0a.2 applied ==='
Log ('Backup: ' + $backupDir)
Log 'NEXT: dotnet test --no-build -c Debug src\MiniCodex.Tests\MiniCodex.Tests.csproj (expect 60/60)'
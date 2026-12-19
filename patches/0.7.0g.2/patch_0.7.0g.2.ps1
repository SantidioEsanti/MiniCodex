# patch_0.7.0g.2.ps1 - Idempotent restore + build App.csproj (not Tests) + PATCH_FORMAT R22

$version = '0.7.0g.2'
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

function Replace-Exact {
    param([string]$Path, [string]$Old, [string]$New)
    $text = [System.IO.File]::ReadAllText($Path)
    $count = [regex]::Matches($text, [regex]::Escape($Old)).Count
    if ($count -ne 1) { throw ('Replace-Exact: expected 1 in ' + $Path + ', found ' + $count) }
    $text = $text.Replace($Old, $New)
    [System.IO.File]::WriteAllText($Path, $text, [System.Text.UTF8Encoding]::new($false))
    Log ('  replace-exact OK: ' + $Path)
}

Write-Host '=== MiniCodex patch 0.7.0g.2 STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.cs'
$locPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.Localization.cs'
$pfPath = Join-Path $projectRoot 'docs\PATCH_FORMAT.md'
$appCsproj = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
foreach ($p in @($changelogPath, $vmPath, $locPath, $pfPath, $appCsproj)) {
    Assert (Test-Path -LiteralPath $p) ('missing: ' + $p)
    Copy-Item -LiteralPath $p -Destination $backupDir
}
Log '  backup: 5 files'

# STEP 2: Idempotent restore _notes + Notes in main
Log 'STEP 2: restore _notes + Notes (idempotent)'
$vmText = [System.IO.File]::ReadAllText($vmPath)
if ($vmText -match '(?m)^    private string _notes = string\.Empty;') {
    Log '  _notes already present, skipping'
} else {
    $anchor = '    public ObservableCollection<ModelFileRowViewModel> FileRows { get; } = new();'
    if ($vmText -notmatch [regex]::Escape($anchor)) { throw 'FileRows anchor missing in main' }
    $restore = "    private string _notes = string.Empty;`r`n    public string Notes { get => _notes; set { if (_notes != value) { _notes = value; Raise(); ScheduleSave(); } } }`r`n`r`n" + $anchor
    $vmText = $vmText.Replace($anchor, $restore)
    [System.IO.File]::WriteAllText($vmPath, $vmText, $utf8NoBom)
    Log '  restored _notes + Notes to main'
}
$vmVerify = [System.IO.File]::ReadAllText($vmPath)
Assert ($vmVerify -match '(?m)^    private string _notes = string\.Empty;') '_notes missing in main'
Assert ($vmVerify -match '(?m)^    public string Notes \{ get => _notes;') 'Notes missing in main'

# STEP 3: Idempotent restore BackButtonText in .Localization.cs
Log 'STEP 3: restore BackButtonText (idempotent)'
$locText = [System.IO.File]::ReadAllText($locPath)
if ($locText -match 'BackButtonText') {
    Log '  BackButtonText already present, skipping'
} else {
    $locAnchor = '    public string SaveButtonText => Loc("Card.Actions.Save", "Save");'
    if ($locText -notmatch [regex]::Escape($locAnchor)) { throw 'SaveButtonText anchor missing in .Localization.cs' }
    $restore = @'
    public string BackButtonText => Loc("Card.Actions.Back", "\u2190 Back");

'@ + $locAnchor
    $locText = $locText.Replace($locAnchor, $restore)
    [System.IO.File]::WriteAllText($locPath, $locText, $utf8NoBom)
    Log '  restored BackButtonText to .Localization.cs'
}
$locVerify = [System.IO.File]::ReadAllText($locPath)
Assert ($locVerify -match 'BackButtonText') 'BackButtonText missing in .Localization.cs'

# STEP 4: Build App.csproj (CRITICAL FIX - full App, not Tests)
Log 'STEP 4: dotnet build App.csproj'
Log ('  target: ' + $appCsproj)
$buildOutput = & dotnet build $appCsproj -c Debug --nologo 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    Log 'BUILD FAILED'
    $buildOutput -split "`r?`n" | Select-Object -Last 50 | ForEach-Object { Log ('  ' + $_) }
    throw ('dotnet build App.csproj failed - roll back from: ' + $backupDir)
}
Log '  build OK (0 errors)'

# STEP 5: PATCH_FORMAT - update R19, add R22
Log 'STEP 5: PATCH_FORMAT R19 update + R22'
Replace-Exact -Path $pfPath `
    -Old '| **R19** | `dotnet build` in a patch MUST pass an explicit `.csproj` (or `.sln`) path. Root of MiniCodex has no `.sln`. Use `src/MiniCodex.Tests/MiniCodex.Tests.csproj` (transitive). Precedent: 0.7.0a.1 STEP 3 failed MSB1003. | manual |' `
    -New '| **R19** | `dotnet build` in a patch MUST pass an explicit `.csproj` (or `.sln`) path. Root has no `.sln`. **See R22 for which csproj.** Precedent: 0.7.0a.1 STEP 3 failed MSB1003. | manual |'

$pfText = [System.IO.File]::ReadAllText($pfPath)
$r21Anchor = '| **R21** | For multi-block refactor'
if ($pfText -notmatch [regex]::Escape($r21Anchor)) { throw 'R21 anchor missing' }
$r21Start = $pfText.IndexOf($r21Anchor)
$r21End = $pfText.IndexOf("`n", $r21Start) + 1
$r22 = '| **R22** | Patch build gatekeeper MUST target `src/MiniCodex.App/MiniCodex.App.csproj` (full App + transitive Core/Data/Render). `src/MiniCodex.Tests/MiniCodex.Tests.csproj` references only Core/Data/Render, NOT App - building it does not verify App compilation. Precedent: 0.7.0c-g "build OK" but App broken; caught only when `dotnet run` ran. | manual |' + "`r`n"
$pfText = $pfText.Substring(0, $r21End) + $r22 + $pfText.Substring($r21End)
[System.IO.File]::WriteAllText($pfPath, $pfText, $utf8NoBom)
$pfVerify = [System.IO.File]::ReadAllText($pfPath)
Assert ($pfVerify -match 'R22.*App\.csproj') 'R22 not added'
Assert ($pfVerify -match 'See R22 for which csproj') 'R19 not updated'

# STEP 6: CHANGELOG
Log 'STEP 6: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $vmLines = (Get-Content -LiteralPath $vmPath).Count
    $entry = "## [$version] - $dateStr`r`n`r`n### Fixed`r`n- Restore _notes field + Notes property in main (removed by 0.7.0g STEP 3 overreach).`r`n- Restore BackButtonText in .Localization.cs (removed by 0.7.0g STEP 4 overreach).`r`n- Restore build gatekeeper: build App.csproj, not Tests.csproj.`r`n`r`n### Critical finding`r`n- 0.7.0c-g 'build OK' verified only Core/Data/Render. Tests.csproj does NOT reference App.csproj. UI compilation was un-verified from 0.7.0c onward. Precedent: 0.7.0d may have silently broken App; caught now on 0.7.0g via dotnet run.`r`n- All future patches MUST build App.csproj (R22 added to PATCH_FORMAT section 9).`r`n- Corrected earlier misconception: nameof(X) DOES require X in scope (CS0103 if missing). Compiler catches; no nameof audit needed.`r`n`r`n### Result`r`n- Main file: $vmLines lines.`r`n- App build verified: 0 errors.`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.7.0g.2 applied ==='
Log ('Backup: ' + $backupDir)
Log 'NEXT: dotnet test --no-build -c Debug src\MiniCodex.Tests\MiniCodex.Tests.csproj'
Log 'NEXT: dotnet run --project src\MiniCodex.App\MiniCodex.App.csproj (About: 0.2.0+<hash>)'
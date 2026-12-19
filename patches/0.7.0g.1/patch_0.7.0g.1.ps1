# patch_0.7.0g.1.ps1 - Restore _notes, Notes, BackButtonText; add nameof audit

$version = '0.7.0g.1'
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

Write-Host '=== MiniCodex patch 0.7.0g.1 STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.cs'
$locPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.Localization.cs'
$testsCsproj = Join-Path $projectRoot 'src\MiniCodex.Tests\MiniCodex.Tests.csproj'
foreach ($p in @($changelogPath, $vmPath, $locPath, $testsCsproj)) {
    Assert (Test-Path -LiteralPath $p) ('missing: ' + $p)
    Copy-Item -LiteralPath $p -Destination $backupDir
}
Log '  backup: 4 files'

# STEP 2: Restore _notes + Notes to main before FileRows
Log 'STEP 2: restore _notes + Notes'
$anchor = '    public ObservableCollection<ModelFileRowViewModel> FileRows { get; } = new();'
$restoreNotes = @'
    private string _notes = string.Empty;
    public string Notes { get => _notes; set { if (_notes != value) { _notes = value; Raise(); ScheduleSave(); } } }

'@ + $anchor
Replace-Exact -Path $vmPath -Old $anchor -New $restoreNotes
$vmVerify = [System.IO.File]::ReadAllText($vmPath)
Assert ($vmVerify -match '(?m)^    private string _notes = string\.Empty;') 'main missing _notes'
Assert ($vmVerify -match '(?m)^    public string Notes \{ get => _notes;') 'main missing Notes property'

# STEP 3: Restore BackButtonText to .Localization.cs
Log 'STEP 3: restore BackButtonText'
$locAnchor = '    public string SaveButtonText => Loc("Card.Actions.Save", "Save");'
$locNew = @'
    public string BackButtonText => Loc("Card.Actions.Back", "\u2190 Back");
'@ + $locAnchor
Replace-Exact -Path $locPath -Old $locAnchor -New $locNew
$locVerify = [System.IO.File]::ReadAllText($locPath)
Assert ($locVerify -match 'BackButtonText') '.Localization.cs missing BackButtonText'

# STEP 4: nameof audit (all partials)
Log 'STEP 4: nameof audit'
$allFiles = @($vmPath) + (Get-ChildItem -Path (Split-Path $vmPath) -Filter 'ModelCardPageViewModel.*.cs' | Select-Object -ExpandProperty FullName)
Log ('  scanning ' + $allFiles.Count + ' files')
$allContent = ''
foreach ($f in $allFiles) { $allContent += [System.IO.File]::ReadAllText($f) }

$nameofMatches = [regex]::Matches($allContent, 'nameof\(([A-Za-z_][\w]*)\)')
$targets = @($nameofMatches | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
Log ('  nameof targets: ' + $targets.Count)

$missing = @()
foreach ($t in $targets) {
    $pattern = '(?m)^\s+(public|private|internal|protected)\s+[\w\<\>\[\]\?\s,]+\s+' + [regex]::Escape($t) + '\b'
    if ($allContent -notmatch $pattern) {
        $missing += $t
    }
}
if ($missing.Count -gt 0) {
    Log ('  AUDIT FAIL: ' + $missing.Count + ' nameof targets without declaration: ' + ($missing -join ', '))
    throw ('Audit failed: undeclared nameof targets')
}
Log ('  audit OK: all ' + $targets.Count + ' nameof targets declared')

# STEP 5: Build
Log 'STEP 5: dotnet build Tests.csproj'
$buildOutput = & dotnet build $testsCsproj -c Debug --nologo 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    Log 'BUILD FAILED'
    $buildOutput -split "`r?`n" | Select-Object -Last 40 | ForEach-Object { Log ('  ' + $_) }
    throw ('dotnet build failed - roll back from: ' + $backupDir)
}
Log '  build OK (0 errors)'

# STEP 6: CHANGELOG
Log 'STEP 6: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $vmLines = (Get-Content -LiteralPath $vmPath).Count
    $entry = "## [$version] - $dateStr`r`n`r`n### Fixed`r`n- Restore _notes field + Notes property in main (removed by 0.7.0g STEP 3 overreach: StatusPlannedLabel -> FileRows swallowed both).`r`n- Restore BackButtonText in .Localization.cs (silently removed by 0.7.0d STEP 3 overreach: _minLambert -> _saveState swallowed it; nameof(BackButtonText) in RefreshLocalized compiled without symbol, XAML binding silently empty since 0.7.0d).`r`n- Add nameof audit: scan all partials for nameof(X) targets, verify each is declared. Would have caught the 0.7.0d silent removal.`r`n`r`n### Result`r`n- Main file: $vmLines lines.`r`n- Build verified: 0 errors.`r`n- Discovery: nameof(X) is compile-time string, does not require X. Tests cannot catch silent removals of nameof-only targets. Permanent lesson.`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.7.0g.1 applied ==='
Log ('Backup: ' + $backupDir)
Log 'NEXT: dotnet test --no-build -c Debug src\MiniCodex.Tests\MiniCodex.Tests.csproj'
Log 'NEXT: dotnet run --project src\MiniCodex.App\MiniCodex.App.csproj'
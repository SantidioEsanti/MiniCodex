# patch_0.8.17a.1-fix-semicolons.ps1 - Fix orphaned semicolons from 0.8.17a
Write-Host "=== MiniCodex patch 0.8.17a.1-fix-semicolons STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.17a.1-fix-semicolons'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$target        = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\LibraryViewModel.cs'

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

Log "projectRoot = $projectRoot"
Log "target      = $target"

# STEP 1: Backup
Log "STEP 1: backup LibraryViewModel.cs"
Copy-Item -LiteralPath $target -Destination (Join-Path $backupDir "LibraryViewModel.cs.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)

$p1 = 'public ObservableCollection<ModelCardViewModel> Cards \{ get; \} = new\(\)\r?\n'
$cnt1 = [regex]::Matches($content, $p1).Count
Log "  gate1: broken Cards anchor count = $cnt1 (must be 1)"
Assert ($cnt1 -eq 1) "broken Cards anchor count=$cnt1 - state unexpected"

$p2 = 'new RelayCommand\(CloseLightbox\);;'
$cnt2 = [regex]::Matches($content, $p2).Count
Log "  gate2: double-semicolon anchor count = $cnt2 (must be 1)"
Assert ($cnt2 -eq 1) "double-semicolon anchor count=$cnt2 - state unexpected"

# STEP 3: Fix 1 - add ; after Cards new()
Log "STEP 3: add semicolon to Cards property"
$content = [regex]::Replace($content, '(public ObservableCollection<ModelCardViewModel> Cards \{ get; \} = new\(\))(\r?\n)', '$1;$2')
Log "  step3: added ;"

# STEP 4: Fix 2 - remove orphaned semicolon
Log "STEP 4: remove orphaned semicolon"
$content = [regex]::Replace($content, 'new RelayCommand\(CloseLightbox\);;', 'new RelayCommand(CloseLightbox);')
Log "  step4: removed extra ;"

[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

# STEP 5: Build
Log "STEP 5: build gatekeeper (App.csproj, Debug)"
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

# STEP 6: CHANGELOG
Log "STEP 6: CHANGELOG"
$marker = '<!-- patch 0.8.17a.1-fix-semicolons applied -->'
$entry = @'
## 0.8.17a.1 - Fix orphaned semicolons from 0.8.17a

- Cards property: added missing `;` after `= new()` (CS1002 at 75,79).
- CloseLightboxCommand: removed `;;` -> `;` (CS1519 at 84,103).
- Root cause: 0.8.17a anchor `Cards { get; } = new()` was a prefix of `Cards { get; } = new();`; the original `;` got concatenated into the inserted block.
- Lesson: anchor must be a full statement including trailing `;`, not a prefix of a larger expression.

'@
if (Test-Path $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    if ($cl.Contains($marker)) { Log "  marker already present - skipping" }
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
Write-Host "Expected: no visual change. Lightbox backend loaded but no overlay yet (0.8.17b pending)."
Write-Host "Clicking thumbnails now sets IsLightboxOpen=true (invisible until 0.8.17b)."
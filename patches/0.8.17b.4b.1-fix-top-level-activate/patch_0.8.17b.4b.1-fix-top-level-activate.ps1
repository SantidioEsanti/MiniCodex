# patch_0.8.17b.4b.1-fix-top-level-activate.ps1 - Cast TopLevel to Window for Activate()
Write-Host "=== MiniCodex patch 0.8.17b.4b.1-fix-top-level-activate STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.17b.4b.1-fix-top-level-activate'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$target        = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.Lightbox.cs'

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
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"
Log "target      = $target"

# STEP 1: Backup
Log "STEP 1: backup LibraryView.Lightbox.cs"
Copy-Item -LiteralPath $target -Destination (Join-Path $backupDir "LibraryView.Lightbox.cs.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)

$oldLine = '            TopLevel.GetTopLevel(this)?.Activate();'
$cnt = [regex]::Matches($content, [regex]::Escape($oldLine)).Count
Log "  gate1: old Activate line count = $cnt (must be 1)"
Assert ($cnt -eq 1) "old Activate line count=$cnt - unexpected state"

$newLine = '            (TopLevel.GetTopLevel(this) as Window)?.Activate();'
$cntNew = [regex]::Matches($content, [regex]::Escape($newLine)).Count
Log "  gate2: new Activate line count = $cntNew (must be 0)"
Assert ($cntNew -eq 0) "new Activate line already present - patch may already be applied"

# STEP 3: Replace
Log "STEP 3: cast TopLevel to Window"
$content = Replace-Exact -Content $content -Old $oldLine -New $newLine -ExpectedCount 1
Log "  step3: replaced"

[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

# STEP 4: Build
Log "STEP 4: build gatekeeper (App.csproj, Debug)"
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

# STEP 5: CHANGELOG
Log "STEP 5: CHANGELOG"
$marker = '<!-- patch 0.8.17b.4b.1-fix-top-level-activate applied -->'
$entry = @'
## 0.8.17b.4b.1 - Fix TopLevel.Activate -> Window.Activate

- LibraryView.Lightbox.cs: CS1061 TopLevel has no Activate (that's Window).
- Fix: (TopLevel.GetTopLevel(this) as Window)?.Activate();
- XAML PropertyChanged wiring compiles fine in Avalonia 11 (no AVLN errors).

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
Write-Host "Expected:"
Write-Host "  - Click thumbnail: lightbox opens."
Write-Host "  - Press Esc immediately (without alt-tab): closes."
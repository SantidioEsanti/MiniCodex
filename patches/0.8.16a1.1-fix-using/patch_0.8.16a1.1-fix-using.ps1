# patch_0.8.16a1.1-fix-using.ps1 - Add missing using for ObservableCollection
Write-Host "=== MiniCodex patch 0.8.16a1.1-fix-using STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.16a1.1-fix-using'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$target        = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardViewModel.cs'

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

# STEP 1: Backup (R5, R6)
Log "STEP 1: backup ModelCardViewModel.cs"
$bkPath = Join-Path $backupDir "ModelCardViewModel.cs.bak_$version"
Copy-Item -LiteralPath $target -Destination $bkPath -Force
Log "  backed up -> $bkPath"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)

$anchor = 'using MiniCodex.App.Services;'
$cnt = [regex]::Matches($content, [regex]::Escape($anchor)).Count
Log "  gate1: 'using MiniCodex.App.Services;' count = $cnt (must be 1)"
Assert ($cnt -eq 1) "using anchor count=$cnt - file changed unexpectedly"

$cntHas = [regex]::Matches($content, [regex]::Escape('using System.Collections.ObjectModel;')).Count
Log "  gate2: 'using System.Collections.ObjectModel;' count = $cntHas (must be 0)"
Assert ($cntHas -eq 0) "already fixed - patch may already be applied"

# STEP 3: insert using
Log "STEP 3: insert using System.Collections.ObjectModel;"
$replacement = 'using MiniCodex.App.Services;' + "`r`n" + 'using System.Collections.ObjectModel;'
$content = Replace-Exact -Content $content -Old $anchor -New $replacement -ExpectedCount 1
Log "  inserted [using directive]"

[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

# STEP 4: build gatekeeper (R19, R22, Debug)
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
Log "STEP 5: CHANGELOG prepend entry + marker"
$marker = '<!-- patch 0.8.16a1.1-fix-using applied -->'
$entry = @'
## 0.8.16a1.1 - Fix missing using for ObservableCollection

- ModelCardViewModel.cs: added `using System.Collections.ObjectModel;`.
- Unblocks 0.8.16a1 (HoverAssets ObservableCollection<CardAssetThumbnail>).

'@
if (Test-Path $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    if ($cl.Contains($marker)) {
        Log "  marker already present - skipping CHANGELOG"
    } else {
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
Write-Host "Expected: app starts, cards work as before. Hover still shows ... button."
Write-Host "HoverAssets loads only for models with associated images; check logs for '[ModelCardViewModel] LoadHoverAssetsAsync failed' (should NOT appear)."
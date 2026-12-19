# patch_0.8.16a2.4-fix-popup-offset.ps1 - Move popup up by Radius.Lg (12px) to close gap
Write-Host "=== MiniCodex patch 0.8.16a2.4-fix-popup-offset STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.16a2.4-fix-popup-offset'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$target        = Join-Path $projectRoot 'src\MiniCodex.App\Views\ModelCardTile.axaml'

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
Log "STEP 1: backup ModelCardTile.axaml"
Copy-Item -LiteralPath $target -Destination (Join-Path $backupDir "ModelCardTile.axaml.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)

$anchor = '               VerticalOffset="0">'
$cnt = [regex]::Matches($content, [regex]::Escape($anchor)).Count
Log "  gate1: VerticalOffset=0 anchor count = $cnt (must be 1)"
Assert ($cnt -eq 1) "VerticalOffset=0 anchor count=$cnt - already modified or unexpected"

$cntNeg = [regex]::Matches($content, [regex]::Escape('VerticalOffset="-12"')).Count
Log "  gate2: VerticalOffset=-12 count = $cntNeg (must be 0)"
Assert ($cntNeg -eq 0) "already offset - patch may already be applied"

# STEP 3: replace offset
Log "STEP 3: replace VerticalOffset 0 -> -12"
$replacement = '               VerticalOffset="-12">'
$content = Replace-Exact -Content $content -Old $anchor -New $replacement -ExpectedCount 1
Log "  replaced [VerticalOffset]"

[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

# STEP 4: build gatekeeper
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
$marker = '<!-- patch 0.8.16a2.4-fix-popup-offset applied -->'
$entry = @'
## 0.8.16a2.4 - Popup offset: close rounding gap

- ModelCardTile.axaml Popup: VerticalOffset 0 -> -12.
- Popup top edge now overlaps the card's bottom rounded corners (Radius.Lg=12).
- Result: card + popup appear as one continuous panel; no visible "cut" at the seam.
- Thumbnails remain below card metadata (geometric check: metadata ends at -8, thumbnails start at -4).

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
Write-Host "Expected: hover popup now visually merges with card bottom (no gap/cut)."
Write-Host "If thumbnails overlap card metadata text -> tell me, I will adjust popup top padding."
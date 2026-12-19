# patch_0.8.17b.3a-x-glyph.ps1 - Replace U+2715 with U+00D7 (clean X glyph)
Write-Host "=== MiniCodex patch 0.8.17b.3a-x-glyph STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.17b.3a-x-glyph'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$target        = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.axaml'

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

# STEP 1: Backup
Log "STEP 1: backup LibraryView.axaml"
Copy-Item -LiteralPath $target -Destination (Join-Path $backupDir "LibraryView.axaml.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)

$cnt = [regex]::Matches($content, [regex]::Escape('Content="&#x2715;"')).Count
Log "  gate1: &#x2715; count = $cnt (must be 1)"
Assert ($cnt -eq 1) "&#x2715; count=$cnt - unexpected"

$cntNew = [regex]::Matches($content, [regex]::Escape('Content="&#x00D7;"')).Count
Log "  gate2: &#x00D7; count = $cntNew (must be 0)"
Assert ($cntNew -eq 0) "&#x00D7; already present - patch may already be applied"

# STEP 3: replace
Log "STEP 3: replace glyph"
$content = $content.Replace('Content="&#x2715;"', 'Content="&#x00D7;"')
[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

# STEP 4: build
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
$marker = '<!-- patch 0.8.17b.3a-x-glyph applied -->'
$entry = @'
## 0.8.17b.3a - X close button glyph fix

- LibraryView.axaml: Content "&#x2715;" (U+2715) -> "&#x00D7;" (U+00D7).
- U+2715 has inconsistent metrics in some fonts (offset/clipping); U+00D7 is universal.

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
Write-Host "Expected: X in lightbox top-right is now U+00D7 (smaller, centered, no clipping)."
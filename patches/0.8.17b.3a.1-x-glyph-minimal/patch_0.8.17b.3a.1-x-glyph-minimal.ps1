# patch_0.8.17b.3a.1-x-glyph-minimal.ps1 - Replace U+2715 -> U+00D7 (minimal, no false gates)
Write-Host "=== MiniCodex patch 0.8.17b.3a.1-x-glyph-minimal STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.17b.3a.1-x-glyph-minimal'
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

# STEP 2: Pre-flight (only one gate: old value must exist exactly once)
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)

$oldCount = [regex]::Matches($content, [regex]::Escape('Content="&#x2715;"')).Count
Log "  gate1: Content=`"&#x2715;`" count = $oldCount (must be 1)"
Assert ($oldCount -eq 1) "old glyph count=$oldCount - expected exactly 1 (lightbox X button)"

# STEP 3: replace (one call, one effect)
Log "STEP 3: replace glyph"
$newContent = $content.Replace('Content="&#x2715;"', 'Content="&#x00D7;"')
$newCount = [regex]::Matches($newContent, [regex]::Escape('Content="&#x2715;"')).Count
Log "  post-check: Content=`"&#x2715;`" after replace = $newCount (must be 0)"
Assert ($newCount -eq 0) "old glyph still present after replace"

[System.IO.File]::WriteAllText($target, $newContent, (New-Object System.Text.UTF8Encoding($false)))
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
$marker = '<!-- patch 0.8.17b.3a.1-x-glyph-minimal applied -->'
$entry = @'
## 0.8.17b.3a.1 - X glyph minimal fix

- LibraryView.axaml: Content "&#x2715;" -> "&#x00D7;" (one replacement, one unique anchor).
- v3a.1 removed the false "already applied" gate (&#x00D7; exists elsewhere in file).
- Lesson: only gate on the OLD value (count==1), never on the NEW value (count==0).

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
Write-Host "Expected: X in lightbox top-right is now U+00D7 (clean, centered)."
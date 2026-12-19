# patch_0.8.17b.3-fix-lightbox-esc-and-x.ps1 - Esc via existing Panel.KeyBindings, X glyph fix
Write-Host "=== MiniCodex patch 0.8.17b.3-fix-lightbox-esc-and-x STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.17b.3-fix-lightbox-esc-and-x'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$axFile        = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.axaml'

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
Log "target      = $axFile"

# STEP 1: Backup
Log "STEP 1: backup LibraryView.axaml"
Copy-Item -LiteralPath $axFile -Destination (Join-Path $backupDir "LibraryView.axaml.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($axFile)

$cntX = [regex]::Matches($content, [regex]::Escape('Content="&#x2715;"')).Count
Log "  gate1: old X button (&#x2715;) count = $cntX (must be 1)"
Assert ($cntX -eq 1) "old X button count=$cntX - unexpected state"

$cntKeyCloser = [regex]::Matches($content, [regex]::Escape('</Panel.KeyBindings>')).Count
Log "  gate2: </Panel.KeyBindings> count = $cntKeyCloser (must be 1)"
Assert ($cntKeyCloser -eq 1) "Panel.KeyBindings closer count=$cntKeyCloser"

$cntNewKey = [regex]::Matches($content, [regex]::Escape('Gesture="Escape"')).Count
Log "  gate3: Escape keybinding count = $cntNewKey (must be 0)"
Assert ($cntNewKey -eq 0) "Escape keybinding already present - patch may already be applied"

# STEP 3: Replace X glyph (U+2715 -> U+00D7)
Log "STEP 3: replace X glyph"
$content = $content.Replace('Content="&#x2715;"', 'Content="&#x00D7;"')
Log "  step3: U+2715 -> U+00D7"

# STEP 4: Insert Escape keybinding (with fallback)
Log "STEP 4: insert Escape keybinding into existing Panel.KeyBindings"
$keybindLine = '            <KeyBinding Gesture="Escape" Command="{Binding CloseLightboxCommand}"/>'

# Try precise anchor (8-space indent based on get-context line 20)
$preciseAnchor = "`r`n        </Panel.KeyBindings>"
$cntPrecise = [regex]::Matches($content, [regex]::Escape($preciseAnchor)).Count
Log "  precise anchor count = $cntPrecise"

if ($cntPrecise -eq 1) {
    $replacement = "`r`n" + $keybindLine + "`r`n        </Panel.KeyBindings>"
    $content = $content.Replace($preciseAnchor, $replacement)
    Log "  step4a: inserted with precise anchor (8-space indent)"
} else {
    # Fallback: insert before </Panel.KeyBindings> using MatchEvaluator (no backref)
    $content = [regex]::Replace(
        $content,
        [regex]::Escape('</Panel.KeyBindings>'),
        [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $keybindLine + "`r`n        " + $m.Value },
        1)
    Log "  step4b: inserted with fallback (MatchEvaluator, normalized indent)"
}

$cntNewAfter = [regex]::Matches($content, [regex]::Escape('Gesture="Escape"')).Count
Log "  gate4: Escape keybinding after insert = $cntNewAfter (must be 1)"
Assert ($cntNewAfter -eq 1) "Escape keybinding after insert=$cntNewAfter"

[System.IO.File]::WriteAllText($axFile, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote LibraryView.axaml"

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
$marker = '<!-- patch 0.8.17b.3-fix-lightbox-esc-and-x applied -->'
$entry = @'
## 0.8.17b.3 - Esc via KeyBindings, X glyph fix

- LibraryView.axaml: added KeyBinding Gesture="Escape" -> CloseLightboxCommand in existing Panel.KeyBindings.
- X close button: Content "&#x2715;" (U+2715) -> "&#x00D7;" (U+00D7, clean metrics).
- No code-behind changes (v1/v2 failed on class-anchor; Panel.KeyBindings existed all along).
- R17 lesson: when anchors on code-behind structure fail 3+ times, look for existing XAML mechanisms (KeyBindings, Styles) before writing C#.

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
Write-Host "  - Open lightbox, press Esc -> closes."
Write-Host "  - X in top-right: clean glyph, centered, no clipping."
# patch_0.8.18-docs-session-close.ps1 - Session close: v0.3.0 milestone, R25-R30
Write-Host "=== MiniCodex patch 0.8.18-docs-session-close STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.18-docs-session-close'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$handoffFile   = Join-Path $projectRoot 'docs\HANDOFF.md'
$formatFile    = Join-Path $projectRoot 'docs\PATCH_FORMAT.md'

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
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount (first 60: '$($Old.Substring(0,[Math]::Min(60,$Old.Length)))')"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"

# STEP 1: Backup
Log "STEP 1: backup 2 files"
Copy-Item -LiteralPath $handoffFile -Destination (Join-Path $backupDir "HANDOFF.md.bak_$version") -Force
Copy-Item -LiteralPath $formatFile  -Destination (Join-Path $backupDir "PATCH_FORMAT.md.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$handoff = [System.IO.File]::ReadAllText($handoffFile)
$format  = [System.IO.File]::ReadAllText($formatFile)

$cnt1 = [regex]::Matches($handoff, [regex]::Escape('# HANDOFF - MiniCodex v0.2.0')).Count
Log "  gate1: HANDOFF header count = $cnt1 (must be 1)"
Assert ($cnt1 -eq 1) "HANDOFF header count=$cnt1"

$cnt2 = [regex]::Matches($handoff, [regex]::Escape('0.8.14-handoff-refresh | This patch: HANDOFF.md state refresh to 2026-12-07')).Count
Log "  gate2: patch history end anchor count = $cnt2 (must be 1)"
Assert ($cnt2 -eq 1) "patch history end anchor count=$cnt2"

$cnt3 = [regex]::Matches($format, [regex]::Escape('## 10. Anti-patterns added in v1.2')).Count
Log "  gate3: PATCH_FORMAT section 10 count = $cnt3 (must be 1)"
Assert ($cnt3 -eq 1) "PATCH_FORMAT section 10 count=$cnt3"

# Normalize line endings to \n for reliable matching
$handoffNorm = $handoff.Replace("`r`n", "`n")
$formatNorm = $format.Replace("`r`n", "`n")

# STEP 3: Update HANDOFF.md Header
Log "STEP 3: HANDOFF.md header (v0.2.0 -> v0.3.0)"
$oldHeader = @'
# HANDOFF - MiniCodex v0.2.0

Date: 2026-12-07
Project version: 0.2.0 (0.3.0 release pending, deferred to separate session)
Status: tests pending re-run; latest patch build OK (App.csproj -c Debug, R22)
Companion doc: docs/PATCH_FORMAT.md v1.2 (rules R1-R24)
'@.Replace("`r`n", "`n").TrimEnd()

$newHeader = @'
# HANDOFF - MiniCodex v0.3.0

Date: 2026-12-09
Project version: 0.3.0 (released)
Status: 60/60 tests passed; latest patch build OK (App.csproj -c Debug, R22)
Companion doc: docs/PATCH_FORMAT.md v1.3 (rules R1-R30)
'@.Replace("`r`n", "`n").TrimEnd()

$handoffNorm = Replace-Exact -Content $handoffNorm -Old $oldHeader -New $newHeader -ExpectedCount 1
Log "  step3: header updated"

# STEP 4: Insert UI Redesign section before Cleanup
Log "STEP 4: HANDOFF.md UI Redesign section"
$anchorCleanup = '### Cleanup (unchanged)'
$uiSection = @'
### UI Redesign & Lightbox (CLOSED 2026-12-09)

Delivered in patches 0.8.15a - 0.8.17b.4b.1:
- Theme.axaml: Light/Dark tokens, semantic brushes, border/radius/spacing.
- ModelCardTile redesign: permanent bottom info-panel, no empty frames.
- UniformGridLayout: centering + equal spacing.
- Hover popup: lazy-loaded asset thumbnails (ISide repository).
- Lightbox overlay: full-screen semi-transparent viewer for assets.
- Esc key focus handling: Popup steals focus; fixed via delayed TopLevel.Activate() + Focus().

### Cleanup (unchanged)
'@.Replace("`r`n", "`n").TrimEnd()

$handoffNorm = Replace-Exact -Content $handoffNorm -Old $anchorCleanup -New $uiSection -ExpectedCount 1
Log "  step4: UI section inserted"

# STEP 5: Append Patch history
Log "STEP 5: HANDOFF.md patch history append"
$oldHistoryEnd = '| 0.8.14-handoff-refresh | This patch: HANDOFF.md state refresh to 2026-12-07 |'
$newHistoryRows = @'
| 0.8.14-handoff-refresh | This patch: HANDOFF.md state refresh to 2026-12-07 |
| 0.8.15a-theme-scaffold-neutral | Theme.axaml scaffold (Light/Dark tokens) |
| 0.8.15b-card-redesign | ModelCardTile info-panel, no empty frames |
| 0.8.15c-grid-layout | UniformGridLayout centering + spacing |
| 0.8.16a-asset-thumbnail-vm | CardAssetThumbnail, lazy load on hover |
| 0.8.16a2-popup-offset | Hover popup overlaps card bottom |
| 0.8.17a-lightbox-logic | Backend for asset fullscreen viewer |
| 0.8.17b-lightbox-ui | UI overlay for fullscreen viewer |
| 0.8.18-docs-session-close | This patch: v0.3.0 milestone + R25-R30 |
'@.Replace("`r`n", "`n").TrimEnd()

$handoffNorm = Replace-Exact -Content $handoffNorm -Old $oldHistoryEnd -New $newHistoryRows -ExpectedCount 1
Log "  step5: history appended"

# STEP 6: Append R25-R30 to PATCH_FORMAT.md
Log "STEP 6: PATCH_FORMAT.md new rules R25-R30"
$oldFormatEnd = '## 10. Anti-patterns added in v1.2'
$newRules = @'
| **R25** | `Border`/`UserControl`/`Window` accept exactly **1 child**. Always wrap multiple elements in `Grid`/`Panel`. Precedent: 0.8.16a2.2, 0.8.17b.1. | manual review |
| **R26** | XAML `PropertyChanged="Handler"` on AvaloniaObject compiles in Avalonia 11. Precedent: 0.8.17b.4b proved it works. | manual review |
| **R27** | `TopLevel` has no `Activate()`, only `Window`. Cast required. Precedent: 0.8.17b.4b.1. | manual review |
| **R28** | `KeyBindings` require focus in subtree. Popup steals focus on close. Use delayed `Focus()` + `TopLevel.Activate()`. Precedent: 0.8.17b.4b. | manual review |
| **R29** | Anchor for `Replace-Exact` in C# must include trailing `;` to avoid orphaned semicolons. Precedent: 0.8.17a -> 0.8.17a.1. | manual review |
| **R30** | Fluent `Button` `Padding` clips glyphs. Use `Padding="0"` + `HorizontalContentAlignment="Center"`. Precedent: 0.8.17b.3a.1 -> 0.8.17b.4a. | manual review |

## 10. Anti-patterns added in v1.2
'@.Replace("`r`n", "`n").TrimEnd()

$formatNorm = Replace-Exact -Content $formatNorm -Old $oldFormatEnd -New $newRules -ExpectedCount 1
Log "  step6: rules appended"

# Write back with CRLF (standard for this project)
$handoffFinal = $handoffNorm.Replace("`n", "`r`n")
$formatFinal = $formatNorm.Replace("`n", "`r`n")

[System.IO.File]::WriteAllText($handoffFile, $handoffFinal, (New-Object System.Text.UTF8Encoding($false)))
[System.IO.File]::WriteAllText($formatFile, $formatFinal, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote HANDOFF.md, PATCH_FORMAT.md"

# STEP 7: Build
Log "STEP 7: build gatekeeper (App.csproj, Debug)"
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

# STEP 8: CHANGELOG
Log "STEP 8: CHANGELOG"
$marker = '<!-- patch 0.8.18-docs-session-close applied -->'
$entry = @'
## 0.8.18 - Docs session close: v0.3.0 milestone + R25-R30

- HANDOFF.md: header v0.2.0 -> v0.3.0, date, status (60/60 tests). Added "UI Redesign & Lightbox (CLOSED)" section.
- HANDOFF.md: patch history appended 0.8.15a - 0.8.18.
- PATCH_FORMAT.md: added rules R25-R30 (Border 1-child, PropertyChanged in XAML, TopLevel.Activate cast, KeyBindings focus, C# anchor trailing semicolon, Fluent Button padding clip).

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
Write-Host "Session close complete. Project is now at v0.3.0 milestone."
Write-Host "Run handoff-pack one last time to capture final state:"
Write-Host "  powershell -ExecutionPolicy Bypass -File 'D:\AI\MiniCodex\tools\handoff-pack.ps1'"
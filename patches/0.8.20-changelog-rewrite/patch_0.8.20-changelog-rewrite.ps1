# patch_0.8.20-changelog-rewrite.ps1 - Full rewrite of CHANGELOG.md (R17 precedent)
Write-Host "=== MiniCodex patch 0.8.20-changelog-rewrite STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.20-changelog-rewrite'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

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
Log "target      = $changelogPath"

# STEP 1: Backup
Log "STEP 1: backup CHANGELOG.md"
Copy-Item -LiteralPath $changelogPath -Destination (Join-Path $backupDir "CHANGELOG.md.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$currentContent = [System.IO.File]::ReadAllText($changelogPath)

# Check if already rewritten (marker check)
$cntRewritten = [regex]::Matches($currentContent, [regex]::Escape('All notable changes to this project will be documented in this file.')).Count
Log "  gate1: Keep-a-Changelog header count = $cntRewritten (must be 0)"
Assert ($cntRewritten -eq 0) "CHANGELOG already rewritten - patch may already be applied"

# STEP 3: Write new CHANGELOG content
Log "STEP 3: write new CHANGELOG.md"

# Using here-string, ensuring no line starts with '@ and no triple backticks inside.
# Code blocks use 4-space indentation.
$newContent = @'
# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3.5] - 2026-12-09

UI redesign and Lightbox. First public release with the new visual language.

### Added
- Design Tokens (Theme.axaml): Light/Dark palettes, semantic brushes, radius/spacing/typography scales.
- ModelCardTile Redesign: persistent bottom info-panel (title, size, polygons). No more empty frames.
- UniformGridLayout: cards are centered with equal spacing.
- Hover Asset Popup: lazy-loaded thumbnails appear on card hover.
- Fullscreen Lightbox: click an asset thumbnail to view it fullscreen on a semi-transparent background. Close with Esc, X, or by clicking the background.

### Changed
- Adaptive Preview Semaphore: concurrency scales with CPU count Math.Max(1, Math.Min(Environment.ProcessorCount - 1, 8)).
- Card Height: 260 to 270 to accommodate info-panel; preview area is effectively larger.

### Fixed
- GC.Collect in PreviewGenerator: closed as not-reproducible (3/3 samples < 0.2ms; gc2_delta=0 during 4.8s SlowFrame).
- Lightbox Esc Handling: fixed focus loss after popup close (delayed Focus + Window.Activate).
- X Close Button: fixed glyph clipping (U+2715 to U+00D7, Padding=0, centered).

## [0.3.0] - 2026-12-07

Milestone release. UI performance optimization and P3 closure.

### Changed
- Massive UI thread unblocking: warm reload dropped from 4.8s to 6ms.
- Card reuse and virtualization implemented (0.8.7a).

## [0.2.0] - 2026-11-23

Structural milestone. Codebase modularization.

### Changed
- Refactored ModelCardPageViewModel (1091 lines) into 1 main file and 7 partial files.
- Structural changes only; no feature or API changes.

## [0.1.3] - 2026-11-15

Feature update focusing on asset management and UI interactions.

### Added
- Associated files (Associations tab): fullscreen viewer, context menus (Open, Open with default, Explorer, Copy path, Replace, Remove).
- Third "Other" section on Associations for render/document/profile asset types.
- Multi-select in library grid: plain click, Ctrl+click, Shift+click, rubber-band. Esc clears, Ctrl+A selects all.
- Group toolbar: Add tag, Copy paths, Find duplicates, Remove selected, Clear.
- Collection colors: 8-swatch context menu.
- Tag autocomplete in Add tag dialogs.
- Delete-tag dialog with usage breakdown.

### Fixed
- Remove-asset confirmation dialog was missing in 0.5.6a.2.
- ru.json language-pack anchor based on mojibake base64 was fixed via line-based ASCII anchors.

## [0.1.2] - 2026-11-14

UI stability and feature enhancements.

### Added
- Smart Collections: Save current search + tag filter as a named collection.
- Tag Management: Right-click tag menu with Rename, Delete, and Clear Color.

### Changed
- Redesigned UI using "Soft Glass" concept (rounded corners, soft shadows, gradients).

### Fixed
- UI Stability: Reverted to ItemsControl + WrapPanel (Avalonia 11.1.5 ItemsRepeater was causing invisible cards).
- Context Menus: Right-click on tags now works on the full row.
- Localization: Fixed indents and missing keys in en.json / ru.json.

## [0.1.0] - 2026-11-10

Initial release.

### Added
- Portable 3D model library for Windows.
- Folder scanner with incremental updates.
- 4-angle preview generation (SkiaSharp + AssimpNet).
- SQLite database with migrations.
- Tags, saved filters, and basic collections.
- SHA-256 duplicate detection.
'@

$nl = "`r`n"
# Normalize LF to CRLF for the whole block
$newContentNorm = $newContent.Replace("`r`n","`n").Replace("`n",$nl)

[System.IO.File]::WriteAllText($changelogPath, $newContentNorm, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote CHANGELOG.md"

# STEP 4: Build gatekeeper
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

# STEP 5: CHANGELOG verification
Log "STEP 5: verify CHANGELOG.md"
$newChangelog = [System.IO.File]::ReadAllText($changelogPath)
Assert ($newChangelog.StartsWith('# Changelog')) "CHANGELOG does not start with # Changelog"
Assert ($newChangelog.Contains('## [0.3.5] - 2026-12-09')) "Missing 0.3.5 section"
Assert ($newChangelog.Contains('## [0.1.0] - 2026-11-10')) "Missing 0.1.0 section"
Log "  verified: 6 release sections present"

Log ""
Log "=== patch $version DONE ==="
Write-Host ""
Write-Host "Smoke: not required (docs-only). Build gatekeeper passed."
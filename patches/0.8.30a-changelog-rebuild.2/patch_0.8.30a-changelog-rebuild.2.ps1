# patch_0.8.30a-changelog-rebuild.2.ps1 - fix: split bottom patches (0.8.23..0.8.26) into archive
$version = '0.8.30a-changelog-rebuild.2'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot "patches\$version"
$backupDir = Join-Path $patchDir 'backup'
$logPath = Join-Path $patchDir "patch_$version.log"
$ErrorActionPreference = 'Stop'
Write-Host "=== MiniCodex patch $version STARTING ==="

New-Item -ItemType Directory -Force -Path $patchDir | Out-Null

function Log {
    param([string]$msg)
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Assert {
    param([string]$name, [bool]$cond)
    if ($cond) { Log "  $name : OK" }
    else { Log "  $name : FAIL"; throw "Assert failed: $name" }
}

function Convert-UnicodeEscapes {
    param([string]$text)
    return [regex]::Replace($text, '\\u([0-9A-Fa-f]{4})', {
        param($m)
        return [string][char][Convert]::ToInt32($m.Groups[1].Value, 16)
    })
}

Set-Location -LiteralPath $projectRoot

$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$patchesPath = Join-Path $projectRoot 'CHANGELOG.patches.md'
$appCsproj = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'

Log "projectRoot = $projectRoot"

# STEP 1: backup
Log "STEP 1: backup"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
Copy-Item -LiteralPath $changelogPath -Destination (Join-Path $backupDir 'CHANGELOG.md') -Force
Log "  backed up CHANGELOG.md"

# STEP 2: read state
Log "STEP 2: read current state"
$origBytes = [System.IO.File]::ReadAllBytes($changelogPath)
$hasBom = ($origBytes.Length -ge 3 -and $origBytes[0] -eq 0xEF -and $origBytes[1] -eq 0xBB -and $origBytes[2] -eq 0xBF)
Log "  BOM=$hasBom"

$cl = [System.IO.File]::ReadAllText($changelogPath)
$nl = "`r`n"
if (-not $cl.Contains("`r`n") -and $cl.Contains("`n")) { $nl = "`n" }
$nlDesc = 'CRLF'; if ($nl -eq "`n") { $nlDesc = 'LF' }
Log "  nl=$nlDesc"

$lines = [System.IO.File]::ReadAllLines($changelogPath)
Log "  total lines (ReadAllLines): $($lines.Count)"

# STEP 3: locate anchors
Log "STEP 3: locate anchors"
$unrelIdx = -1
$headerIdx = -1
$relStartIdx = -1
$relEndIdx = -1
for ($i = 0; $i -lt $lines.Count; $i++) {
    $t = $lines[$i].Trim()
    if ($unrelIdx -lt 0 -and $t -match '^##\s+\[Unreleased\]\s*$') { $unrelIdx = $i }
    if ($headerIdx -lt 0 -and $t -match '^#\s+Changelog\s*$') { $headerIdx = $i }
    if ($relStartIdx -lt 0 -and $t -match '^##\s+\[0\.3\.5\]\s*-\s*2026-12-09\s*$') { $relStartIdx = $i }
    if ($relEndIdx -lt 0 -and $t -match '^##\s+\[0\.1\.0\]\s*-\s*2026-11-10\s*$') { $relEndIdx = $i }
}
Log "  unrelIdx    = $unrelIdx"
Log "  headerIdx   = $headerIdx"
Log "  relStartIdx = $relStartIdx"
Log "  relEndIdx   = $relEndIdx"

Assert "anchors-found" ($unrelIdx -ge 0 -and $headerIdx -ge 0 -and $relStartIdx -ge 0 -and $relEndIdx -ge 0)
Assert "order" ($unrelIdx -lt $headerIdx -and $headerIdx -lt $relStartIdx -and $relStartIdx -lt $relEndIdx)

# STEP 4: find bottom patches start (first non-empty line after relEndIdx matching patch header/marker)
Log "STEP 4: find bottom patches start"
$bottomPatchesStart = -1
for ($i = $relEndIdx + 1; $i -lt $lines.Count; $i++) {
    $t = $lines[$i].Trim()
    if ($t -eq '') { continue }
    if ($t -match '^##\s+0\.8\.\d' -or $t -match '^<!-- patch ') {
        $bottomPatchesStart = $i
        break
    }
}
Log "  bottomPatchesStart = $bottomPatchesStart"

# STEP 5: gates
Log "STEP 5: gate checks"
$g1 = @($lines | Where-Object { $_.Trim() -match '^##\s+\[Unreleased\]\s*$' }).Count
Log "  gate1: '## [Unreleased]' count = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = @($lines | Where-Object { $_.Trim() -match '^#\s+Changelog\s*$' }).Count
Log "  gate2: '# Changelog' count = $g2 (must be 1)"; Assert "gate2" ($g2 -eq 1)

$g3 = @($lines | Where-Object { $_.Trim() -match '^##\s+\[0\.3\.5\]\s*-\s*2026-12-09\s*$' }).Count
Log "  gate3: '## [0.3.5]' count = $g3 (must be 1)"; Assert "gate3" ($g3 -eq 1)

$patchInRelease = 0
for ($i = $relStartIdx; $i -le $relEndIdx; $i++) {
    if ($lines[$i] -match '^<!-- patch ') { $patchInRelease++ }
}
Log "  gate4: patch markers in release section (0.3.5..0.1.0) = $patchInRelease (must be 0)"; Assert "gate4" ($patchInRelease -eq 0)

$g5 = @($lines | Where-Object { $_.Trim() -match '^##\s+\[0\.3\.7\]\s*-\s*2026-12-19\s*$' }).Count
Log "  gate5: '## [0.3.7]' count = $g5 (must be 0)"; Assert "gate5" ($g5 -eq 0)

$g6 = @($lines | Where-Object { $_.Trim() -match '^##\s+\[0\.3\.6\]\s*-\s*2026-12-11\s*$' }).Count
Log "  gate6: '## [0.3.6]' count = $g6 (must be 0)"; Assert "gate6" ($g6 -eq 0)

$g7 = @($lines | Where-Object { $_.Trim() -match '^##\s+\[0\.3\.7\]\s*-\s*2026-12-19\s*$' }).Count
Log "  gate7: '## [0.3.7]' not present = $g7 (must be 0)"; Assert "gate7" ($g7 -eq 0)

# STEP 6: extract blocks
Log "STEP 6: extract blocks"

$headerBlock = @($lines[$headerIdx..($relStartIdx-1)])
while ($headerBlock.Count -gt 0 -and $headerBlock[$headerBlock.Count-1].Trim() -eq '') {
    if ($headerBlock.Count -eq 1) { $headerBlock = @(); break }
    $headerBlock = $headerBlock[0..($headerBlock.Count-2)]
}
Log "  headerBlock: $($headerBlock.Count) lines"

if ($bottomPatchesStart -lt 0) {
    $releaseOnly = @($lines[$relStartIdx..($lines.Count-1)])
    $bottomPatches = @()
    Log "  bottomPatchesStart not found - tail ends with 0.1.0"
} else {
    $releaseOnly = @($lines[$relStartIdx..($bottomPatchesStart-1)])
    $bottomPatches = @($lines[$bottomPatchesStart..($lines.Count-1)])
    Log "  bottomPatches: $($bottomPatches.Count) lines"
}
while ($releaseOnly.Count -gt 0 -and $releaseOnly[$releaseOnly.Count-1].Trim() -eq '') {
    if ($releaseOnly.Count -eq 1) { $releaseOnly = @(); break }
    $releaseOnly = $releaseOnly[0..($releaseOnly.Count-2)]
}
Log "  releaseOnly: $($releaseOnly.Count) lines"

$topPatches = @($lines[0..($unrelIdx-1)])
while ($topPatches.Count -gt 0 -and $topPatches[$topPatches.Count-1].Trim() -eq '') {
    if ($topPatches.Count -eq 1) { $topPatches = @(); break }
    $topPatches = $topPatches[0..($topPatches.Count-2)]
}
Log "  topPatches: $($topPatches.Count) lines"

# STEP 7: compose blocks 0.3.7 + 0.3.6
Log "STEP 7: compose 0.3.7 + 0.3.6 blocks"

$ruExamples = Convert-UnicodeEscapes '1 \u0444\u0430\u0439\u043B / 2 \u0444\u0430\u0439\u043B\u0430 / 5 \u0444\u0430\u0439\u043B\u043E\u0432'

$block037 = @(
    '## [0.3.7] - 2026-12-19',
    '',
    'Settings UX polish and Lightbox navigation. Portable-only release (win-x64).',
    '',
    '### Added',
    '- **Settings UX** (Iteration 2): colored status badges (Not found / Auto / Manual), path placeholder, short path with tooltip, primary Re-detect + Clear all.',
    '- **Lightbox** (Iteration 3): Reference/Photo groups, arrow navigation, glassmorphism info panel, keyboard (arrows + Esc), auto-hide (3s + 250ms fade), wheel zoom to center (0.5x-5x) + double-click reset.',
    '',
    '### Fixed',
    '- Hover thumbnails: empty on card hover (Bitmap created off UI thread).',
    ('- RU plural-forms: ' + $ruExamples + '.'),
    '- EN plural-forms: 1 file / N files.'
) -join $nl

$block036 = @(
    '## [0.3.6] - 2026-12-11',
    '',
    'Studio UX Update. Portable-only release (win-x64).',
    '',
    '### Changed',
    '- Visual polish: diagonal gradients, cyclorama floor, Skia reflections, transparent PNG previews.',
    '- Added `theme.json` with full color customization + `ShadowEnabled` toggle.',
    '- Added `tools/theme-editor.html` (developer-only, not in release binaries).',
    '',
    '### Fixed',
    '- Localization of numbers/units, `FindDuplicates` raw key, Skia alpha channel loss.',
    '- Build: disabled NuGetAudit to prevent 150s timeouts on offline NuGet fetch.',
    '- AboutViewModel: removed +<sha> from version display by adding IncludeSourceRevisionInInformationalVersion=false.'
) -join $nl

# STEP 8: write CHANGELOG.md
Log "STEP 8: write new CHANGELOG.md"

$parts = @(
    ('<!-- patch ' + $version + ' applied -->'),
    '',
    ($headerBlock -join $nl),
    '',
    '## [Unreleased]',
    '',
    $block037,
    '',
    $block036,
    '',
    ($releaseOnly -join $nl)
)
$newCl = $parts -join $nl
if (-not $newCl.EndsWith($nl)) { $newCl = $newCl + $nl }

$enc = New-Object System.Text.UTF8Encoding($hasBom)
[System.IO.File]::WriteAllText($changelogPath, $newCl, $enc)
Log ("  wrote CHANGELOG.md ({0} bytes)" -f ([System.IO.File]::ReadAllBytes($changelogPath).Length))

# STEP 9: write CHANGELOG.patches.md (archive)
Log "STEP 9: write CHANGELOG.patches.md (archive)"

$archiveHeaderLines = @(
    '# Patch records (archive)',
    '',
    'Historical patch-by-patch records for MiniCodex, extracted from CHANGELOG.md',
    'during patch 0.8.30a-changelog-rebuild (2026-12-19).',
    '',
    'The canonical per-patch logs are in `patches/*/patch_*.log`.',
    '',
    '---'
)
$archiveHeader = $archiveHeaderLines -join $nl

$archiveParts = @(
    $archiveHeader,
    '',
    ($topPatches -join $nl)
)
if ($bottomPatches.Count -gt 0) {
    $archiveParts += ''
    $archiveParts += ($bottomPatches -join $nl)
}
$archiveContent = ($archiveParts -join $nl) + $nl
[System.IO.File]::WriteAllText($patchesPath, $archiveContent, (New-Object System.Text.UTF8Encoding($false)))
Log ("  wrote CHANGELOG.patches.md ({0} bytes)" -f ([System.IO.File]::ReadAllBytes($patchesPath).Length))

# STEP 10: verify
Log "STEP 10: verify structure"
$postLines = [System.IO.File]::ReadAllLines($changelogPath)

$hHdr = @($postLines | Where-Object { $_.Trim() -match '^#\s+Changelog\s*$' }).Count
Log "  '# Changelog' count = $hHdr (must be 1)"; Assert "verify-header" ($hHdr -eq 1)

$hUnrel = @($postLines | Where-Object { $_.Trim() -match '^##\s+\[Unreleased\]\s*$' }).Count
Log "  '## [Unreleased]' count = $hUnrel (must be 1)"; Assert "verify-unrel" ($hUnrel -eq 1)

$relMap = @(
    @{ Name = '0.3.7'; Pat = '^##\s+\[0\.3\.7\]\s*-\s*2026-12-19\s*$' },
    @{ Name = '0.3.6'; Pat = '^##\s+\[0\.3\.6\]\s*-\s*2026-12-11\s*$' },
    @{ Name = '0.3.5'; Pat = '^##\s+\[0\.3\.5\]\s*-\s*2026-12-09\s*$' },
    @{ Name = '0.3.0'; Pat = '^##\s+\[0\.3\.0\]\s*-\s*2026-12-07\s*$' },
    @{ Name = '0.2.0'; Pat = '^##\s+\[0\.2\.0\]\s*-\s*2026-11-23\s*$' },
    @{ Name = '0.1.3'; Pat = '^##\s+\[0\.1\.3\]\s*-\s*2026-11-15\s*$' },
    @{ Name = '0.1.2'; Pat = '^##\s+\[0\.1\.2\]\s*-\s*2026-11-14\s*$' },
    @{ Name = '0.1.0'; Pat = '^##\s+\[0\.1\.0\]\s*-\s*2026-11-10\s*$' }
)
foreach ($entry in $relMap) {
    $cnt = @($postLines | Where-Object { $_.Trim() -match $entry.Pat }).Count
    Log ("  '{0}' count = {1} (must be 1)" -f $entry.Name, $cnt)
    Assert ("verify-" + $entry.Name) ($cnt -eq 1)
}

$totalHeaders = @($postLines | Where-Object { $_ -match '^## \[' }).Count
Log "  total '## [' headers = $totalHeaders (must be 9)"; Assert "verify-total" ($totalHeaders -eq 9)

$oldSync = @($postLines | Where-Object { $_.Trim() -match '^## 0\.3\.[67]-release-sync\s*$' }).Count
Log "  old '*-release-sync' headers = $oldSync (must be 0)"; Assert "verify-no-old-sync" ($oldSync -eq 0)

$strayPatch = 0
foreach ($l in $postLines) { if ($l -match '^<!-- patch ') { $strayPatch++ } }
Log "  total '<!-- patch ' markers = $strayPatch (must be 1)"; Assert "verify-markers" ($strayPatch -eq 1)

Log "  first 25 lines:"
$maxPreview = [Math]::Min(24, $postLines.Count - 1)
for ($i = 0; $i -le $maxPreview; $i++) {
    Log ("    {0,3}: {1}" -f ($i + 1), $postLines[$i])
}

# STEP 11: build gatekeeper
Log "STEP 11: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

Log "=== patch $version DONE ==="
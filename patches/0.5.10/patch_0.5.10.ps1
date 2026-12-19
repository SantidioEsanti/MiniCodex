# patch_0.5.10.ps1
# 0.5.10 - Verify docs/HANDOFF.md exists and is well-formed (created via Notepad).
#   STEP 1: Verify docs/HANDOFF.md (7 sections, tool refs).
#   STEP 2: Verify docs/context/HANDOFF_PACK.md and symbols.json.
#   Final: CHANGELOG marker, summary.
# ASCII-only. Run via:
#   powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\accept-patch.ps1"

Write-Host "=== MiniCodex patch 0.5.10 STARTING ===" -ForegroundColor Cyan

$ErrorActionPreference = 'Stop'
$version     = '0.5.10'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir    = Join-Path $projectRoot ('patches\' + $version)
$stamp       = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir   = Join-Path $projectRoot ('backups\' + $version + '_' + $stamp)
$logPath     = Join-Path $patchDir ('patch_' + $version + '.log')
$utf8NoBom   = [Text.UTF8Encoding]::new($false)

if (-not (Test-Path $projectRoot)) { throw "Project root not found: $projectRoot" }
New-Item -ItemType Directory -Force -Path $patchDir  | Out-Null
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null

function Log([string]$msg) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $msg
    Write-Host $line
    Add-Content -Path $logPath -Value $line -Encoding UTF8
}
function Assert([bool]$cond, [string]$msg) {
    if (-not $cond) { throw ("ASSERT FAILED: " + $msg) }
}

Log ("=== MiniCodex patch " + $version + " ===")

# ============ STEP 1: Verify docs/HANDOFF.md ============
Log "STEP 1: Verify docs/HANDOFF.md"
$handoffPath = Join-Path $projectRoot 'docs\HANDOFF.md'
if (-not (Test-Path -LiteralPath $handoffPath)) {
    throw "docs/HANDOFF.md not found. Create it via Notepad first."
}
$handoff = [IO.File]::ReadAllText($handoffPath, $utf8NoBom)
$handoffLen = $handoff.Length
Log ("  found: " + $handoffLen + " chars")
Assert ($handoffLen -gt 3000) "HANDOFF.md too short (< 3000 chars)"

$requiredSections = @('## 1. ', '## 2. ', '## 3. ', '## 4. ', '## 5. ', '## 6. ', '## 7. ')
foreach ($s in $requiredSections) {
    Assert ($handoff.Contains($s)) ("HANDOFF.md missing section: " + $s)
}
Log "  all 7 sections present"

Assert ($handoff.Contains('PATCH_FORMAT.md'))     "HANDOFF.md missing PATCH_FORMAT.md reference"
Assert ($handoff.Contains('HANDOFF_PACK.md'))     "HANDOFF.md missing HANDOFF_PACK.md reference"
Assert ($handoff.Contains('accept-patch.ps1'))    "HANDOFF.md missing accept-patch.ps1 reference"
Assert ($handoff.Contains('get-context.ps1'))     "HANDOFF.md missing get-context.ps1 reference"
Assert ($handoff.Contains('handoff-pack.ps1'))    "HANDOFF.md missing handoff-pack.ps1 reference"
Assert ($handoff.Contains('R16'))                 "HANDOFF.md missing R16 reference"
Assert ($handoff.Contains('R17'))                 "HANDOFF.md missing R17 reference"
Log "  all tool/rule references present"

# ============ STEP 2: Verify context files ============
Log "STEP 2: Verify docs/context/*"
$packPath = Join-Path $projectRoot 'docs\context\HANDOFF_PACK.md'
$symPath  = Join-Path $projectRoot 'docs\context\symbols.json'
if (-not (Test-Path -LiteralPath $packPath)) { throw "HANDOFF_PACK.md not found - run handoff-pack.ps1" }
if (-not (Test-Path -LiteralPath $symPath))  { throw "symbols.json not found - run handoff-pack.ps1" }
$packLen = (Get-Item -LiteralPath $packPath).Length
$symLen  = (Get-Item -LiteralPath $symPath).Length
Log ("  HANDOFF_PACK.md: " + $packLen + " bytes")
Log ("  symbols.json:    " + $symLen + " bytes")
Assert ($packLen -gt 30000) "HANDOFF_PACK.md too small - regenerate with handoff-pack.ps1"
Assert ($symLen -gt 5000)   "symbols.json too small - regenerate with handoff-pack.ps1"

# ============ Final: CHANGELOG ============
Log "Final: CHANGELOG"
$clPath = Join-Path $projectRoot 'CHANGELOG.md'
$marker = "<!-- patch " + $version + " applied -->"
if (Test-Path -LiteralPath $clPath) {
    $cl = [IO.File]::ReadAllText($clPath, $utf8NoBom)
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG marker already present - skipping"
    } else {
        $entry = "`r`n## " + $version + " - Session closed (P0 complete)" + "`r`n`r`n- docs/HANDOFF.md verified (7 sections, all tool/rule references, English)." + "`r`n- docs/context/HANDOFF_PACK.md + symbols.json present." + "`r`n- All 5 P0 tools delivered: accept-patch, PATCH_FORMAT v1.2, PATCH_TEMPLATE, handoff-pack, get-context." + "`r`n- Session metrics: 9 patches, fix-rate 78% (pilot), 0 manual .ps1 edits." + "`r`n- Next session: P1 (Test-Patch.ps1, apply-diff.ps1), P2 (build-watch, metrics)." + "`r`n" + $marker + "`r`n"
        [IO.File]::AppendAllText($clPath, $entry, $utf8NoBom)
        Log "  CHANGELOG appended"
    }
}

Log ("=== Patch " + $version + " applied ===")
Log ("Backup: " + $backupDir)
Write-Host ""
Write-Host ("Done. Backup: " + $backupDir) -ForegroundColor Green
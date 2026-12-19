# patch_0.8.13b-gc-collect-close-as-not-repro.ps1 - Close GC.Collect (not repro); open 0.8.13 slowdown investigation
Write-Host "=== MiniCodex patch 0.8.13b-gc-collect-close-as-not-repro STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.13b-gc-collect-close-as-not-repro'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$target        = Join-Path $projectRoot 'docs\PERF_BASELINE.md'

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
Log "STEP 1: backup PERF_BASELINE.md"
$bkPath = Join-Path $backupDir "PERF_BASELINE.md.bak_$version"
Copy-Item -LiteralPath $target -Destination $bkPath -Force
Log "  backed up -> $bkPath"

# STEP 2: Pre-flight (R21, A1, A9)
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)
$sha = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
Log "  SHA256 prefix: $($sha.Substring(0,16))"

$nl = "`r`n"
if ($content.Contains("`n") -and -not $content.Contains("`r`n")) { $nl = "`n" }
Log "  line-ending: $(if ($nl -eq "`r`n") { 'CRLF' } else { 'LF' })"

$gcRow = '| GC.Collect per GenerateAll | PreviewGenerator.cs:132 | 3 parallel GC.Collect in finally block may contend. Not yet measured if actually bottleneck at semaphore=3. | Low (potential) |'
$cntGc = [regex]::Matches($content, [regex]::Escape($gcRow)).Count
Log "  gate1: GC.Collect row count = $cntGc (must be 1)"
Assert ($cntGc -eq 1) "GC.Collect row count=$cntGc - already closed or anchor changed"

$bmpRow = '| 400MB BitmapCache insufficient | BitmapCache.cs | 1000 cards = 2.36GB bitmaps, 400MB covers only 17%. Cache useful for hover, not for reload (0.8.7a handles reload better). | Low (kept for future) |'
$cntBmp = [regex]::Matches($content, [regex]::Escape($bmpRow)).Count
Log "  gate2: BitmapCache row count = $cntBmp (must be 1)"
Assert ($cntBmp -eq 1) "BitmapCache row count=$cntBmp - anchor changed"

$p3Line = '**P3 (Minor)**: 1/5 done (hover throttle). 4 items deferred to next session.'
$cntP3 = [regex]::Matches($content, [regex]::Escape($p3Line)).Count
Log "  gate3: P3 summary row count = $cntP3 (must be 1)"
Assert ($cntP3 -eq 1) "P3 summary row count=$cntP3 - anchor changed"

$cntOpen = [regex]::Matches($content, [regex]::Escape('### 6.1. New investigations')).Count
Log "  gate4: 6.1 section count = $cntOpen (must be 0)"
Assert ($cntOpen -eq 0) "6.1 section already present - patch may already be applied"

# STEP 3: close GC.Collect row in section 6
Log "STEP 3: close GC.Collect row"
$gcRowNew = '| ~~GC.Collect per GenerateAll~~ | ~~PreviewGenerator.cs:132~~ | **CLOSED 0.8.13b (not reproducible)**: 3/3 samples < 0.2ms; code already GCCollectionMode.Optimized + blocking:false; gc2_delta=0 during 4.8s SlowFrame (see slow-frame log 13:20:19). Instrumentation [PERF] GC.Collect kept (0.025% storm overhead, diagnostic value). | None |'
$content = Replace-Exact -Content $content -Old $gcRow -New $gcRowNew -ExpectedCount 1
Log "  replaced [GC.Collect row]"

# STEP 4: append subsection 6.1 after BitmapCache row
Log "STEP 4: append subsection 6.1 (new investigations)"
$sub61 = @'
### 6.1. New investigations (2026-12-07)

| Issue | Evidence | Status |
|---|---|---|
| PreviewStorm 0.8.13 cold 1281 slow | 8.5-11 min cold vs ~4.4 min extrapolated baseline (0.8.5 at 1000). SlowFrame count 125 vs 19, p95 2590ms vs 831ms. Post-0.8.9 code path unchanged: 0.8.10-0.8.12 docs-only; 0.8.13a +0.1ms/model = 0.025% storm. | Open. Needs A/B against 0.8.9 to isolate environmental vs real regression. Investigate separately. |
'@
$bmpRowNew = $bmpRow + $nl + $nl + ($sub61 -replace "`r`n", $nl -replace "`n", $nl)
$bmpRowNew = $bmpRow + $nl + $nl + $sub61.Replace("`r`n","`n").Replace("`n",$nl)
$content = Replace-Exact -Content $content -Old $bmpRow -New $bmpRowNew -ExpectedCount 1
Log "  inserted [subsection 6.1]"

# STEP 5: update P3 summary in section 7
Log "STEP 5: update P3 summary"
$p3New = '**P3 (Minor)**: 2/5 closed (hover throttle 0.8.4b; dynamic semaphore 0.8.10). GC.Collect closed 0.8.13b as not-reproducible. Remaining 3 items: off-screen rubber-band, Hy3D memory, BitmapCache 400MB. New 0.8.13 PreviewStorm slowdown under investigation (see 6.1).'
$content = Replace-Exact -Content $content -Old $p3Line -New $p3New -ExpectedCount 1
Log "  replaced [P3 summary]"

[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

# STEP 6: build gatekeeper (R19, R22, Debug; docs-only sanity)
Log "STEP 6: build gatekeeper (App.csproj, Debug; unchanged code, sanity)"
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

# STEP 7: CHANGELOG (R10)
Log "STEP 7: CHANGELOG prepend entry + marker"
$marker = '<!-- patch 0.8.13b-gc-collect-close-as-not-repro applied -->'
$entry = @'
## 0.8.13b - GC.Collect closed (not reproducible); open 0.8.13 slowdown investigation

- PERF_BASELINE section 6: GC.Collect row marked CLOSED (measured 3/3 < 0.2ms; already Optimized + non-blocking; gc2_delta=0 during 4.8s SlowFrame).
- Instrumentation [PERF] GC.Collect kept (0.025% storm overhead).
- New section 6.1: PreviewStorm 0.8.13 cold-1281 slowdown (8.5-11 min vs ~4.4 min extrapolated) opened for A/B investigation.
- Section 7 summary updated: P3 status 2/5 closed + GC.Collect close-as-not-repro.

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
} else {
    Log "  WARN: CHANGELOG.md not found - skipping"
}

Log ""
Log "=== patch $version DONE ==="
Write-Host ""
Write-Host "No smoke required (docs-only). Build in STEP 6 is sanity."
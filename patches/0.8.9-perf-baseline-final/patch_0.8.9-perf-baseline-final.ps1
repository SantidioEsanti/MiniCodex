# patch_0.8.9-perf-baseline-final.ps1 - Docs: final PERF_BASELINE.md with before/after comparison and P3 backlog

$version = '0.8.9-perf-baseline-final'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.8.9-perf-baseline-final STARTING ==="
$ErrorActionPreference = 'Stop'

function Log {
    param([string]$msg)
    $line = '[' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '] ' + $msg
    Write-Host $line
    [System.IO.File]::AppendAllText($logPath, $line + [Environment]::NewLine, [System.Text.Encoding]::UTF8)
}

function Assert {
    param([bool]$cond, [string]$msg)
    if (-not $cond) { throw ("ASSERT FAILED: " + $msg) }
}

if (-not (Test-Path -LiteralPath $patchDir)) { New-Item -ItemType Directory -Force -Path $patchDir | Out-Null }
if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Force -Path $backupDir | Out-Null }
Set-Location -LiteralPath $projectRoot

$baselinePath = Join-Path $projectRoot 'docs\PERF_BASELINE.md'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log ("projectRoot=" + $projectRoot + " version=" + $version)
Log ("backupDir=" + $backupDir)

Log "STEP 1: backup"
Assert (Test-Path -LiteralPath $baselinePath) ("missing " + $baselinePath)
Copy-Item -LiteralPath $baselinePath -Destination (Join-Path $backupDir 'PERF_BASELINE.md') -Force
Log "  backup PERF_BASELINE.md"
if (Test-Path -LiteralPath $changelogPath) {
    Copy-Item -LiteralPath $changelogPath -Destination (Join-Path $backupDir 'CHANGELOG.md') -Force
    Log "  backup CHANGELOG.md"
}

Log "STEP 2: verify current content matches expected (R21 safety)"
$current = [System.IO.File]::ReadAllText($baselinePath)
Assert ($current.Contains("## 1. Dataset")) "expected '## 1. Dataset' in PERF_BASELINE.md"
Assert ($current.Contains("## 6. Next steps")) "expected '## 6. Next steps' in PERF_BASELINE.md"
Assert ($current.Contains("Scale1000 | 1000 | 117833 | 41 | 117874")) "expected Scale1000 row with 117833 scanner"
Log "  content verified (matches 0.8.1-baseline.1 layout)"

Log "STEP 3: overwrite PERF_BASELINE.md with final version"
$content = @'
# PERF BASELINE - MiniCodex

Date: 2026-12-05 (final: before/after comparison from full optimization session)
Version: 0.2.0
Instrumentation patches: 0.8.1a, 0.8.1b, 0.8.1c, 0.8.1.1, 0.8.1.2, 0.8.2a, 0.8.2b, 0.8.3, 0.8.4a, 0.8.5, 0.8.6, 0.8.7a, 0.8.7b, 0.8.8a, 0.8.8b, 0.8.8b.1, 0.8.8b.2, 0.8.8b.3, 0.8.8b.4, 0.8.4b

## 1. Dataset

| Dataset | Path | Files | Notes |
|---|---|---|---|
| Heroforge | G:\Test_STL\Heroforge | ~180 | 3-7 MB, normal |
| Scale500 | G:\Test_STL\Scale500 | 500 | copies of Heroforge, unique path |
| Scale1000 | G:\Test_STL\Scale1000 | 1000 | copies of Heroforge, unique path |
| Hy3D | G:\Test_STL\Hy3D | ~100 | 74-75 MB per file, heavy |
| Total | G:\Test_STL | 1783 | 14.13 GB |

Error path: 2 zero-byte files (Modern tifling_01-1.stl, SisterRepentia_29-1.stl). Assimp returns null; counted as scan errors, not a regression.

## 2. Known facts (verified via get-context, pre-baseline)

| Fact | Source | Implication |
|---|---|---|
| Scanner dedup: path + size + mtime | ScannerService.ScanAsync:104-105 | Scale500/1000 with unique paths => all INSERTed on cold scan |
| file_hash column exists but unused for skip | ModelFileRepository.UpsertAsync:50-64 | Column written, not read |
| Preview concurrency = 3 (hardcoded, 0.8.5) | LibraryViewModel.cs _previewSemaphore = (3,3) | 3 parallel decode; fixed constant (not adaptive to CPU) |
| MaxFileSizeBytes = 2 GB | ScannerService.cs:17 | Hy3D 74 MB passes filter |
| ReloadModelsCore: diff-based reuse (0.8.7a) | LibraryViewModel.cs | Reuses ModelCardViewModel by Id; bitmaps preserved |
| BitmapCache: 400MB LRU (0.8.6) | BitmapCache.cs | Bitmap cache; insufficient for 1000 cards (2.36GB needed) |

## 3. Measurement protocol

### 3.1 Cold start (empty DB -> library visible)
1. Backup and delete data/library.db
2. dotnet run --project src\MiniCodex.App\MiniCodex.App.csproj
3. Click Scan folder -> select dataset
4. Wait for scan complete + previews complete
5. Record: [PERF] OnLoaded, LoadAsync total, ReloadModelsCore cards_built, PreviewStorm all_done

### 3.2 Search latency
1. With library loaded, type "a", "ab", "abc", "abcd" (1 sec between keystrokes)
2. For each keystroke record: [PERF] Search total=Xms

### 3.3 Scan throughput (cold, empty DB)
Per dataset: cold scan, wait complete, record [PERF] Scan total=Xms scanner=Yms reload=Zms

### 3.4 Frame time (LayoutUpdated intervals)
1. With library loaded, observe UI normally (scroll, hover) for ~10-20 sec
2. Navigate away or close app (triggers OnDetachedFromVisualTree)
3. Record: LayoutSummary, SlowFrameSummary, IdleGaps

## 4. Baseline results (before optimization, patches 0.8.1.1 - 0.8.4a)

### 4.1 Cold start (empty DB)

**Scale500 (500 files)**: Scan=57537ms, scanner=57509ms, PreviewStorm=268469ms (4.5 min), LoadAsync=100ms
**Scale1000 (1000 files)**: Scan=117874ms (2 min), scanner=117833ms, PreviewStorm=531330ms (8.8 min), LoadAsync=92ms

### 4.2 Search latency
TBD (not measured in baseline session; search performance addressed indirectly via 0.8.7a card reuse)

### 4.3 Scan throughput
| Dataset | Files | scanner (ms) | reload (ms) | total (ms) |
|---|---|---|---|---|
| Scale500 | 500 | 57509 | 28 | 57537 |
| Scale1000 | 1000 | 117833 | 41 | 117874 |

### 4.4 Frame time (WARM DB, 0.8.1.1 baseline before fixes)

**266 cards**: SlowFrame count=7, p50=1414ms, p95=4622ms, max=4622ms
**266 cards (worst pre-fix)**: max=8801ms, count=6 (UI thread blocked by Bitmap decode)
**1000 cards (0.8.4a)**: SlowFrame count=555, p50=563ms, p95=831ms, max=3998ms

### 4.5 Preview concurrency (baseline)
Hardcoded (1,1) - sequential. CPU 31% on i5-2500K during preview storm (2/3 cores idle).

## 5. Results after optimization (patches 0.8.5 and later)

### 5.1 Cold scan + preview storm (1000 cards)

| Metric | Baseline (0.8.4a) | After (0.8.5+) | Improvement |
|---|---|---|---|
| Scan total | 117874ms | 112653ms | ~same (scanner unchanged) |
| Cold PreviewStorm | 531330ms (8.8 min) | **203880ms (3.4 min)** | **2.6x** |
| Cold SlowFrame max | 3998ms | **1727ms** | 2.3x |
| Cold SlowFrame count | 555 | **19** | **29x** |
| CPU during storm | 31% | **82-100%** | (semaphore=3 win) |
| Memory peak (Task Manager) | ~658MB | **326-400MB** | better |

### 5.2 Warm reload (1000 cards, Settings->Library)

| Metric | Baseline (0.8.5) | After (0.8.7a) | Improvement |
|---|---|---|---|
| PreviewStorm since_reload | 2235-4850ms | **6-38ms** | **>100x** |
| ReloadModelsCore | 10-30ms | 6-39ms | (DB fetch + layout) |
| Cards kept | 0 (all recreated) | **1000 (kept=1000 load=0)** | 100% hit |
| SlowFrame max | ~2281ms | **<500ms** | >4x |

### 5.3 Memory (managed, after optimization)

| Scenario | Before | After |
|---|---|---|
| 1000 cards loaded (managed heap) | ~660MB | **22MB** |
| Peak during cold storm | ~658MB | 326-400MB |
| Warm reload peak | (same) | (same) |

Virtualization (0.8.3) + card reuse (0.8.7a) reduce managed memory by ~30x for the card list itself.

### 5.4 Interaction responsiveness

| Interaction | Before | After |
|---|---|---|
| Settings -> Library (1000 cards) | 2.5-5s | **6ms** |
| Hover rotation | 144 calls/sec | **20 calls/sec (0.8.4b)** |
| Scan UI freeze on confirm | yes (2-9 min) | **no (0.8.7b)** |
| Top bar clipping on resize | yes | **no (WrapPanel, 0.8.8b.4)** |

## 6. Remaining known issues (P3, deferred to next session)

| Issue | File | Why deferred | Impact |
|---|---|---|---|
| Dynamic preview semaphore | LibraryViewModel.cs:56 | Fixed (3,3) doesn't adapt to CPU count or RAM. On 32-core Threadripper: wastes cores. On 2-core laptop: possible OOM. | Medium (affects power users) |
| GC.Collect per GenerateAll | PreviewGenerator.cs:132 | 3 parallel GC.Collect in finally block may contend. Not yet measured if actually bottleneck at semaphore=3. | Low (potential) |
| Off-screen rubber-band | LibraryView.axaml.cs UpdateRubberSelection | With virtualization, only visible cards selected. Finder-style behavior accepted. | Low (UX known behavior) |
| Hy3D memory pressure | (Assimp/Skia) | 1.5M polygon models use ~2GB per decode at 3 parallel. Possible OOM on low-RAM systems. | Low (edge case) |
| 400MB BitmapCache insufficient | BitmapCache.cs | 1000 cards = 2.36GB bitmaps, 400MB covers only 17%. Cache useful for hover, not for reload (0.8.7a handles reload better). | Low (kept for future) |

## 7. Summary

**P1 (UI Performance)**: CLOSED. Warm reload 4.8s to 6ms (800x). Cold storm 8.8min to 3.4min (2.6x). UI thread no longer blocked.
**P2 (Scan/UI bugs)**: CLOSED. Scan UI freeze fixed. Scan warning always shown. TopBar responsive.
**P3 (Minor)**: 1/5 done (hover throttle). 4 items deferred to next session.

All measurements from i5-2500K (4 cores), 19.7 GB RAM, Windows 11.

End of document.
'@

[System.IO.File]::WriteAllText($baselinePath, $content, [System.Text.UTF8Encoding]::new($false))
Log ("  overwritten " + $baselinePath + " (" + $content.Length + " chars)")

Log "STEP 4: build gatekeeper (App.csproj R22 - unchanged code)"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1 | Out-String
Log $buildOut
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 5: CHANGELOG prepend entry and marker"
if (Test-Path -LiteralPath $changelogPath) {
    $changelog = [System.IO.File]::ReadAllText($changelogPath)
    $marker = "<!-- patch 0.8.9-perf-baseline-final applied -->"
    if (-not $changelog.Contains($marker)) {
        $date = Get-Date -Format 'yyyy-MM-dd'
        $entry = "## [$version] - $date`r`n`r`n### Updated`r`n- docs/PERF_BASELINE.md final: added Section 5 (results after optimization, before/after comparison) and Section 6 (P3 backlog). P1 and P2 marked CLOSED. Numbers: warm reload 4.8s to 6ms, cold storm 8.8min to 3.4min, managed memory 660MB to 22MB.`r`n`r`n$marker`r`n`r`n"
        $bytes = [System.IO.File]::ReadAllBytes($changelogPath)
        $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
        $enc = [System.Text.UTF8Encoding]::new($hasBom)
        [System.IO.File]::WriteAllText($changelogPath, ($entry + $changelog), $enc)
        Log "  prepend entry + marker"
    }
}

Log ""
Log "=== patch 0.8.9-perf-baseline-final DONE ==="
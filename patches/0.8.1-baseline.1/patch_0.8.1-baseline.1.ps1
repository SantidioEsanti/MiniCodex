# patch_0.8.1-baseline.1.ps1 - Docs: fill PERF_BASELINE.md with real numbers from 0.8.1.1-0.8.4a session

$version = '0.8.1-baseline.1'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.8.1-baseline.1 STARTING ==="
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

function Replace-Exact {
    param([string]$path, [string]$old, [string]$new, [string]$label)
    if (-not (Test-Path -LiteralPath $path)) { throw ("file missing: " + $path) }
    $bytes = [System.IO.File]::ReadAllBytes($path)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $content = [System.IO.File]::ReadAllText($path)
    $isCrlf = $content.Contains("`r`n")
    $contentNorm = $content -replace "`r`n", "`n"
    $oldNorm = $old -replace "`r`n", "`n"
    $newNorm = $new -replace "`r`n", "`n"
    $cnt = [regex]::Matches($contentNorm, [regex]::Escape($oldNorm)).Count
    Assert ($cnt -eq 1) ("Replace-Exact [" + $label + "]: expected 1, found " + $cnt)
    $newContentNorm = $contentNorm.Replace($oldNorm, $newNorm)
    $newContent = $newContentNorm
    if ($isCrlf) { $newContent = $newContent -replace "`n", "`r`n" }
    $enc = [System.Text.UTF8Encoding]::new($hasBom)
    [System.IO.File]::WriteAllText($path, $newContent, $enc)
    Log ("  replaced [" + $label + "]")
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
} else {
    Log "  CHANGELOG.md not found; skip backup"
}

Log "STEP 2: overwrite docs/PERF_BASELINE.md with real numbers"
$content = @'
# PERF BASELINE - MiniCodex

Date: 2026-12-04 (updated with real numbers from 0.8.1.1 - 0.8.4a session)
Version: 0.2.0
Instrumentation patches: 0.8.1a (VM), 0.8.1b (View), 0.8.1c (doc), 0.8.1.1 (slow frames), 0.8.1.2 (idle gaps), 0.8.2a (bitmap offload), 0.8.2b (raise batch), 0.8.3 (virtualize), 0.8.4a (previews count)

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
| Preview concurrency = 1 (hardcoded) | LibraryViewModel.cs:55 _previewSemaphore = (1,1) | Sequential preview decode; N Task.Run queued, 1 decode at a time |
| MaxFileSizeBytes = 2 GB | ScannerService.cs:17 | Hy3D 74 MB passes filter |
| Scanner emits per-file Log.Info | ScannerService.ScanAsync:99 | 1000+ log lines on scan 1000; adds per-file IO |
| ReloadModelsCore: full rebuild | LibraryViewModel.cs:770 Cards.Clear() | Hypothesis #1 confirmed by code read |
| Cards preview: Task.Run per card + Dispatcher.UIThread.Post | LibraryViewModel.cs:787-807 | UI thread receives 1 Post per card on reload |
| Previews progress via UIThread.Post | LibraryViewModel.cs:801-805 | PreviewsDone++ on UI thread; transition when PreviewsDone == PreviewsTotal |

## 3. Measurement protocol

### 3.1 Cold start (empty DB -> library visible)

1. Backup and delete data/library.db
2. dotnet run --project src\MiniCodex.App\MiniCodex.App.csproj
3. Click Scan folder -> select dataset
4. Wait for scan complete + previews complete
5. Record from log:
   - [PERF] OnLoaded vm.LoadAsync=Xms
   - [PERF] LoadAsync total=Xms mem_before=YMB mem_after=ZMB mem_delta=DMB cards=N
   - [PERF] ReloadModelsCore cards_built=Xms cards=N
   - [PERF] PreviewStorm all_done count=N since_reload=Xms

### 3.2 Search latency

1. With library loaded, type "a", "ab", "abc", "abcd" (1 sec between keystrokes)
2. For each keystroke record: [PERF] Search total=Xms query_len=N cancelled=bool cards=N

### 3.3 Scan throughput (cold, empty DB)

Per dataset:
1. Backup and delete data/library.db
2. Run app, scan selected folder, wait complete
3. Record: [PERF] Scan total=Xms scanner=Yms reload=Zms mem_delta=DMB cards=N

### 3.4 Frame time (LayoutUpdated intervals)

1. With library loaded, observe UI normally (scroll, hover) for ~10-20 sec
2. Navigate away or close app to trigger OnDetachedFromVisualTree
3. Record: [PERF] LayoutSummary count=N p50=Xms p95=Yms max=Zms avg=Ams
4. Record: [PERF] SlowFrameSummary count=N p50=Xms p95=Yms max=Zms
5. Record: [PERF] IdleGaps count=N max=Xms total=Yms

## 4. Results

### 4.1 Cold start (empty DB)

**Dataset: Scale500 (500 files)**

| Metric | Value | Notes |
|---|---|---|
| Scan total | 57537ms | 117.9s for 1000 |
| scanner | 57509ms | |
| reload | 28ms | |
| PreviewStorm since_reload | 268469ms | 4.5 min |
| LoadAsync total | 100ms | |
| cards | 500 | |

**Dataset: Scale1000 (1000 files)**

| Metric | Value | Notes |
|---|---|---|
| Scan total | 117874ms | 2 min |
| scanner | 117833ms | |
| reload | 41ms | |
| PreviewStorm since_reload | 531330ms | 8.8 min |
| LoadAsync total | 92ms | |
| cards | 1000 | |

### 4.2 Search latency

TBD (not measured in this session)

### 4.3 Scan throughput (cold, empty DB)

| Dataset | Files | scanner (ms) | reload (ms) | total (ms) | mem_delta (MB) | cards |
|---|---|---|---|---|---|---|
| Heroforge | ~180 | ~? | ~? | ~? | ~? | ~? |
| Scale500 | 500 | 57509 | 28 | 57537 | 0 | 500 |
| Scale1000 | 1000 | 117833 | 41 | 117874 | -3 | 1000 |

### 4.4 Frame time (LayoutUpdated intervals) - WARM DB

**266 cards (0.8.3 virtualized, 0.8.4a fixed)**

| Run | OnLoaded (ms) | count | p50 (ms) | p95 (ms) | max (ms) | avg (ms) |
|---|---|---|---|---|---|---|
| 1 | 172 | 957 | 7 | 15 | 5521 | 19 |
| 2 | 143 | 533 | 7 | 8 | 1213 | 16 |
| 3 | 157 | 395 | 6 | 8 | 1205 | 14 |
| 4 | 133 | 544 | 7 | 9 | 1826 | 14 |
| 5 | 170 | 906 | 7 | 16 | 1290 | 11 |
| 6 | 152 | 125 | 6 | 7 | 700 | 14 |
| 7 | 124 | 731 | 7 | 11 | 1715 | 13 |

**500 cards (0.8.3 virtualized, 0.8.4a fixed)**

| Metric | Value |
|---|---|
| OnLoaded (warm) | 70ms |
| PreviewStorm since_reload | 3.0-3.8s |
| SlowFrame max | 4695ms (rare, overlap suspected) |
| Memory managed peak | ~40-47MB |

**1000 cards (0.8.3 virtualized, 0.8.4a fixed)**

| Metric | Value |
|---|---|
| OnLoaded (warm) | 69-82ms |
| PreviewStorm since_reload | 13.5-14.1s |
| SlowFrame max | 1176-1489ms |
| SlowFrame count | 555 (during cold preview storm) |
| Memory managed peak | ~22MB |
| Process memory (Task Manager) | ~658MB |

### 4.5 Preview concurrency

Verified by code read (LibraryViewModel.cs:55): _previewSemaphore = SemaphoreSlim(1,1). Sequential decode by design. Interlocked counter instrumentation omitted from 0.8.1a for this reason.

## 5. Caveats

- PreviewStorm log may fire early or be skipped if reloads overlap (rapid typing). Do not fix here; baseline only.
- Scanner emits per-file Log.Info (ScannerService:99). Adds IO proportional to file count; kept as-is, potential fix candidate.
- Frame time via LayoutUpdated measures inter-event interval, not actual render time. p95/max are more meaningful than avg.
- LayoutUpdated may fire even when nothing visually changes (harmless; count signals activity).
- Cold scan of Scale500/1000 uses unique paths (not hash-deduped). Database insert path is identical to Heroforge files, so per-file work is comparable.
- Section 4.4 was measured with WARM DB. Cold start, search are TBD.
- Warm reload cost scales linearly: 500 cards = 3.5s, 1000 cards = 14s. This is due to full Cards.Clear() and re-decode of all PNGs.

## 6. Next steps (post-baseline, in order)

- 0.8.5-parallel-previews: increase _previewSemaphore from (1,1) to (3,3) -> expected cold preview storm 8.8min -> 2.5min.
- 0.8.6-bitmap-cache: add LRU cache (400MB) for Bitmap objects -> expected warm reload 14s -> 3-4s.
- 0.8.7-scan-warning-fix: fix UI freeze on ConfirmScanAsync.
- 0.8.8-counter-scaling: fix UI scaling in small windows.
- 0.8.4b-hover-throttle: throttle OnPointerMoved RotateTo.

End of document.
'@

[System.IO.File]::WriteAllText($baselinePath, $content, [System.Text.UTF8Encoding]::new($false))
Log ("  overwritten " + $baselinePath + " (" + $content.Length + " chars)")

Log "STEP 3: build gatekeeper (App.csproj R22)"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1 | Out-String
Log $buildOut
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 4: CHANGELOG prepend entry and marker"
if (Test-Path -LiteralPath $changelogPath) {
    $changelog = [System.IO.File]::ReadAllText($changelogPath)
    $marker = "<!-- patch 0.8.1-baseline.1 applied -->"
    if ($changelog.Contains($marker)) {
        Log "  marker already present; skip"
    } else {
        $date = Get-Date -Format 'yyyy-MM-dd'
        $entry = "## [$version] - $date`r`n`r`n### Updated`r`n- docs/PERF_BASELINE.md filled with real numbers from 0.8.1.1-0.8.4a session: scan throughput for 500/1000, frame times, memory, preview storm duration. Search latency marked as TBD.`r`n`r`n$marker`r`n`r`n"
        $bytes = [System.IO.File]::ReadAllBytes($changelogPath)
        $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
        $enc = [System.Text.UTF8Encoding]::new($hasBom)
        [System.IO.File]::WriteAllText($changelogPath, ($entry + $changelog), $enc)
        Log "  prepend entry + marker"
    }
} else {
    Log "  CHANGELOG.md not found; skip"
}

Log ""
Log "=== patch 0.8.1-baseline.1 DONE ==="
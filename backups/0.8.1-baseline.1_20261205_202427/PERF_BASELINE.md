# PERF BASELINE - MiniCodex

Date: 2026-12-03 (initial, from 0.8.1a/b smoke session)
Version: 0.2.0
Instrumentation patches: 0.8.1a (VM), 0.8.1b (View), 0.8.1c (this doc)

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

### 3.1 Cold start (empty DB -> library visible) [TBD]

1. Backup and delete data/library.db
2. dotnet run --project src\MiniCodex.App\MiniCodex.App.csproj
3. Click Scan folder -> select G:\Test_STL\Heroforge
4. Wait for scan complete + previews complete
5. Record from log:
   - [PERF] OnLoaded vm.LoadAsync=Xms
   - [PERF] LoadAsync total=Xms mem_before=YMB mem_after=ZMB mem_delta=DMB cards=N
   - [PERF] ReloadModelsCore cards_built=Xms cards=N
   - [PERF] PreviewStorm all_done count=N since_reload=Xms

### 3.2 Search latency [TBD]

1. With library loaded, type "a", "ab", "abc", "abcd" (1 sec between keystrokes)
2. For each keystroke record: [PERF] Search total=Xms query_len=N cancelled=bool cards=N

### 3.3 Scan throughput (cold, empty DB) [TBD]

Per dataset:
1. Backup and delete data/library.db
2. Run app, scan selected folder, wait complete
3. Record: [PERF] Scan total=Xms scanner=Yms reload=Zms mem_delta=DMB cards=N

### 3.4 Frame time (LayoutUpdated intervals)

1. With library loaded (266 cards from existing Heroforge DB), observe UI normally (scroll, hover) for ~10-20 sec
2. Navigate away or close app to trigger OnDetachedFromVisualTree
3. Record: [PERF] LayoutSummary count=N p50=Xms p95=Yms max=Zms avg=Ams

## 4. Results

### 4.1 Cold start (empty DB) [TBD]

| Metric | Value | Notes |
|---|---|---|
| OnLoaded vm.LoadAsync | TBD | ms |
| LoadAsync total | TBD | ms |
| ReloadModelsCore cards_built | TBD | ms |
| PreviewStorm since_reload | TBD | ms |
| mem_before | TBD | MB |
| mem_after | TBD | MB |
| mem_delta | TBD | MB |
| cards | TBD | count |

### 4.2 Search latency [TBD]

| Query | total (ms) | query_len | cancelled | cards |
|---|---|---|---|---|
| a | TBD | 1 | TBD | TBD |
| ab | TBD | 2 | TBD | TBD |
| abc | TBD | 3 | TBD | TBD |
| abcd | TBD | 4 | TBD | TBD |

### 4.3 Scan throughput (cold, empty DB) [TBD]

| Dataset | Files | scanner (ms) | reload (ms) | total (ms) | mem_delta (MB) | cards |
|---|---|---|---|---|---|---|
| Heroforge (~180) | TBD | TBD | TBD | TBD | TBD | TBD |
| Scale500 | TBD | TBD | TBD | TBD | TBD | TBD |
| Scale1000 | TBD | TBD | TBD | TBD | TBD | TBD |

### 4.4 Frame time (LayoutUpdated intervals) - WARM DB, 266 cards

Measured 2026-12-03, patch 0.8.1b, 7 runs (windows of observation within each app session).

| Run | OnLoaded (ms) | count | p50 (ms) | p95 (ms) | max (ms) | avg (ms) |
|---|---|---|---|---|---|---|
| 1 | 172 | 957 | 7 | 15 | 5521 | 19 |
| 2 | 143 | 533 | 7 | 8 | 1213 | 16 |
| 3 | 157 | 395 | 6 | 8 | 1205 | 14 |
| 4 | 133 | 544 | 7 | 9 | 1826 | 14 |
| 5 | 170 | 906 | 7 | 16 | 1290 | 11 |
| 6 | 152 | 125 | 6 | 7 | 700 | 14 |
| 7 | 124 | 731 | 7 | 11 | 1715 | 13 |

Preliminary analysis (baseline, not a fix):

- OnLoaded (existing DB, 266 cards): 124-172 ms. Fast; cards rendered well under 200 ms.
- p50 (6-7 ms) and p95 (7-16 ms): within 60 fps budget (16.7 ms). Typical scrolling is smooth.
- max (700-5521 ms): THE primary problem. Rare long freezes dominate perceived lag.
- avg (11-19 ms): borderline in budget, driven up by the tail.

Interpretation: not a "typical frame is slow" problem, but "rare multi-second freezes" problem. Candidates for 0.8.2 investigation (no fix applied yet):

- PreviewStorm UI-thread contention: Bitmap(stream) decode + Dispatcher.UIThread.Post queue backlog from 266 cards on reload.
- GC Gen2 pause during preview storm.
- First-open AssetLoader / FileAccess latency on a single card dominating one frame.

### 4.5 Preview concurrency [INFO]

Verified by code read (LibraryViewModel.cs:55): _previewSemaphore = SemaphoreSlim(1,1). Sequential decode by design. Interlocked counter instrumentation omitted from 0.8.1a for this reason.

## 5. Caveats

- PreviewStorm log may fire early or be skipped if reloads overlap (rapid typing). Do not fix here; baseline only.
- Scanner emits per-file Log.Info (ScannerService:99). Adds IO proportional to file count; kept as-is, potential fix candidate.
- Frame time via LayoutUpdated measures inter-event interval, not actual render time. p95/max are more meaningful than avg.
- LayoutUpdated may fire even when nothing visually changes (harmless; count signals activity).
- Cold scan of Scale500/1000 uses unique paths (not hash-deduped). Database insert path is identical to Heroforge files, so per-file work is comparable.
- Section 4.4 was measured with WARM DB (266 cards from existing Heroforge scan). Cold start, search, scan 500/1000 are TBD.

## 6. Next steps (post-baseline, in order)

- 0.8.1-baseline.1: fill TBD sections (4.1-4.3) with cold-start and scan measurements per section 3 protocol.
- 0.8.2+ (candidate fix order, adjust per baseline):
  - 0.8.2-investigate-long-frames: instrument WHEN max frame >500ms (Cards.Count, PreviewStorm state, GC counters). Baseline already shows this is the main problem.
  - 0.8.3-virtualize (if list not virtualized)
  - 0.8.4-debounce (search debounce tuning)
  - 0.8.5-image-cache (LRU + background decode + semaphore)
  - 0.8.6-preview-regeneration (only on change)
  - 0.8.7-library-incremental-reload (avoid full rebuild on filter change)

End of document.
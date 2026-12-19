# patch_0.8.0a-handoff-ui.ps1 - Add docs/HANDOFF_UI_PERFORMANCE.md (brief for next session)

$version = '0.8.0a-handoff-ui'
$projectRoot = 'D:\AI\MiniCodex'
if ($PSScriptRoot) {
    $candidate = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    if (Test-Path -LiteralPath (Join-Path $candidate 'CHANGELOG.md')) { $projectRoot = $candidate }
}
Set-Location -LiteralPath $projectRoot
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $patchDir)) { New-Item -ItemType Directory -Path $patchDir -Force | Out-Null }

function Log {
    param([string]$Message)
    $ts = Get-Date -Format 'HH:mm:ss'
    $line = '[' + $ts + '] ' + $Message
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Assert {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw ('Assert failed: ' + $Message) }
}

Write-Host '=== MiniCodex patch 0.8.0a-handoff-ui STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$uiPath = Join-Path $projectRoot 'docs\HANDOFF_UI_PERFORMANCE.md'
$appCsproj = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
Assert (Test-Path -LiteralPath $changelogPath) 'CHANGELOG.md missing'
Assert (Test-Path -LiteralPath $appCsproj) 'MiniCodex.App.csproj missing'
if (Test-Path -LiteralPath $uiPath) { throw ('HANDOFF_UI_PERFORMANCE.md already exists: ' + $uiPath) }
Copy-Item -LiteralPath $changelogPath -Destination $backupDir
Log ('  backup: ' + $changelogPath)

# STEP 2: Create docs/HANDOFF_UI_PERFORMANCE.md
Log 'STEP 2: Create HANDOFF_UI_PERFORMANCE.md'
$uiContent = @'
# HANDOFF - UI Performance Analysis (MiniCodex)

Date: 2026-11-24
Project version: 0.2.0
Status: 60/60 tests, 0 warnings, 0 errors
Companion docs: PATCH_FORMAT.md (rules), HANDOFF.md (state), OPTIMIZATION_BACKLOG.md (deferred)

---

## 1. Goal

Analyze library output delays, optimize overall visual part of the program and responsiveness.
This is PRIMARY (P1). Project work (new features, LibraryViewModel modularization) is P1.5 and can wait.

User intent (original, RU): "analyze library output delays, optimize overall visual part of the program and responsiveness".

What "success" looks like:
- Cold start -> library visible with cards: measurable and lower than baseline.
- Typing in search box: no visible lag, incremental results within perceived 100ms.
- Scrolling library with 500+ models: no stutter (60 fps).
- Opening a card: previews and 3D load without blocking navigation.
- Memory: no runaway growth after scanning library / opening many cards.

## 2. Current state (2026-11-24, v0.2.0)

- App: .NET 8 + Avalonia 11.2.3 + SQLite + SkiaSharp + Assimp
- LibraryViewModel: 1184 lines (single class; not yet modularized)
- ModelCardPageViewModel: 302 lines main + 7 partials (Tags/Assets/Scale/ThreeDViewer/Integration/Save/Localization)
- Tests: 60/60 (services, repositories, scanner, renderer, VM via facade; NO UI tests)
- Build gatekeeper (R22): `dotnet build src/MiniCodex.App/MiniCodex.App.csproj` (App, NOT Tests - Tests.csproj does not reference App)
- Manual smoke is mandatory after each patch: `dotnet run --project src/MiniCodex.App/MiniCodex.App.csproj`

## 3. Known hotspots (hypotheses, not confirmed)

| Area | File | Why suspicious |
|---|---|---|
| Library card loading | LibraryViewModel.cs (~1184) | `ReloadModelsCoreAsync` likely rebuilds all cards on any filter change. Check if incremental vs full reload. |
| Search debounce | LibraryViewModel.cs `DebouncedSearchAsync` | Check debounce interval, cancellation, results shown per keystroke or per debounce. |
| Thumbnail storm | ModelCardPageViewModel.Assets.cs `ReloadAssetsAsync` | `_ = LoadThumbnailAsync(row, ct)` is fire-and-forget; with N assets, N concurrent decode tasks. Semaphore exists elsewhere, check if here. |
| Preview generation | PreviewGenerator.cs, PreviewGeneratorOptions.cs | 4 yaw x supersample 2 = 4x pixels. Cache invalidation on file change - does it regen too eagerly? |
| Bitmap decode | ModelCardTile.axaml.cs | `Bitmap(stream)` per card, per reload. Any cache? Released on scroll-out? |
| UI thread blocking | Various | `Dispatcher.UIThread.InvokeAsync` used in `LoadThumbnailAsync`. Any direct UI mutation from background thread? Any `await` where UI is mutated synchronously before yield? |
| List virtualization | LibraryView.axaml | Does the ItemsControl virtualize? If plain ItemsControl, all cards materialize at once. ItemsRepeater is referenced in csproj - check usage. |
| Hover effects | ModelCardTile.axaml.cs | `OnPointerEntered/Moved/Exited` per card - N cards * M moves/sec. Any throttling? |
| DB access from UI | Repositories | All repos are async. Check if any `.Result`/`.Wait()` on UI thread (grep). |

## 4. Investigation plan (baseline FIRST)

Do not change code before baseline. Without "before" numbers, "after" is unverifiable.

### 4.1 Baseline measurements (patch 0.8.1-baseline, no code change)

Collect these numbers and write to docs/PERF_BASELINE.md:
- Cold start to library visible: stopwatch, log timestamp (add Log.Info at OnLoaded -> "library visible")
- Search keystroke latency: type "a", "ab", "abc", "abcd"; log each DebouncedSearchAsync completion
- Scan library 100/500/1000 models: time to last card rendered
- Open card: time to first bitmap visible, time to 3D loaded
- Memory after 10 card opens: Log.MemoryMb() at start, after each open
- UI thread frame time: add a simple Stopwatch around LayoutUpdated in LibraryView (temporary, removed after baseline)

This patch is measurement only. Adds Log.Info/Stopwatch, no behavior change. Test-Patch + dotnet run + record numbers.

### 4.2 Profiling (patch 0.8.1.1-profile, optional)

If baseline reveals a specific hotspot:
- For async storms: log concurrency counters (in-flight decode count, in-flight preview count)
- For UI thread: `Stopwatch` around UI-thread critical sections
- For memory: `GC.GetTotalMemory` before/after big operations

Only if 4.1 does not already identify the bottleneck.

### 4.3 Fixes (after baseline + profiling, one patch per fix)

Each fix:
- Has a measurable target (e.g. "cold start -30%")
- Does not mix domains (R16 atomization)
- Preserves public API
- Verified by dotnet test + dotnet run (smoke)

Candidate fix order (adjust per baseline):
- 0.8.2-virtualize (if list not virtualized)
- 0.8.3-debounce (search debounce tuning)
- 0.8.4-image-cache (LRU + background decode + semaphore)
- 0.8.5-preview-regeneration (only on change, not on every open)
- 0.8.6-library-incremental-reload (avoid full rebuild on filter change)

## 5. Tools available

| Tool | Purpose |
|---|---|
| tools/accept-patch.ps1 | Clipboard runner, 10 validations, auto-backup, tail to clipboard |
| tools/Test-Patch.ps1 | Pre-flight linter (R4/R5a/R6/R13/post-write) |
| tools/PATCH_TEMPLATE.ps1 | Skeleton |
| tools/get-context.ps1 | Fragment retrieval (Exact / Symbol / Probe) |
| tools/handoff-pack.ps1 | Session start pack (regenerate before next session) |

## 6. Rules (mandatory subset for this work)

- PATCH_FORMAT.md R1-R22, A1-A22.
- **R7 (ASCII-only in .ps1)**: no RU text in patches; use [char] codes or EN.
- **R19/R22 (build)**: `dotnet build src/MiniCodex.App/MiniCodex.App.csproj`, NOT Tests.csproj.
- **R20 (verify member moves)**: definition-anchored regex `(?m)^\s+(private|public|...)`; bare names match call sites -> false FAIL.
- **R21 (pre-flight ranges)**: read ACTUAL line numbers before Remove-Block.
- **A22 (Remove-Block safety)**: if using multi-anchor Remove-Block, grep `private|public|internal|protected` in the range and verify it covers exactly the target domain. Otherwise per-member Replace-Exact.
- **R16 (atomization)**: one patch = one concern. Baseline != fixes; virtualize != image cache.
- **Smoke after each patch**: dotnet test is necessary but NOT sufficient (0.7.0c-g precedent: Tests.csproj does not cover App; silent bugs only caught by dotnet run). Run `dotnet run --project src/MiniCodex.App/MiniCodex.App.csproj` and click through the changed area.

## 7. Do NOT

- Do not mix modularization with optimization (separate patches, R16).
- Do not add new public API without justification (breaking change for XAML bindings).
- Do not remove or rename existing bindings (`x:Name`, `x:Class`, `Binding Path=...`).
- Do not "fix" without baseline numbers.
- Do not trust 60/60 tests as UI proof; they do not cover Avalonia views.

## 8. Suggested first patch (0.8.1-baseline)

Scope: measurement only, no behavior change.

- Add `Log.Info` calls with Stopwatch marks in LibraryViewModel.LoadAsync, ReloadModelsCoreAsync, LibraryView.OnLoaded.
- Add a temporary `_lastLayoutStopwatch` in LibraryView.axaml.cs, log LayoutUpdated interval (removed in 0.8.1.1).
- Add `Log.MemoryMb` before/after LoadAsync.
- Add a counter for concurrent thumbnail decodes (`Interlocked.Increment/Decrement` around `LoadThumbnailAsync`).
- Run with 100/500/1000 models (generate test data via script or scan).
- Write results to `docs/PERF_BASELINE.md` (created in this patch).
- Version stays 0.2.0 (no feature, no bugfix, just measurement).
- Test-Patch -> apply -> dotnet test -> dotnet run -> click through -> copy numbers.

Do not proceed to fixes until PERF_BASELINE.md has numbers for all items in 4.1.

## 9. How to start (read order)

1. `docs/context/HANDOFF_PACK.md` (regenerate first if stale: `powershell -File tools/handoff-pack.ps1`)
2. `docs/HANDOFF.md` (state, sections 2.2 and 5)
3. `docs/PATCH_FORMAT.md` (rules R1-R22, A1-A22)
4. `docs/HANDOFF_UI_PERFORMANCE.md` (this file)
5. `docs/OPTIMIZATION_BACKLOG.md` only if a Revisit trigger fires (probably not)

Then propose patch 0.8.1-baseline per section 8.

## 10. Handoff notes for next AI

- Earlier session closed modularization of ModelCardPageViewModel (1091 -> 302, 7 partials, v0.2.0). Do not re-modularize it unless a hotspot is INSIDE one of those partials.
- LibraryViewModel is still 1184 lines. Modularization is P1.5, NOT primary. Only do it if profiling shows a specific LibraryViewModel subdomain (e.g. Selection) blocks responsiveness AND modularization is the cleanest fix.
- The user's optimization request is open-ended ("overall"). Concrete wins beat architecture for the sake of architecture.
- Patches apply cleanly when rules are followed. Current fix-rate: ~10% on recent patches (0.7.0b-f + 0.8.0-docs). Keep it there.
'@
[System.IO.File]::WriteAllText($uiPath, $uiContent, $utf8NoBom)
$uiVerify = [System.IO.File]::ReadAllText($uiPath)
Assert ($uiVerify -match 'UI Performance Analysis') 'UI handoff missing header'
Assert ($uiVerify -match 'Investigation plan') 'UI handoff missing plan'
Assert ($uiVerify -match 'Suggested first patch') 'UI handoff missing first patch'
Assert ($uiVerify -notmatch '[^\x00-\x7F]') 'UI handoff contains non-ASCII (R7 violation)'
Log ('  written: ' + $uiPath + ' (' + $uiContent.Length + ' chars)')

# STEP 3: CHANGELOG
Log 'STEP 3: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $entry = "## [$version] - $dateStr`r`n`r`n### Added`r`n- docs/HANDOFF_UI_PERFORMANCE.md: brief for next session (UI performance analysis). Includes goal, current state, known hotspots (LibraryViewModel, Assets thumbnail storm, PreviewGenerator, ModelCardTile bitmap decode, virtualization check), investigation plan (baseline -> profiling -> fixes), tools, rules subset (R7/R19/R20/R21/R22/A22/R16), do-not list, suggested first patch (0.8.1-baseline, measurement only), read order.`r`n`r`n### Docs`r`n- HANDOFF.md section 5 P1 already points to this file (0.8.0-docs).`r`n- Task 1 (docs actualization + UI handoff) complete.`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.8.0a-handoff-ui applied ==='
Log ('Backup: ' + $backupDir)
Log 'TASK 1 COMPLETE. UI performance brief ready for next session.'
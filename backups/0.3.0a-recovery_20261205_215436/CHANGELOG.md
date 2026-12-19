## [0.8.9-perf-baseline-final] - 2026-12-05

### Updated
- docs/PERF_BASELINE.md final: added Section 5 (results after optimization, before/after comparison) and Section 6 (P3 backlog). P1 and P2 marked CLOSED. Numbers: warm reload 4.8s to 6ms, cold storm 8.8min to 3.4min, managed memory 660MB to 22MB.

<!-- patch 0.8.9-perf-baseline-final applied -->

## [0.8.4b-hover-throttle] - 2026-12-05

### Changed
- ModelCardTile.OnPointerMoved throttled to 20 fps (50ms minimum between RotateTo calls). Reduces UI thread work during rapid mouse movement over card previews by 3-7x. Throttle state reset on PointerExited to avoid lag on re-enter.

<!-- patch 0.8.4b-hover-throttle applied -->

## [0.8.8b.4-wrap-panel] - 2026-12-05

### Fixed
- Top bar responsive layout: replaced Grid with WrapPanel. Items now wrap to new rows when window is narrow, never clipped. Resolves P2 counter/button visibility on window resize. Grid ColumnSpacing approach abandoned (AVLN2000 + not flexible).

<!-- patch 0.8.8b.4-wrap-panel applied -->

## [0.8.8b.3-fix-columnspacing] - 2026-12-05

### Fixed
- AVLN2000 build error: Grid.ColumnSpacing not supported in Avalonia 11.2.3. Replaced with Margin=0,0,8,0 on child elements.

<!-- patch 0.8.8b.3-fix-columnspacing applied -->

## [0.8.8a-scan-warning-logic] - 2026-12-05

### Fixed
- Scan warning dialog now shows on every scan, not just first time. Removed Settings DB check.

<!-- patch 0.8.8a-scan-warning-logic applied -->

## [0.8.7b-scan-warning-fix] - 2026-12-05

### Fixed
- UI freeze on scan confirmation: ScannerService.ScanAsync now invoked via Task.Run in DoScanAsync. Prevents synchronous Directory.EnumerateFiles from blocking the UI thread during scan start. The scan warning window closes immediately and UI remains responsive.

<!-- patch 0.8.7b-scan-warning-fix applied -->

## [0.8.7a-card-reuse] - 2026-12-05

### Fixed
- Library reload now reuses existing ModelCardViewModel by Model.Id instead of recreating all cards. Bitmaps and loaded details preserved. Warm reload of 1000 cards expected to drop from 2.5-5s to ~100-300ms when all cards cached. Partial-state cards (no HasRotation) fall back to LoadDetailsAsync. RefreshFromModel copies mutable Model fields and raises Title/StatusText bindings.

<!-- patch 0.8.7a-card-reuse applied -->

## [0.8.6a-fix-usings] - 2026-12-05

### Fixed
- 0.8.6 build error CS0246: added missing 'using MiniCodex.App.Services;' to ModelCardViewModel.cs (BitmapCache type). Files from 0.8.6 were already applied correctly; only using directive was missing.

<!-- patch 0.8.6a-fix-usings applied -->

## [0.8.5-parallel-previews] - 2026-12-05

### Fixed
- Parallel preview generation: _previewSemaphore increased from (1,1) to (3,3). Cold preview storm on 1000 cards expected to drop from ~8.8min to ~2.5-3min. PreviewGenerator and SkiaPreviewRenderer verified thread-safe (no shared state).

<!-- patch 0.8.5-parallel-previews applied -->

## [0.8.1-baseline.1] - 2026-12-05

### Updated
- docs/PERF_BASELINE.md filled with real numbers from 0.8.1.1-0.8.4a session: scan throughput for 500/1000, frame times, memory, preview storm duration. Search latency marked as TBD.

<!-- patch 0.8.1-baseline.1 applied -->

## [0.8.4a-previews-count-fix] - 2026-12-04

### Fixed
- Previews done counter accumulation across reloads: ReloadModelsCoreAsync now increments a generation counter (Interlocked); Dispatcher.UIThread.Post callbacks from stale reloads are skipped (guard: myGen != _reloadGeneration). Fixes previews=X/Y showing 2x/3x total after multiple Settings-Library switches. Also prevents stale PreviewStorm all_done logs.

<!-- patch 0.8.4a-previews-count-fix applied -->

## [0.8.1.2-profile-instrumentation] - 2026-12-04

### Fixed
- SlowFrame instrumentation: LayoutUpdated elapsed >= 5000ms now classified as IdleGaps (separate list, excluded from SlowFrame statistics). Eliminates false-positive max in SlowFrameSummary during cold scan / idle periods. New log line: IdleGaps count=N max=Xms total=Yms.

<!-- patch 0.8.1.2-profile-instrumentation applied -->

## [0.8.3-virtualize] - 2026-12-04

### Changed
- Library card list virtualized: ItemsControl+WrapPanel replaced with ItemsRepeater+UniformGridLayout (232x272 cells). Only visible cards materialized in visual tree.
- UpdateRubberSelection now traverses visual tree (GetVisualDescendants) instead of iterating WrapPanel.Children.

### Known behavior
- Rubber-band selection highlights visible cards only (Finder/Explorer style). Off-screen cards are not selected until scrolled into view.

<!-- patch 0.8.3-virtualize applied -->

## [0.8.2b-raise-batch] - 2026-12-03

### Fixed
- Preview layout storm: LoadDetailsAsync now batches all 4 bitmap assignments + single set of Raise calls into one Dispatcher.UIThread.InvokeAsync per card (was 5 separate posts). Reduces UI-thread layout invalidations from 1064 to 266 on library load.

<!-- patch 0.8.2b-raise-batch applied -->

## [0.8.2a-bitmap-offload] - 2026-12-03

### Fixed
- UI thread freeze during preview storm (8.8s in baseline). ModelCardViewModel.LoadDetailsAsync now decodes each preview Bitmap on thread pool (Task.Run) and only assigns on UI thread; bitmap creation no longer blocks UI.

<!-- patch 0.8.2a-bitmap-offload applied -->

## [0.8.1.1-profile] - 2026-12-03

### Added
- LibraryView slow-frame profiling: LogPerfSlowFrame on LayoutUpdated >=500ms (cards, previews, memory, GC0/1/2, GC2 delta, ThreadPool pending/threads), LogPerfSlowFrameSummary on detach. Measurement only.

<!-- patch 0.8.1.1-profile applied -->

## [0.8.1c] - 2026-12-03

### Added
- docs/PERF_BASELINE.md: baseline measurement protocol + known facts + real numbers from 0.8.1a/b smoke session (OnLoaded, LayoutSummary across 7 runs). TBD for cold start, search, scan 500/1000 (next: 0.8.1-baseline.1).

<!-- patch 0.8.1c applied -->

## [0.8.1b] - 2026-12-03

### Added
- Baseline perf instrumentation in LibraryView: LayoutUpdated interval sampling, LogPerfLayoutSummary (p50/p95/max/avg on detach), OnLoaded vm.LoadAsync Stopwatch. Temporary; removed in 0.8.1.1.

<!-- patch 0.8.1b applied -->

## [0.8.1a] - 2026-12-03

### Added
- Baseline perf instrumentation in LibraryViewModel (LoadAsync, DebouncedSearchAsync, ReloadModelsCoreAsync, DoScanAsync). Measurement only, no behavior change.

<!-- patch 0.8.1a applied -->

## [1.0.0b-fix-root] - 2026-11-27

### Fixed
- ProjectTemplate tools (accept-patch, get-context, handoff-pack): R23 - $PSScriptRoot was empty in param() default, causing 'Join-Path: empty string' at first call in SmokeProject. Moved auto-detect to body: param default '' -> body check 'if (-not ProjectRoot) { ... }'.

### Docs
- PATCH_FORMAT.md section 9: R23 added (PSScriptRoot not available in param defaults).

<!-- patch 1.0.0b-fix-root applied -->

## [1.0.0a-init] - 2026-11-27

### Added
- D:\AI\ProjectTemplate\ structure created (5 tools, 3 configs, New-Project.ps1, 3 .gitkeep).
- Tools parameterized: ProjectRoot auto-detect via $PSScriptRoot/.. (accept-patch, get-context, handoff-pack, PATCH_TEMPLATE).
- Docs (readme.txt, GETTING_STARTED.md, PATCH_FORMAT.md, MODULARIZATION.md, HANDOFF_TEMPLATE.md, HANDOFF_EXAMPLE.md, OPTIMIZATION_BACKLOG_TEMPLATE.md) - to be created from chat (R7 prohibits RU content in .ps1).

<!-- patch 1.0.0a-init applied -->

## [0.8.0a-handoff-ui] - 2026-11-24

### Added
- docs/HANDOFF_UI_PERFORMANCE.md: brief for next session (UI performance analysis). Includes goal, current state, known hotspots (LibraryViewModel, Assets thumbnail storm, PreviewGenerator, ModelCardTile bitmap decode, virtualization check), investigation plan (baseline -> profiling -> fixes), tools, rules subset (R7/R19/R20/R21/R22/A22/R16), do-not list, suggested first patch (0.8.1-baseline, measurement only), read order.

### Docs
- HANDOFF.md section 5 P1 already points to this file (0.8.0-docs).
- Task 1 (docs actualization + UI handoff) complete.

<!-- patch 0.8.0a-handoff-ui applied -->

## [0.8.0-docs] - 2026-11-24

### Docs
- HANDOFF.md section 2.2: finalized modularization numbers (1091 -> 302, 10 patches, 40% fix-patches), critical finding R22 (Tests.csproj != App.csproj).
- HANDOFF.md section 5: P1 changed to UI Performance Analysis (PRIMARY), P1.5 for other project work.
- PATCH_FORMAT.md section 10: A22 added (Remove-Block between anchors without content grep; precedent 0.7.0g).
- OPTIMIZATION_BACKLOG.md section 2.2: R22 added, nameof note added (compiler catches, no audit needed).

<!-- patch 0.8.0-docs applied -->

## [0.7.0g.2] - 2026-11-23

### Fixed
- Restore _notes field + Notes property in main (removed by 0.7.0g STEP 3 overreach).
- Restore BackButtonText in .Localization.cs (removed by 0.7.0g STEP 4 overreach).
- Restore build gatekeeper: build App.csproj, not Tests.csproj.

### Critical finding
- 0.7.0c-g 'build OK' verified only Core/Data/Render. Tests.csproj does NOT reference App.csproj. UI compilation was un-verified from 0.7.0c onward. Precedent: 0.7.0d may have silently broken App; caught now on 0.7.0g via dotnet run.
- All future patches MUST build App.csproj (R22 added to PATCH_FORMAT section 9).
- Corrected earlier misconception: nameof(X) DOES require X in scope (CS0103 if missing). Compiler catches; no nameof audit needed.

### Result
- Main file: 300 lines.
- App build verified: 0 errors.

<!-- patch 0.7.0g.2 applied -->

## [0.7.0g] - 2026-11-23

### Changed
- ModelCardPageViewModel: extracted Localization getters to ModelCardPageViewModel.Localization.cs (partial class).
- Main file: 322 -> 298 lines. Localization partial: 29 lines.
- Moved: StatusPlanned/Printed/Painted labels, SaveButtonText, ResetOrientationText, SaveOrientationText, RegeneratePreviewsText, Tab*Header, Label* fields.
- Remained in main: BackButtonText (position unconfirmed in grep, will verify in smoke; likely still present), RefreshLocalized (cross-cutting, ~50 Raise), FileRows/SetPrimaryAsync (Files domain, 0.8.x if needed), Status/Difficulty set + SaveFieldAsync, core fields (Title/Author/SourceUrl/Status/Difficulty/Notes), ctor, commands, Loc/NullIfEmpty/SaveSettingAsync.

### Version
- 0.1.3 -> 0.2.0 (minor; structural milestone - ModelCardPageViewModel split into 7 partial files, no API change, no features).

### Docs
- PATCH_FORMAT.md section 9: added R19 (explicit .csproj in build), R20 (definition-anchored verify), R21 (pre-flight actual line ranges).
- HANDOFF.md section 2.2: ModelCardPageViewModel modularization summary (1091 -> ~298, 7 partials, 25% fix-rate).
- HANDOFF.md section 5: P1 updated (ModelCardPageViewModel DONE), Revisit trigger evaluated (apply-diff closed).
- OPTIMIZATION_BACKLOG.md: 2.1 apply-diff CLOSED, 2.2 added R19/R20/R21, section 3 Test-Patch READY status updated, section 4 status evaluated.

### Result
- B1 compliance: main file 298 lines (B1 soft limit 300).
- Build verified: 0 errors.
- Modularization complete. Optimization work closed (see backlog). Next: project work (LibraryViewModel modularization on next touch, or new feature).

<!-- patch 0.7.0g applied -->

## [0.7.0f] - 2026-11-23

### Changed
- ModelCardPageViewModel: extracted Save domain to ModelCardPageViewModel.Save.cs (partial class).
- Main file: 398 -> 322 lines. Save partial: 89 lines.
- Moved: _saveDebounceCts, SaveState/_saveState, SaveErrorMessage/_saveErrorMessage, SaveStatusText, ScheduleSave, DebouncedSaveAsync, SaveAsync.
- Remained in main: SaveButtonText (Localization, 0.7.0g), SaveCommand declaration (ctor init), SetStatus/SetDifficulty/SaveFieldAsync (Status/Difficulty domain), Status/Difficulty/IsPlanned/IsPrinted/IsPainted/StarGlyphs fields.
- Cross-boundary: ScheduleSave called from Title/Author/SourceUrl/Notes/RealHeightMm setters (main + .Scale.cs); SaveAsync called from ctor (SaveCommand) + DebouncedSaveAsync (partial).
- Build verified: 0 errors.

### Modularization plan (remaining)
- 0.7.0g Final: Localization getters + Files (SetPrimaryAsync, FileRows, MeshFilePath) + RefreshLocalized + Status/Difficulty + ctor trim + version bump 0.1.3 -> 0.2.0 + PATCH_FORMAT R19/R20/R21 + HANDOFF section 2.2/5

<!-- patch 0.7.0f applied -->

## [0.7.0e] - 2026-11-23

### Changed
- ModelCardPageViewModel: extracted Integration domain to ModelCardPageViewModel.Integration.cs (partial class).
- Main file: 453 -> 398 lines. Integration partial: 67 lines.
- Moved: SlicerLabel/EditorLabel/OpenInSlicer/OpenInEditor/NoSlicer/NoEditor texts, AvailableSlicers/Editors, SelectedSlicer/Editor, HasSlicers/Editors/AnyIntegration, CanLaunchSlicer/Editor/CanLaunch, ReloadIntegrationsAsync, LaunchAsync.
- Remained in main: MeshFilePath (cross-cutting: Files, 3D, Integration - referenced by CanLaunchSlicer/Editor in partial), LaunchInSlicer/EditorCommand declarations + ctor init, LoadAsync (calls ReloadIntegrationsAsync), RefreshLocalized (cross-cutting).
- Build verified: 0 errors.

### Modularization plan (remaining)
- 0.7.0f Save (SaveAsync, ScheduleSave, DebouncedSaveAsync, SaveFieldAsync, SaveState, SaveErrorMessage, SaveStatusText, _saveDebounceCts) ~80 lines
- 0.7.0g Localization getters + Files (SetPrimaryAsync, FileRows) + RefreshLocalized + version bump 0.1.3 -> 0.2.0 + PATCH_FORMAT R19/R20/R21 + HANDOFF updates

<!-- patch 0.7.0e applied -->

## [0.7.0d] - 2026-11-23

### Changed
- ModelCardPageViewModel: extracted ThreeDViewer domain to ModelCardPageViewModel.ThreeDViewer.cs (partial class).
- Main file: 579 -> 453 lines. ThreeDViewer partial: 138 lines.
- Moved: MinLambertValue, WireframeMode, ViewerYaw, ViewerPitch, OrientationStatusText, IsRegenerating, CanRegeneratePreviews, ThreeDViewState/ThreeDStatusText/ThreeDStatusVisible/ThreeDErrorMessage, SaveOrientationAsync, ResetOrientation, RegeneratePreviewsAsync.
- Remained in main: MeshFilePath (cross-cutting: Integration, Files, CanRegeneratePreviews via reference), _selectedTabIndex (general UI), LoadAsync, RefreshLocalized, SaveSettingAsync (static helper used by MinLambertValue), ctor.
- Build verified: 0 errors.

### Modularization plan (remaining)
- 0.7.0e Integration (~55 lines)
- 0.7.0f Save (~80 lines)
- 0.7.0g Localization getters + Files + RefreshLocalized + version bump 0.1.3 -> 0.2.0

<!-- patch 0.7.0d applied -->

## [0.7.0c] - 2026-11-23

### Changed
- ModelCardPageViewModel: extracted Scale domain to ModelCardPageViewModel.Scale.cs (partial class).
- Main file: 711 -> 579 lines. Scale partial: 144 lines.
- Moved: PrototypeType/PrototypeTypeChoices, ScaleChoices, SelectedScale/SelectedScaleLabel, ManualScaleText, RealHeightMmText, ModelHeightMmText, _updatingHeights, ScaleStatus, RefreshScaleChoices, OnScaleChanged, ApplyManualScale, TryGetDenom, SetHeightsInternal.
- Remained in main: Save/DebouncedSaveAsync, SetStatus/SetDifficulty/SaveFieldAsync, ctor (calls partial methods - valid), LoadAsync (references RealHeightMmText/ModelHeightMmText via Raise - valid).
- Note: private fields cross partial boundaries (same class).
- Build verified: 0 errors.

### Modularization plan (remaining)
- 0.7.0d ThreeDViewer (~130 lines)
- 0.7.0e Integration (~55 lines)
- 0.7.0f Save (~80 lines)
- 0.7.0g Localization getters + Files + RefreshLocalized + version bump 0.1.3 -> 0.2.0

<!-- patch 0.7.0c applied -->

## [0.7.0b] - 2026-11-23

### Changed
- ModelCardPageViewModel: extracted Assets domain to ModelCardPageViewModel.Assets.cs (partial class).
- Main file: 1035 -> 711 lines. Assets partial: 340 lines.
- Moved: AddFileButtonText..AssetRemoveText, AssetRows/ReferenceAssets/PhotoAssets/OtherAssets, HasReference/Photo/OtherAssets, column headers, AssetContext menu labels, fullscreen state (IsFullScreenOpen, FullScreenBitmap, FullScreenIndex/Total/CounterText, FullScreenCloseText, _fullScreenList), remove-confirm state, and 17 methods (ReloadAssetsAsync..NavigateFullScreenAsync).
- Remained in main: Integration texts (SlicerLabel..NoEditorText), Integration collections/state, command declarations (init in ctor), ctor, RefreshLocalized, SaveAsync, SetPrimaryAsync, helpers.
- Build verified: 0 errors.

### Modularization plan (remaining)
- 0.7.0c Localization getters (~60 lines)
- 0.7.0d Scale (~130 lines)
- 0.7.0e ThreeDViewer (~100 lines)
- 0.7.0f Save + Previews (~130 lines)
- 0.7.0g Files + RefreshLocalized cleanup (target main ~200-250 lines)

<!-- patch 0.7.0b applied -->

## [0.7.0a] - 2026-11-23

### Changed
- ModelCardPageViewModel: extracted Tags domain to ModelCardPageViewModel.Tags.cs (partial class).
- Main file: 1035 lines (was 1091). Tags partial: 67 lines.
- Moved: TagPlaceholderText, AddTagButtonText, EmptyTagsText, TagRows, TagCandidates, _newTagName, NewTagName, ReloadTagsAsync, RefreshTagCandidatesAsync, AddTagAsync, OnRemoveTagAsync.
- Main class: public -> public partial. No API change.
- Build verified: 0 errors.

### Notes
- 0.7.0a STEP 7 false-positive: -notmatch 'ReloadTagsAsync' hit call sites, not definitions. Lesson: use definition-anchored regex when verifying member moves.
- 0.7.0a.1 STEP 3: dotnet build without target failed (MSB1003, no .sln at root). 0.7.0a.2 targets src/MiniCodex.Tests/MiniCodex.Tests.csproj (transitive). Lesson: patches must target explicit .csproj.

### Modularization plan (remaining)
- 0.7.0b Assets (~310 lines)
- 0.7.0c Localization getters (~60 lines)
- 0.7.0d Scale (~130 lines)
- 0.7.0e ThreeDViewer (~100 lines)
- 0.7.0f Save + Previews (~130 lines)
- 0.7.0g Files + RefreshLocalized cleanup (target main ~200-250 lines)

<!-- patch 0.7.0a applied -->

## [0.6.1] - 2026-11-22

### Changed
- Optimization work paused. Project work resumes. See HANDOFF section 5 and OPTIMIZATION_BACKLOG.md.
- HANDOFF section 5 rewritten: P1 = project work (TBD), P2 = deferred optimization, Revisit trigger section added.
- HANDOFF section 2.1 added: session 2026-11-21..22 summary (Test-Patch v3 READY, 6 patches).
- HANDOFF section 6 p.4: ModelCardPageViewModel.cs (1091 lines) added as modularization candidate.
- PATCH_FORMAT section 11: apply-diff.ps1 P1 -> P2 (deferred).

### Added
- docs/OPTIMIZATION_BACKLOG.md: full deferred plans (apply-diff A.1-A.4, Test-Patch extensions, build-watch, metrics) + revisit trigger.

<!-- patch 0.6.1 applied -->

## [0.6.0c] - 2026-11-22

### Fixed
- Test-Patch.ps1: post-write regex now catches [System.IO.File]::WriteAllText(...) and WriteAllText( call forms (previously only WriteAllText  statement form). False negative on 100% of ::-qualified writes.
- PATCH_FORMAT.md section 12: R13 threshold discrepancy documented (tool=3, doc=4; tool intentionally permissive)

<!-- patch 0.6.0c applied -->

## [0.6.0b] - 2026-11-21

### Added
- Test-Patch.ps1 integrated into workflow: HANDOFF.md Step 3 requires running linter before sending patches
- PATCH_FORMAT.md R18: cwd inheritance for 'powershell -File' (0.6.0a precedent)
- PATCH_FORMAT.md section 11: Test-Patch status -> ready (MVP v2)
- PATCH_FORMAT.md section 12: known limitations of Test-Patch MVP v2 (R6/R5a/R13/post-write)

<!-- patch 0.6.0b applied -->

## [0.6.0a.2] - 2026-11-21

### Fixed
- Test-Patch.ps1 v2: adjust rules to match real patch practice (smoke on 5 historical patches: 0 FAIL expected after v2)
- R4: only require helpers that are actually used (used-and-undefined -> FAIL)
- R5a: parse STEP headers from `Log 'STEP N:'` calls only (excludes comments); semantic check = backup step <= first modify step (STEP 0/2/4 allowed)
- R5b: dropped (`STEP Final` not used in practice; implicit end-of-patch suffices)
- R6: single WARN when paths are variables (was two WARNs, noisy)
- R13: threshold lowered to <3 chars (`Log` is 3 chars and safe; PS 5.1 aliases are all <=2)
- post-write: WARN instead of FAIL (heuristic - new-file write without verify is not data-loss)

### Known limitations
- R5a misses inline `if (...) { Log 'STEP N' }` (requires line-start Log call)
- R6 cannot resolve variable paths (documents limitation honestly)
- post-write uses 2000-char window heuristic

<!-- patch 0.6.0a.2 applied -->
## [0.6.0a.1] - 2026-11-21

### Added
- tools/Test-Patch.ps1: pre-flight linter (MVP: R4 helpers, R5 STEP structure, R6 backup subset, R13 func names, post-write verify)
- Workflow: AI runs Test-Patch locally before sending patch to user

### Fixed
- R18: patches run via `powershell -File` inherit user's cwd, not project root. Added `Set-Location -LiteralPath \D:\AI\MiniCodex` in header. Lesson from 0.6.0a failure.

<!-- patch 0.6.0a.1 applied -->
# Changelog

## [0.1.3] - 2026-11-15

### Added
- Associated files (Associations tab): fullscreen viewer (double-click to open, Left/Right navigation, Esc to close). Each thumbnail has a context menu: Open (fullscreen), Open with default viewer, Open in Explorer, Copy path, Replace, Remove (with confirmation dialog).
- Third "Other" section on Associations for render/document/profile asset types (128x128 thumbnails, icon fallback for non-images).
- Multi-select in library grid: plain click, Ctrl+click (toggle), Shift+click (range), rubber-band on empty space (Ctrl additive). Esc clears selection, Ctrl+A selects all visible.
- Group toolbar (visible when 2+ cards selected): Add tag (AutoCompleteBox), Copy paths, Find duplicates in selection, Remove selected (with confirmation), Clear.
- Collection colors: 8-swatch context menu on each collection in the sidebar + Clear color. Migration 0005 adds Collection.color.
- Tag autocomplete in Add tag dialogs (card tab + group dialog).
- Delete-tag dialog: shows direct vs subtree usage breakdown.

### Changed
- Thumbnail single-click is selection; double-click opens fullscreen (was: single-click, reverted after 0.5.6a.2b).
- Asset deduplication by original basename in AssetService.ImportAsync (idempotent re-import).

### Fixed
- Remove-asset confirmation dialog was missing in 0.5.6a.2 (VM state set, XAML overlay absent) - added in 0.5.6a.2b.
- ru.json language-pack anchor after 0.5.6c was based on mojibake base64 - fixed via line-based ASCII anchors in 0.5.6c.1b.

## [0.1.2] - 2026-11-14

### Added
- **Smart Collections**: Save current search + tag filter as a named collection in the sidebar. 
- **Tag Management**: Right-click tag menu with Rename, Delete, and Clear Color. 
- **Tag Colors**: 8 preset palette swatches + custom HEX color picker dialog with live preview. 
- **Keyboard UX**: Enter (Save) and Esc (Cancel) now work in all modal dialogs. 
- **MeshNormalSmoother**: Spatial deduplication for 3D-scanned STLs (fixes layer lines). 
- **Duplicate Detection**: Find models with identical SHA-256 file hashes (toolbar button). 
- **Single-Instance Lock**: Named Mutex prevents multiple instances from corrupting SQLite. 

### Fixed
- **UI Stability**: Reverted to ItemsControl + WrapPanel (Avalonia 11.1.5 ItemsRepeater was causing invisible cards). 
- **Context Menus**: Right-click on tags now works on the full row, not just the text. 
- **Localization**: Fixed indents and missing keys in `en.json` / `ru.json`. 

### Changed
- Redesigned UI using "Soft Glass" concept (rounded corners, soft shadows, gradients). 

---

\# Changelog



Р В¤Р С•РЎР‚Р СР В°РЎвЂљ РІР‚вЂќ \[Keep a Changelog](https://keepachangelog.com/ru/1.1.0/).

Р вЂ™Р ВµРЎР‚РЎРѓР С‘Р С•Р Р…Р С‘РЎР‚Р С•Р Р†Р В°Р Р…Р С‘Р Вµ РІР‚вЂќ \[SemVer](https://semver.org/lang/ru/), pre-release Р Т‘Р С• v1.0.0.



\## \[Unreleased]



\### Added

\- Р вЂР В°Р В·Р С•Р Р†Р В°РЎРЏ РЎРѓРЎвЂљРЎР‚РЎС“Р С”РЎвЂљРЎС“РЎР‚Р В° РЎР‚Р ВµР С—Р С•Р В·Р С‘РЎвЂљР С•РЎР‚Р С‘РЎРЏ (docs, lang, patches, src, .github).

\- `docs/ROADMAP.md` РІР‚вЂќ Р Т‘Р С•РЎР‚Р С•Р В¶Р Р…Р В°РЎРЏ Р С”Р В°РЎР‚РЎвЂљР В° MVP (Р С—Р В°РЎвЂљРЎвЂЎР С‘ 0.1.0РІР‚вЂњ0.4.4).



\## \[0.1.0] РІР‚вЂќ Р С—Р В»Р В°Р Р…Р С‘РЎР‚РЎС“Р ВµРЎвЂљРЎРѓРЎРЏ



\### Added

\- Р ВР Р…Р С‘РЎвЂ Р С‘Р В°Р В»Р С‘Р В·Р В°РЎвЂ Р С‘РЎРЏ РЎР‚Р ВµР С—Р С•Р В·Р С‘РЎвЂљР С•РЎР‚Р С‘РЎРЏ, РЎРѓР С”Р ВµР В»Р ВµРЎвЂљ Avalonia-Р С—РЎР‚Р С‘Р В»Р С•Р В¶Р ВµР Р…Р С‘РЎРЏ, РЎвЂљР ВµР СРЎвЂ№, Р В»Р С•Р С”Р В°Р В»Р С‘Р В·Р В°РЎвЂ Р С‘РЎРЏ.

\- SQLite-РЎРѓРЎвЂ¦Р ВµР СР В° Р С‘ РЎР‚Р ВµР С—Р С•Р В·Р С‘РЎвЂљР С•РЎР‚Р С‘Р С‘.

\- Portable-РЎР‚Р ВµР В¶Р С‘Р С Р С‘ Р С”Р В°РЎР‚Р С”Р В°РЎРѓ РЎРЊР С”РЎР‚Р В°Р Р…Р В° Р’В«Р СњР В°РЎРѓРЎвЂљРЎР‚Р С•Р в„–Р С”Р С‘Р’В».


## 0.5.0a1
- UI: Added design tokens for Soft Glass theme (backgrounds, shadows, corner radii).
<!-- patch 0.5.0a1 applied -->
## 0.5.0a2
- UI: Applied Soft Glass tokens (shadows, radii, background) to ModelCardTile.
<!-- patch 0.5.0a2 applied -->
## 0.5.0a3
- UI: Applied Soft Glass tokens to sidebars and toolbars. Added App background.
<!-- patch 0.5.0a3 applied -->
## 0.5.0a4
- UI: Added global styles for Buttons, TextBoxes, ComboBoxes, and ListBoxItems.
<!-- patch 0.5.0a4 applied -->
## 0.5.0a6
- UI: Fixed theme dictionary crashes by sanitizing and properly placing theme-aware design tokens.
<!-- patch 0.5.0a6 applied -->
## 0.5.0a7
- UI: Fixed unreadable button text in Dark theme by adding theme-aware hover and pressed states.
<!-- patch 0.5.0a7 applied -->
## 0.5.0a8
- UI: Added gradient background for Light/Dark themes.
- UI: Fixed Button text readability in Dark theme and for checked states.
<!-- patch 0.5.0a8 applied -->
## 0.5.0a11
- UI: Safely applied warm sunlight gradient and tinted shadows using line-by-line replacement.
<!-- patch 0.5.0a11 applied -->
## 0.5.0a12
- UI: Reversed gradient direction to top-right to bottom-left.
- UI: Deepened lavender color in Light theme and adjusted Dark theme to graphite-purple.
<!-- patch 0.5.0a12 applied -->
## 0.5.0a13
- UI: Fixed background overrides by setting inner containers to Transparent.
- UI: Enhanced gradient depth and contrast for both Light and Dark themes.
<!-- patch 0.5.0a13 applied -->
## 0.5.0a14
- UI: Fixed ScrollViewer blocking the window background gradient.
- UI: Deepened lavender (Light) and graphite (Dark) gradient colors.
<!-- patch 0.5.0a14 applied -->
## 0.5.0a15
- UI: Moved shadows into ThemeDictionaries for theme-specific depth.
- UI: Reverted Light theme gradient to soft lavender.
- UI: Lightened dark theme card background and added deep black shadows.
<!-- patch 0.5.0a15 applied -->
## 0.5.0a16
- UI: Ensured elements with BoxShadow have CornerRadius and ClipToBounds to prevent rectangular "tile" shadows.
<!-- patch 0.5.0a16 applied -->
## 0.5.0a17
- UI: Removed ClipToBounds from shadowed elements to restore visibility.
- UI: Increased shadow blur radius for softer, more natural depth.
<!-- patch 0.5.0a17 applied -->
## 0.5.0a18
- UI: Added Margin to ModelCardTile and disabled ClipToBounds on ItemsControl/WrapPanel so shadows are no longer cut off.
<!-- patch 0.5.0a18 applied -->
## 0.5.1a1
- Render: Added spatial deduplication (MeshNormalSmoother) for high-poly models (>500K tris) to fix layer-line artifacts on 3D-scanned STL files.
- Tests: Added unit tests for MeshNormalSmoother.
<!-- patch 0.5.1a1 applied -->
## 0.5.1a2
- Docs: Updated HANDOFF.md with Soft Glass UI and Spatial Deduplication details.
<!-- patch 0.5.1a2 applied -->
## 0.5.1a3
- App: Added single-instance lock (Mutex) to prevent SQLite database race conditions.
- App: Added native MessageBox to warn user if another instance is already running.
<!-- patch 0.5.1a3 applied -->
## 0.5.1a4
- App: Replaced WrapPanel with virtualized ItemsRepeater (UniformGridLayout).
- App: Added Avalonia.Controls.ItemsRepeater package.
- Perf: Library grid now only renders visible cards, dramatically reducing memory and startup time for 1000+ models.
<!-- patch 0.5.1a4 applied -->
## 0.5.1a5
- App: Fixed ItemsRepeater package version to 11.1.5 and corrected XAML namespace.
- Perf: Library grid now uses virtualized ItemsRepeater with UniformGridLayout.
<!-- patch 0.5.1a5 applied -->
## 0.5.1a6
- UI: Replaced flat ListBox with TreeView for tag hierarchy.
- UI: Added TagNodeViewModel and recursive tree building in LibraryViewModel.
- Note: Filtering by parent tag passes comma-separated IDs to SearchAsync. ModelRepository may need updating to handle this.
<!-- patch 0.5.1a6 applied -->
## 0.5.1a7
- UI: Fixed ItemsRepeater bug by replacing the Cards collection instead of Clear/Add.
- UI: Added Equals/GetHashCode to TagNodeViewModel to keep TreeView selection stable.
<!-- patch 0.5.1a7 applied -->
## 0.5.1a8
- Data: Updated ModelRepository.SearchAsync to support comma-separated tag IDs (IN clause).
- UI: Changed Cards collection to IReadOnlyList to fix ItemsRepeater rendering on replacement.
- UI: Set TreeView.SelectedItem to TwoWay binding.
<!-- patch 0.5.1a8 applied -->
## 0.5.1a9
- Fix: Resolved compilation error (CS7036) caused by Cards.Remove on IReadOnlyList.
<!-- patch 0.5.1a9 applied -->
## 0.5.1a10
- Fix: Reset tag filter to "All Models" when navigating back to the library to prevent stuck filtering.
<!-- patch 0.5.1a10 applied -->
## 0.5.1a11
- UI: Reset tag selection to "All models" when LibraryView is re-attached (fixes stuck tag filter after returning from a card).
<!-- patch 0.5.1a11 applied -->
## 0.5.1a12
- UI: Reset tag filter to "All models" explicitly when returning from a card page.
<!-- patch 0.5.1a12 applied -->
## 0.5.1a13
- UI: Added ResetFilter to LibraryViewModel to forcibly clear tag and search filters.
- UI: Ensured both "Back" button and top menu "Library" button trigger a full filter reset.
<!-- patch 0.5.1a13 applied -->
## 0.5.1a14
- Perf: Reverted ItemsRepeater to ItemsControl + WrapPanel due to critical UI update bugs in Avalonia 11.1.5. 
- Fix: Restored stable ObservableCollection and Clear/Add for Cards to ensure filtering and navigation work correctly.
<!-- patch 0.5.1a14 applied -->
## 0.5.1a15
- Fix: Resolved compilation errors (CS0200/CS0103) by removing leftover Cards assignments from virtualization revert.
<!-- patch 0.5.1a15 applied -->
## 0.5.1a16
- UI: Added explicit TreeView.SelectionChanged handler to force ViewModel update.
- UI: Hard-reset _selectedTag and _searchQuery in ResetFilter to bypass binding issues.
- Debug: Added logging of SearchQuery and FilterTagIds before executing search.
<!-- patch 0.5.1a16 applied -->
## 0.5.1a17
- Fix: Resolved C# compilation errors (CS1056/CS1002) caused by literal backtick-n characters in LibraryViewModel.cs.
<!-- patch 0.5.1a17 applied -->
## 0.5.1a18
- Debug: Added ForceShowAllAsync with verbose logging to diagnose filter sticking.
- UI: onBack and ShowLibraryCommand now call ForceShowAllAsync directly.
<!-- patch 0.5.1a18 applied -->
## 0.5.1a19
- Fix: Added missing using directive for Log in MainWindowViewModel.
<!-- patch 0.5.1a19 applied -->
## 0.5.1a20
- UI: Replaced Cards collection entirely on reload to force ItemsControl to redraw.
- UI: Ensured LibraryView uses stable ItemsControl.
<!-- patch 0.5.1a20 applied -->
## 0.5.1a21
- Fix: Safely replaced Cards collection to force UI redraw. Restored from backup to avoid corrupted code.
<!-- patch 0.5.1a21 applied -->
## 0.5.1a22
- Fix: Prevented premature disposal of LibraryViewModel when navigating to a card. This was causing the library to appear empty or stuck on the previous tag filter.
<!-- patch 0.5.1a22 applied -->
## 0.5.1a23
- Fix: Removed ClipToBounds from ItemsControl/WrapPanel to restore layout inside ScrollViewer.
- Fix: Ensured Cards collection is updated on the UI thread to prevent rendering glitches.
<!-- patch 0.5.1a23 applied -->
## 0.5.1a24
- Fix: Serialized library loading with SemaphoreSlim to prevent concurrent reloads from overwriting Cards.
- Fix: Disabled horizontal scrolling in LibraryView to allow WrapPanel to measure correctly.
- Fix: Removed redundant OnTagSelectionChanged handler.
<!-- patch 0.5.1a24 applied -->
## 0.5.1a25
- Fix: Restored broken files from 0.5.1a24 and reapplied ScrollViewer and Semaphore fixes using exact string replacements.
<!-- patch 0.5.1a25 applied -->
## 0.5.1a26
- Fix: Forced entire Cards collection replacement to guarantee UI redraw on initial load.
- Fix: Added exception logging for preview bitmap loading.
<!-- patch 0.5.1a26 applied -->
## 0.5.1a27
- Fix: Restored Cards to a standard get-only ObservableCollection.
- Fix: Removed complex Dispatcher.InvokeAsync and collection replacement logic from ReloadModelsCoreAsync. Cards are now populated directly, ensuring UI reacts instantly.
<!-- patch 0.5.1a27 applied -->
## 0.5.1a28
- UI: Reduced card margins (8,8,8,28 -> 6,6,6,20) and shadow blur to increase grid density while keeping soft shadows visible.
<!-- patch 0.5.1a28 applied -->
## 0.5.1a29
- UI: Replaced Unicode status icons with native vector StreamGeometry (Clock, 3D Printer, Brush).
<!-- patch 0.5.1a29 applied -->
## 0.5.1a30
- Fix: Properly injected StreamGeometry icons into the root ResourceDictionary to fix AVLN3000.
- Clean: Removed unused _disposed field from LibraryViewModel to clear CS0169 warning.
<!-- patch 0.5.1a30 applied -->
## 0.5.1a31
- Fix: Icons injected strictly after ThemeDictionaries, resolving AVLN3000.
<!-- patch 0.5.1a31 applied -->
## 0.5.1a32
- Fix: Fully restored App.axaml from 0.5.1a28 working state and cleanly injected StreamGeometry icons.
<!-- patch 0.5.1a32 applied -->
## 0.5.1a33
- Data: Added ile_hash column to ModelFile and Migration_0004.
- Scanner: Compute SHA-256 hash for added or updated files.
- Repository: Save and load file hashes.
<!-- patch 0.5.1a33 applied -->
## 0.5.1a34
- Fix: Prevented IndexOutOfRangeException in ModelFileRepository.Map when file_hash column is missing.
<!-- patch 0.5.1a34 applied -->
## 0.5.1a35
- Data: Registered Migration_0004_ModelFile_Hash to enable ile_hash column creation.
<!-- patch 0.5.1a35 applied -->
## 0.5.1a38
- Feature: Implemented duplicate detection based on file hash.
- UI: Added "Find duplicates" button to library toolbar.
<!-- patch 0.5.1a38 applied -->
## 0.5.1a39
- Docs: Updated HANDOFF.md with post-release v0.1.1 state (UI Soft Glass, architecture fixes, duplicate detection, known issues).
<!-- patch 0.5.1a39 applied -->
## 0.5.2a - Smart Collections (backend plumbing)

- Added SmartCollectionFilter DTO (MiniCodex.Core.Models).
- Added ICollectionService / CollectionService (save/get/delete smart collections, JSON filter serialization).
- Added ITagService.SetColorAsync + implementation in TagService.
- Registered CollectionService in AppServices.
- New tests: CollectionServiceTests (5).

<!-- patch 0.5.2a applied -->

## 0.5.2b - Smart Collections + Tag color (ViewModels)

- CollectionRow (MiniCodex.App.ViewModels) wraps Collection + deserialized SmartCollectionFilter.
- TagNodeViewModel: Color, ColorBrush, HasColor, Palette (8 swatches), SetColorCommand, ClearColorCommand, OnColorChange callback.
- LibraryViewModel: Collections collection, SelectedCollection, SaveCurrentFilterAsCollectionCommand, DeleteCollectionCommand, ApplyCollectionAsync, ChangeTagColorAsync, LoadCollectionsAsync.
- LibraryViewModel ctor gains 7th optional ICollectionService parameter.
- MainWindowViewModel passes AppServices.CollectionService.

<!-- patch 0.5.2b applied -->

## 0.5.2c - Smart Collections + Tag color (UI)

- LibraryView.axaml: Collections section (header + delete button + ListBox) under the tag tree; per-tag color dot + context menu with 8 swatches + Clear in TreeDataTemplate; "Save filter" button in toolbar.
- TagNodeViewModel: added ClearColorLabel.
- lang/en.json + lang/ru.json: 5 new keys (CollectionsHeader, SaveFilterButton, SaveFilterEmpty, DeleteCollection, ClearColor).

<!-- patch 0.5.2c applied -->

## 0.5.2d - Save Filter dialog + HANDOFF sync

- LibraryViewModel: ShowSaveFilterDialog, NewCollectionName, SaveFilterDialog{Title,Placeholder,SaveText,CancelText}, OpenSaveFilterDialog, ConfirmSaveFilterAsync, CancelSaveFilter, ConfirmSaveFilterCommand, CancelSaveFilterCommand. SaveCurrentFilterAsCollectionCommand now opens the dialog instead of saving with placeholder name.
- LibraryView.axaml: modal overlay dialog (name + Save/Cancel) matching the ShowScanWarning style.
- lang/en.json + lang/ru.json: SaveFilterDialog block (4 keys each).
- HANDOFF.md: added lesson 11 (String.Split pitfall), added section 19 (0.5.2 series state).

<!-- patch 0.5.2d applied -->

## 0.5.3a - Tag rename/delete (backend)

- ITagService: added RenameAsync, DeleteAsync.
- TagService: implemented RenameAsync (trim, no-op on empty name/id), DeleteAsync (removes ModelTag associations first, then tag).
- IModelTagRepository: added RemoveAllForTagAsync.
- ModelTagRepository: implemented RemoveAllForTagAsync (DELETE FROM ModelTag WHERE tag_id = $t).
- New tests: TagCrudTests (5) - rename update, empty name/id no-op, delete with association cleanup, empty id no-op.

<!-- patch 0.5.3a applied -->

## 0.5.3a.1 - test-only fix

- TagCrudTests.DeleteAsync_RemovesTagAndAssociations: seed real Model rows via ModelRepository.UpsertAsync before ModelTag.AddAsync. Root cause: SqliteConnectionFactory.OpenAsync issues PRAGMA foreign_keys = ON, so inserting ModelTag for a non-existent model id violated the FK on ModelTag.model_id -> Model.id. Production code unchanged.

<!-- patch 0.5.3a.1 applied -->

## 0.5.3b - Tag rename/delete UI

- TagNodeViewModel: OnRename/OnDelete callbacks, RenameCommand/DeleteCommand (CanExecute=false for Id==""), RenameLabel/DeleteLabel, RefreshLocalized() (fixes stale ClearColorLabel/RenameLabel/DeleteLabel after language switch).
- LibraryViewModel: 6 new fields (dialog state + targets), 9 computed properties, 4 commands (Confirm/Cancel x Rename/Delete), 4 private methods (Open/Confirm x Rename/Delete), wire OnRename/OnDelete in LoadTagsAsync, RefreshLocalized for all TagNodeViewModel nodes. After delete: if SelectedTag was null, falls back to first (All models).
- LibraryView.axaml: 2 MenuItem (Rename, Delete) in TreeDataTemplate ContextMenu; 2 overlay dialogs (Rename styled like SaveFilter, Delete with red confirm button like ScanWarning).
- lang/en.json + lang/ru.json: 10 keys (TagContextMenu.Rename/Delete, RenameTagDialog.{Title,Placeholder,Save,Cancel}, DeleteTagDialog.{Title,Message,Delete,Cancel}). Indent normalized on 5 keys from 0.5.2c (36/40 -> 20/24).

<!-- patch 0.5.3b applied -->

## 0.5.3b.1 - Tag UI polish

- LibraryView.axaml: ContextMenu moved from TextBlock to root Grid + added HorizontalContentAlignment=Stretch style for TreeViewItem. Now right-click works anywhere on the tag row.
- LibraryView.axaml: color swatches use Border (16x16, CornerRadius=8) instead of hex code strings.

<!-- patch 0.5.3b.1 applied -->

## 0.5.3b.2 - Fix TreeViewItem style

- LibraryView.axaml: TreeViewItem does not have HorizontalContentAlignment in Avalonia 11. Replaced with Style Selector="TreeViewItem /template/ ContentPresenter#PART_HeaderPresenter" and both HorizontalAlignment and HorizontalContentAlignment set to Stretch.
- This makes the whole tag row stretch, so ContextMenu opens on right-click anywhere on the highlighted row.

<!-- patch 0.5.3b.2 applied -->

## 0.5.3b.3 - Enter/Esc in dialogs

- LibraryView.axaml: added IsDefault="True" / IsCancel="True" to all four dialog buttons (ScanWarning, SaveFilter, RenameTag, DeleteTag).
- Enter (Key.Return) triggers the default action (Save/Confirm/Continue).
- Esc (Key.Escape) triggers the cancel action.

<!-- patch 0.5.3b.3 applied -->

## 0.5.3b.4 - KeyBindings for Rename Tag dialog

- LibraryView.axaml: added Panel.KeyBindings with Gesture="Enter" -> ConfirmRenameTagCommand and Gesture="Escape" -> CancelRenameTagCommand.
- Rationale: Button.IsDefault/IsCancel in Avalonia stops working when focus is inside a TextBox. KeyBindings are handled at the root level and work regardless of focused control.

<!-- patch 0.5.3b.4 applied -->

## 0.5.3c - Custom Hex Color Picker

- TagNodeViewModel: CustomColorCommand, CustomColorLabel, OnCustomColor callback.
- LibraryViewModel: ShowColorPickerDialog, NewTagColor, ColorPreviewBrush, 4 computed strings, 2 commands, 3 methods (Open/Confirm/Cancel), wire in LoadTagsAsync.
- LibraryView.axaml: Custom Color... menu item, ColorPicker overlay (TextBox + preview), KeyBindings for Enter/Esc.
- lang: TagContextMenu.CustomColor, ColorPickerDialog.* keys.

<!-- patch 0.5.3c applied -->


## 0.5.6a.1 - Associated files (backend + ViewModels)

- AssetRowViewModel: callbacks for open/open-external/open-in-explorer/copy-path/replace; IsImage/IsDocument/IsProfile/AssetIconGlyph/FileSizeText/PathText; FullBitmap + LoadFullBitmapAsync(cap); ClearFullBitmap.
- ModelCardPageViewModel: OtherAssets + HasOtherAssets; fullscreen state + navigation; OpenExternalAsync/OpenInExplorerAsync/CopyPathAsync; remove-confirm dialog; ReplaceRequested + ReplaceAssetAsync.
- AssetService.ImportAsync: dedup by original basename (idempotent, no schema change).
- lang/en.json: Card.Asset.* block.
- XAML wiring deferred to 0.5.6a.2.
<!-- patch 0.5.6a.1 applied -->

## 0.5.6a.1b - Fix attempt for 0.5.6a.1 (did not apply)

- Intended to fix AssetService.cs and ru.json; not applied (patch file was empty at run time, zero log output).
<!-- patch 0.5.6a.1b applied -->

## 0.5.6a.1c - Fix for 0.5.6a.1 / 0.5.6a.1b

- AssetService.cs rebuilt from pristine 0.5.6a.1 backup; dedup block applied via single-quoted here-string (no \"). Post-write verification passed (no backslash-quote, dedup Log line present, File.Copy count == 1).
- lang/ru.json: Card.Asset block inserted using ASCII anchors (AssetType / Status / },) + \uXXXX escapes decoded via MatchEvaluator. Verified with ConvertFrom-Json.
- docs/HANDOFF.md: added sections 10.6 (patch output format; patch dir MUST equal version string), 10.7 (\" escaping lesson), 10.8 (Cyrillic in .ps1 without BOM).
<!-- patch 0.5.6a.1c applied -->

## 0.5.6a.1d - Compile fix for 0.5.6a.1

- ModelCardPageViewModel._fullScreenList: IReadOnlyList<AssetRowViewModel> -> List<AssetRowViewModel>. IReadOnlyList<T> has no IndexOf; List<T> does. Initializers (field + CloseFullScreen) updated to new List<...>(). Behavior unchanged.
<!-- patch 0.5.6a.1d applied -->

## 0.5.6a.2 - Associated files (UI)

- ModelCardView.axaml: fullscreen overlay (Border #E0000000, Focusable Grid with KeyBindings for Escape/Left/Right, Image Stretch=Uniform); content grid hidden when IsFullScreenOpen (prevents Skia 3D viewer overlaying the popup).
- ModelCardView.axaml: ContextMenu on every thumbnail (Reference/Photo/Other) - Open (full screen), Open with default viewer, Open in Explorer, Copy path, Replace..., Remove.
- ModelCardView.axaml: third "Other" section (render/document/profile) collapsed when empty; thumbnails 128x128 with icon fallback (AssetIconGlyph) and filename overlay.
- ModelCardView.axaml.cs: ReplaceRequested handler (file picker -> vm.ReplaceAssetAsync); IsFullScreenOpen -> focus FullScreenGrid (guarantees overlay KeyBindings fire).
- AssetRowViewModel.cs: 6 label properties (ContextOpenText/ContextOpenExternalText/ContextOpenInExplorerText/ContextCopyPathText/ContextReplaceText/ContextRemoveText) bound from ContextMenu items.
<!-- patch 0.5.6a.2 applied -->

## 0.5.6a.2b - UI fixes for 0.5.6a.2

- ModelCardView.axaml: PointerPressed on every thumbnail Border -> left-click opens fullscreen (ignores clicks on the small X Button and right-clicks).
- ModelCardView.axaml: added remove-asset confirmation overlay (layer 3, topmost). Previously ShowRemoveAssetConfirm state was set in VM but overlay was missing from XAML; X and context-menu Remove now ask for confirmation.
- ModelCardView.axaml.cs: OnThumbnailPointerPressed handler; focus RemoveConfirmGrid on ShowRemoveAssetConfirm=true so Enter/Escape KeyBindings fire.
<!-- patch 0.5.6a.2b applied -->

## 0.5.6a.2c - Double-click to open image

- ModelCardView.axaml.cs: OnThumbnailPointerPressed now requires e.ClickCount == 2. Single-click no longer opens fullscreen; double-click does. The small X Button still works via its own Click handler (it marks the pointer event Handled, our handler bails early). Context menu commands unchanged.
<!-- patch 0.5.6a.2c applied -->

## 0.5.6b.1 - Multi-select (backend + ViewModel)

- ModelCardViewModel: IsSelected bool property with Raise.
- LibraryViewModel: SelectedCards (ObservableCollection), GroupTagCandidates; SelectedCount/HasSelection/IsMultiSelection; OnCardClicked(card, ctrl, shift) public entry point; ClearSelection/SelectAllVisible; RefreshSelectionCollections.
- LibraryViewModel group commands: GroupAddTagCommand (free-text tag name + candidates), GroupRemoveCommand (confirm), GroupCopyPathsCommand (clipboard, one per line), GroupFindDuplicatesCommand (in-place filter by file_hash intersection within selection).
- LibraryViewModel dialog state: ShowGroupTagDialog / GroupTagName / ShowGroupRemoveConfirm / GroupRemoveMessage + 4 confirm/cancel commands.
- Selection reset on ReloadModelsCoreAsync.
- Deferred to 0.5.6c: GroupAddToCollection (requires manual-collection type).
<!-- patch 0.5.6b.1 applied -->

## 0.5.6b.1b - Fix for 0.5.6b.1 STEP 10/11

- 0.5.6b.1 STEP 2-9 (C# ViewModel changes) applied cleanly. STEP 10 (lang/en.json) failed: anchor was normalized to LF while the file uses CRLF, so 0 matches.
- 0.5.6b.1b applies only the lang + CHANGELOG parts using a newline-aware anchor ($nl detected from the file).
- ModelCardViewModel.cs and LibraryViewModel.cs NOT touched by 0.5.6b.1b (verified in STEP 0).
<!-- patch 0.5.6b.1b applied -->

## 0.5.6b.2 - Multi-select (UI)

- ModelCardTile.axaml: amber border (#E67E22, 2px) on IsSelected via Classes.selected style.
- LibraryView.axaml: group toolbar (Row 1) visible when IsMultiSelection; buttons: Add tag / Copy paths / Find duplicates / Remove / Clear.
- LibraryView.axaml: CardsHost Grid wraps ItemsControl and Canvas overlay (SelectionRect for rubber band); PointerPressed/Moved/Released handlers.
- LibraryView.axaml: Esc + Ctrl+A KeyBindings; group dialogs (AutoCompleteBox for tag, red confirm for remove).
- LibraryView.axaml.cs: full click pipeline - plain / Ctrl / Shift click, double-click open (400ms), right-click selection sync, rubber band on empty space with intersection-based selection, Ctrl-held additive mode.
- LibraryViewModel/ModelCardViewModel plumbing: onClick callback, RefreshSelectionCollections public, HasAnyModalOpen guards on ClearSelection/SelectAllVisible, dialog guards in GroupAddTag/GroupRemoveAsync.
- lang/en.json + lang/ru.json: Library.Group.Clear.
<!-- patch 0.5.6b.2 applied -->

## 0.5.6b.2b - Compile fix for 0.5.6b.2

- LibraryView.axaml.cs: added using Avalonia.Controls.Presenters (CS0246 for ContentPresenter). Behavior unchanged.
<!-- patch 0.5.6b.2b applied -->

## 0.5.6c - Tags / Collections polish

- Migration 0005: Collection.color column.
- Entities.Collection: Color string?. ICollectionService.SetColorAsync implemented.
- CollectionRepository: upsert + map color (FieldCount > 4 guard).
- CollectionRow: rewritten with INotifyPropertyChanged, Color, ColorBrush, HasColor, Palette (8 presets), SetColorCommand, ClearColorCommand, OnColorChange callback.
- LibraryViewModel: _tagDirectUsage dict; DeleteTagDialog shows direct vs subtree breakdown; LoadCollectionsAsync wires OnColorChange; ChangeCollectionColorAsync.
- ModelCardPageViewModel: TagCandidates + RefreshTagCandidatesAsync (called in LoadAsync and AddTagAsync).
- LibraryView.axaml: collections ListBox item template gets color dot + context menu (8 preset swatches + Clear color).
- ModelCardView.axaml: New tag TextBox -> AutoCompleteBox (ItemsSource=TagCandidates).
- lang/en.json + lang/ru.json: Library.DeleteTagDialog.Message -> 3-param format.
<!-- patch 0.5.6c applied -->

## 0.5.6c.1 - Fix for 0.5.6c

- STEP 9e detection was too loose (matched lambda reference from STEP 9d). ChangeCollectionColorAsync method was never inserted; post-write verify aborted at STEP 9 and STEP 10-15 never ran.
- Fix: strict detection, method inserted before ChangeTagColorAsync. STEP 10-15 re-executed.
<!-- patch 0.5.6c.1 applied -->

## 0.5.6c.1b - Fix for 0.5.6c.1 STEP 7

- 0.5.6c.1 STEP 7 failed: base64 anchor for ru.json DeleteTagDialog.Message decoded to ":  <russian>" (missing the "Message" key name) - 0 matches.
- 0.5.6c.1 STEP 2-6 applied cleanly. Not re-touched by this patch.
- 0.5.6c.1b: replaces the DeleteTagDialog.Message line via line-based ASCII anchors (IndexOf "DeleteTagDialog" then "Message"); new line built via [char] codes so .ps1 source stays pure ASCII.
<!-- patch 0.5.6c.1b applied -->

## 0.5.7 - Release prep v0.1.3

- MiniCodex.App.csproj: Version 0.1.2 -> 0.1.3, InformationalVersion 0.1.3.
- CHANGELOG.md: [0.1.3] - 2026-11-15 section (Added/Changed/Fixed).
- docs/HANDOFF.md: Document version 3.0 -> 3.1, current version v0.1.3, features list, migrations 0005_Collection_Color, Collection.color, removed stale deferred items and limitations, resolved open question about "Others" section, rewritten section 13 for v0.1.3 release, appended section 15 (Session 2026-11-15).
<!-- patch 0.5.7 applied -->

## 0.5.8 - Release prep v0.1.3 (docs)

- docs/release-notes-v0.1.3.md: ready-to-paste GitHub Release body.
- docs/RELEASE_CHECKLIST.md: reusable checklist for future releases.
- Pre-flight verification: csproj 0.1.3, CHANGELOG [0.1.3], HANDOFF v3.1, build-release.ps1, docs/screenshots.
- No source code touched. No tests affected.
<!-- patch 0.5.8 applied -->

## 0.5.8b - build-release.ps1 version auto-detect

- Symptom: running build-release.ps1 without -Version used the hardcoded default "0.1.0-alpha", producing dist/MiniCodex-v0.1.0-alpha-win-x64.zip for v0.1.3.
- Fix: $Version default is now ""; if empty, <Version> is parsed from src/MiniCodex.App/MiniCodex.App.csproj. Explicit -Version on the command line still wins.
<!-- patch 0.5.8b applied -->

## 0.5.9a - get-context.ps1 fixes

- Fix 1: rename $matches to $symbolMatches (was colliding with built-in $Matches).
- Fix 2: add -AnchorsPipe parameter (powershell -File does not support arrays).
- Fix 3: add near-miss hints on 0-match in ANCHOR mode.
<!-- patch 0.5.9a applied -->

## 0.5.9a.1 - get-context.ps1 fix (inline if, defensive)

- Fix A: inline if in Symbol mode replaced with explicit $bodyNote.
- Fix B: defensive Probe mode ($lineInfo, $color explicit; $badCount via -f format).
<!-- patch 0.5.9a.1 applied -->

## 0.5.9a.2.3 - get-context.ps1 param rename (complete)

- Rename -Anchor to -Exact (eliminates PS 5.1 prefix ambiguity with -Anchors).
- Rename all 3 ParameterSetName='Anchor' to 'Exact' (was: only 1 replaced in .2.1/.2.2).
- Remove Mandatory=$true from [switch]$Probe.
- Docs: best-effort try/catch, no functional impact on failure.
<!-- patch 0.5.9a.2.3 applied -->

## 0.5.9b - get-context.ps1 full rewrite

- Full atomic rewrite (WriteAllText, not Replace-Exact chains).
- Removed all ParameterSets: -Anchor/-Anchors/-AnchorsPipe/-AnchorsFile ambiguity eliminated.
- Single param block: -Exact [string], -Symbol [string], -Probe [switch]. Mode checked at runtime.
- All PS 5.1 prefix-matching and Mandatory-binding quirks avoided.
- Fixes: 0.5.9a.2, 0.5.9a.2.1, 0.5.9a.2.2, 0.5.9a.2.3 (all superseded by this rewrite).
<!-- patch 0.5.9b applied -->

## 0.5.9c.1 - PATCH_FORMAT v1.2 fix

- Fix A21: 0.5.9c lost append (AppendAllText followed by WriteAllText with stale in-memory copy).
- PATCH_FORMAT.md: header 1.2 + date 2026-11-19; sections 9-11 applied via single WriteAllText.
- Added R16 (smoke-test before delivery), R17 (change approach on 3rd fix).
- Added A16-A21 (ParameterSets+Mandatory+prefix, 3+ fix-patches, System.Collections.Hashtable collision, inline if, cyrillic in PATCH_FORMAT edit, AppendAllText+WriteAllText race).
- PATCH_TEMPLATE.ps1: confirmed 4 helpers (from 0.5.9c).
<!-- patch 0.5.9c.1 applied -->

## 0.5.10 - Session closed (P0 complete)

- docs/HANDOFF.md verified (7 sections, all tool/rule references, English).
- docs/context/HANDOFF_PACK.md + symbols.json present.
- All 5 P0 tools delivered: accept-patch, PATCH_FORMAT v1.2, PATCH_TEMPLATE, handoff-pack, get-context.
- Session metrics: 9 patches, fix-rate 78% (pilot), 0 manual .ps1 edits.
- Next session: P1 (Test-Patch.ps1, apply-diff.ps1), P2 (build-watch, metrics).
<!-- patch 0.5.10 applied -->

<!-- patch 0.7.0a.2 applied -->

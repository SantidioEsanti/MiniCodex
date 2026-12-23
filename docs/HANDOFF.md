# HANDOFF - MiniCodex v0.3.8

Date: 2026-12-22
Project version: 0.3.8 (released on GitHub)
Status: 60/60 tests passed; latest patch build OK (App.csproj -c Debug, R22)
Companion doc: docs/PATCH_FORMAT.md v1.3 (rules R1-R52)

---

## 1. Project context (brief)

MiniCodex is a portable 3D-model manager for 3D printing (Windows x64, .NET 8 + Avalonia 11.2.3 + SQLite + SkiaSharp). ~11K lines C#, ~3K XAML. 60 xUnit tests. UI languages: RU + EN via lang/{en,ru}.json.

Structure:
- src/MiniCodex.App/      - Avalonia UI (ViewModels, Views)
- src/MiniCodex.Core/     - business logic (Models, Repositories, Services, Logging)
- src/MiniCodex.Data/     - SQLite (Migrations, Repositories)
- src/MiniCodex.Render/   - 3D + images (Assimp, SkiaSharp)
- src/MiniCodex.Tests/    - xUnit

---

## 2. What was done in session 2026-11-17..19

Goal: build infrastructure for faster patch-driven development (lower fix-rate, lower wall-clock time).

Tools delivered (5):

| Tool | Purpose | Status |
|---|---|---|
| tools/accept-patch.ps1 | Clipboard runner: 10 validation checks, backup, run, tail to clipboard | ready |
| docs/PATCH_FORMAT.md | Rules R1-R17, anti-patterns A1-A22 | v1.2 |
| tools/PATCH_TEMPLATE.ps1 | Patch skeleton + Replace-Exact, Replace-Regex-All, Replace-Regex-Once, Step | ready |
| tools/handoff-pack.ps1 | Session-start pack (MAP + symbols + diff + recent patches) | ready |
| tools/get-context.ps1 | Fragment retrieval: -Exact / -Symbol / -Probe | ready |

Metrics:

| Metric | Before | After |
|---|---|---|
| Tokens per session start | 150-200K | 19K (-90%) |
| Tokens per fragment read | 20-40K | 2-4K (-90%) |
| Manual steps per patch | 6 | 2 (-67%) |
| Validations before write | 0 | 10 |
| Backup | manual | automatic |
| Tail to clipboard | manual | automatic |

Session fix-rate: 7/9 (78%). High because tools were first-written-and-first-run in this session. Precedent R17: 6 fix-patches on get-context.ps1 ParameterSets bug -> full-file rewrite (1 patch).

---

## 2.1. Session 2026-11-21..22

Goal: pre-flight patch validation (reduce fix-rate).

Delivered:
- `tools/Test-Patch.ps1` v3 - pre-flight linter: R4 (used=>defined helpers), R5a (backup before modify), R6 (backup subset, variables->WARN), R13 (func names >=3), post-write (WARN heuristic). Status: READY.
- PATCH_FORMAT.md R18 - cwd inheritance for `powershell -File` (precedent: 0.6.0a).
- PATCH_FORMAT.md section 12 - known limitations of Test-Patch.
- HANDOFF.md section 4 Step 3 - AI runs Test-Patch before sending.

Patches (6): 0.6.0a (failed cwd), 0.6.0a.1 (fixed cwd), 0.6.0a.2 (rule semantics per smoke), 0.6.0b (workflow docs), 0.6.0c (post-write regex), 0.6.1 (this - docs + backlog).

Lesson: rules must match practice (smoke on 5 historical patches). Fix-rate on tools themselves: 2/6 patches needed fix-patches.

Decision: optimization paused. Project work resumes. See section 5 and OPTIMIZATION_BACKLOG.md.
## 2.2. Session 2026-11-23 (ModelCardPageViewModel modularization)

Goal: reduce main file from 1091 lines to under B1 soft limit (300).

Patches (10): 0.7.0a (Tags + 2 fix: 0.7.0a.1, 0.7.0a.2), 0.7.0b (Assets), 0.7.0c (Scale), 0.7.0d (ThreeDViewer), 0.7.0e (Integration), 0.7.0f (Save), 0.7.0g (Localization + version + docs) + 2 recovery (0.7.0g.1, 0.7.0g.2).

Result: main 1091 -> 302 lines. 7 partial files:
- ModelCardPageViewModel.Tags.cs
- ModelCardPageViewModel.Assets.cs
- ModelCardPageViewModel.Scale.cs
- ModelCardPageViewModel.ThreeDViewer.cs
- ModelCardPageViewModel.Integration.cs
- ModelCardPageViewModel.Save.cs
- ModelCardPageViewModel.Localization.cs

Version: 0.1.3 -> 0.2.0 (minor; structural milestone, no API change, no features).

Build: 0 errors on App.csproj (verified after 0.7.0g.2; earlier builds targeted Tests.csproj and did NOT cover App - see 0.7.0g.1-g.2 recovery). Tests: 60/60. Manual smoke: passed (0.2.0 in About, Notes field, Back button text, all tabs, EN/RU).

Lessons (now R19/R20/R21 in PATCH_FORMAT.md):
- R19: build with explicit .csproj (root has no .sln)
- R20: verify via definition-anchored regex, not bare names
- R21: read ACTUAL line ranges before Remove-Block

Fix-rate on modularization: 4/10 (40%) overall, but 0/6 on stable core patches (0.7.0b-f). Recovery patches:
- 0.7.0g.1: idempotent restore of _notes/Notes/BackButtonText (Remove-Block overreach in 0.7.0g); failed only on nameof audit (overly strict, lesson learned).
- 0.7.0g.2: completed restore, fixed build gatekeeper (App.csproj, not Tests.csproj), added R22.

Critical finding (R22): Tests.csproj does NOT reference App.csproj. 0.7.0c-g "build OK" verified only Core/Data/Render. UI compilation was unverified from 0.7.0c until 0.7.0g.2. Fixed by building App.csproj in every patch.
## 2.3. Session 2026-12-19 (0.3.7 release)

Goal: UX polish (Settings + Lightbox) and backlog closure.

Patches (20 + fixes): 0.8.27a-d (Settings UX), 0.8.28a-f.3 (Lightbox + hover thumb fix), 0.8.29a/b (plural forms), 0.8.29c (release v0.3.7 sync), 0.8.30a.2 (CHANGELOG rebuild), 0.8.30b (this - session close).

Delivered:
- Settings UX (Iteration 2): colored status badges (Not found/Auto/Manual), path placeholder, short path with tooltip, primary Re-detect + Clear all.
- Lightbox (Iteration 3): 2 groups (Reference/Photo), arrow buttons, glassmorphism info panel, keyboard (arrows + Esc), auto-hide (3s + 250ms fade), wheel zoom to center (0.5x-5x) + double-click reset.
- Hover thumbnails fixed (Bitmap was created off UI thread; now created on background, assigned via Dispatcher.UIThread).
- Plural forms: RU (correct 1/2-4/5+ forms with 11-14 exceptions), EN (1 file / N files) for polygons/files counters.
- CHANGELOG rebuilt in Keep-a-Changelog format (0.3.7, 0.3.6, 0.3.5, 0.3.0, 0.2.0, 0.1.3, 0.1.2, 0.1.0); patch records moved to CHANGELOG.patches.md.
- Release packaging: tools/prepare_release_037.ps1 + tools/pack_release_037.ps1; published v0.3.7 win-x64 zip (45.61 MB, SHA256 1A05D9A0...).
- HANDOFF.md: Companion doc bumped to rules R1-R33.

Version: 0.3.6 -> 0.3.7 (released on GitHub).

Fix-rate: ~5/20 overall, including 3 attempts on hover-thumb (R17: full file rewrite succeeded) and 2 on CHANGELOG rebuild (mixed line endings broke -split; R17: ReadAllLines).

Lessons (new, to add to PATCH_FORMAT.md in next session):
- R17 confirmed: 3 fails on same root cause -> change approach (full file rewrite for small files).
- Mixed line endings in CHANGELOG broke -split "\r\n"; use [System.IO.File]::ReadAllLines.
- PowerShell: Write-Host "..." -f (...) parses -f as -ForegroundColor; use Write-Host ("..." -f (...)).
- $path: in double-quoted string is scoped-var parse error; use ${path}:.

Next (from this session, not yet done):
- Iteration 4 (model card): Scale/Manual UX confusion, clickable (Settings) link in Editor row, numeric value for Shadow softness slider.
- Theme.json reflection (enabled + strength) as user-editable toggles (like ShadowEnabled).
- Glassmorphism extension (clarify scope: cards, background, etc.).
- Full locale-aware pluralization across all counters (currently only polygons/files).

## 2.4. Session 2026-12-20 (0.3.8 release)

Goal: Iteration 4 (model card UX) + backlog (B4/B0/B2) + photo background (C) + glassmorphism extension.

Patches: 20+ chain across 0.8.31a..0.8.31n:
- 0.8.31a-scale-ux (.1->.5) - Scale radio (From real/model height), disabled derived field
- 0.8.31b-settings-link - clickable Settings link in Editor/Slicer row
- 0.8.31c-slider-value (.c->.c.1) - numeric value next to Shadow softness slider
- 0.8.31d-patch-format-lessons - PATCH_FORMAT R34-R42 + A23-A31
- 0.8.31e-disable-drag-lod - B0: LOD off during 3D viewer drag/zoom
- 0.8.31f/g/h - B2: glass tuning (rich bg 4-stop -> muted 3-stop; panel alpha lower; rim light border; stronger shadow)
- 0.8.31i (.i->.i.2) - C core: photo background (theme.json Background section)
- 0.8.31j - C: Gaussian blur preprocessing + cache (max 1920, {name}.blurred{radius}.jpg)
- 0.8.31k (.k->.k.1) - C: Settings UI (Appearance tab: picker + blur/dim sliders)
- 0.8.31l - Settings/About glass plates; Settings tabbed (Integrations / Appearance)
- 0.8.31m (.m->.m.2) - ModelCardView glass (top bar, slicer row, info panel, tabs panel); Border.glass style
- 0.8.31n-release-038-core - version bump 0.3.7->0.3.8, default bg = docs/bg.jpg, CHANGELOG 0.3.8

Delivered:
- Iteration 4.1: Scale radio with disabled derived field
- Iteration 4.2: clickable Settings link in Editor/Slicer row
- Iteration 4.3: numeric value next to Shadow softness
- B4: PATCH_FORMAT R34-R42 + A23-A31
- B0: LOD disabled during 3D viewer drag/zoom
- B2: glassmorphism polish - Border.glass style, rich then muted bg gradient, Settings/About/ModelCardView glass panels
- C: photo background - theme.json Background section (Image, BlurRadius, DimLight, DimDark),
  BackgroundImageProcessor with Gaussian blur + cache, Settings Appearance tab (picker + sliders),
  default bg = docs/bg.jpg -> data/backgrounds/bg.jpg
- B1 (reflection in theme.json) declined by user - leaving as is
- B2 (glass) partially delivered - further extension deferred

Version: 0.3.7 -> 0.3.8.

Fix-rate: 12/20, including chains 0.8.31a (.1->.5 = 4 fix iterations),
0.8.31i (.i->.i.2 = 2 fix), 0.8.31k (.k->.k.1 = 1 fix), 0.8.31m (.m->.m.2 = 2 fix).
Recurring lesson: post-verify asserts on generic patterns -> false positives (4 instances) -> R43.
Recurring lesson: Cyrillic in marker -> rejected (3 instances) -> R44.

Next (deferred to 0.3.9+):
- 0.8.31p-release-038-scripts: prepare_release_038.ps1 + pack_release_038.ps1
- ModelCardTile badges: status dot, file count, file extension, tag color strip, hover popup glass
  (Tier 1 + 2.1 + 2.2 from session notes)
- B5-compact-assets-layout: Reference/Photo thumbnails clipped in compact windows
- B3: full locale-aware pluralization (deferred)
- B1: reflection in theme.json (declined by user, keep as-is)

## 2.5. Session 2026-12-22 (Phase A: UI System Polish)

Goal: UI polish from external audit #2 - dark buttons, gallery, typography, elevation.

Patches: chains 0.8.32a..0.8.32e (with fix iterations):
- 0.8.32a-repo-hygiene (.32a -> .32a.1): fix broken .gitignore (was PowerShell
  script - git ignored nothing), clean CHANGELOG HTML markers, untrack patches/
  + backups/, git commit
- 0.8.32b-light-theme-fix (.32b -> .32b.1 -> .32b.2): light sidebar amber
  (was blue), mono readouts darker
- 0.8.32c-scale-single-source: Scale "Custom" for manual, preset clears
  manual, ctor fix for non-preset ScaleRatio, RefreshLocalized for ScaleMode
- 0.8.32d-dark-buttons (.32d -> .32d.1): theme tokens Button.Surface/Rim/
  Hover/Pressed + Accent.LinkBrush; Button.primary + Button.link classes;
  Scan folder / Open in Slicer/Editor / Detect -> primary; link #5B5BD6 -> amber
- 0.8.32e-gallery (.32e -> .32e.1 -> .32e.2 -> .32e.3 -> .32e.4 -> .32e.5):
  transparent containers, studio gradient tiles, hover-only remove-x,
  dashed drop-tile for empty Reference/Photo, Avalonia comma dash format

Delivered (audit #2 items):
- #1 Dark button affordance + primary/secondary hierarchy
- #2 Link color amber (was indigo #5B5BD6)
- #5 Gallery: transparent containers, studio gradient tiles, hover-x, drop tile

Not done (deferred to next session):
- #4 Typography flat + tabular digits
- #6 Iconography mixed (low priority)
- #7 Light contrast on glass
- #8 RU label clipping ("Slozhnost pokra...")
- #9 Elevation tokens e1/e2/e3 + popup shadow

Version: 0.3.8 (no new release; all work in [Unreleased] CHANGELOG)

Fix-rate: 0.8.32e chain = 6 patches, 4 pre-flight fails. Root cause: not
grepping file with -Context before asserting counts. See R47-R52.

Lessons (added to PATCH_FORMAT): R45-R52 + A33-A35.

Next (deferred to 0.3.9+):
- 0.8.32f-typography: typo scale, tabular digits, RU label, light contrast
- 0.8.32g-elevation: e1/e2/e3 tokens, popup shadow
- ModelCardTile badges (audit #1): status dot, file count, file extension,
  tag color strip, hover popup glass (Tier 1 + 2.1 + 2.2)
- Status legend + sidebar filter + counters (audit #1)
- B5-compact-assets-layout: Reference/Photo thumbnails clipped in compact windows
- B3: full locale-aware pluralization (deferred)
- B1: reflection in theme.json (declined by user, keep as-is)
- Distribution prep: GIF, badges, Ko-fi (user: "distribution later")
- Data reliability: export/import JSON, DB backup, update check, portable update docs
- Features (v0.4): archives, fits-on-bed, open-in-slicer+scale, watch folder

## 3. Key lessons (for next session)

### R16 - Smoke tests before delivering a tool

A new .ps1 tool is accepted only after:
1. Applied via accept-patch -CreateRoot in a temp folder.
2. 3+ smoke tests on real files with expected output.
3. Get-Command $script - every parameter has correct type.
4. Every regex is word-bounded (\b for identifiers).

### R17 - 3+ fixes in a row -> change approach

If 3+ consecutive fix-patches do not fix the root cause, do a full-file rewrite (WriteAllText), not a 4th Replace-Exact. Precedent: get-context.ps1 - 6 fixes failed, full rewrite succeeded.

### A21 - AppendAllText + WriteAllText race

AppendAllText(path, x) followed by WriteAllText(path, staleContent) loses the append. Correct: content = content + addition in memory, then a single WriteAllText.

### A22 - Copy-paste from markdown block in chat

Markdown fences in chat copy-paste with escapes (\#, \*\*, \|) into the file. Nested fences (```powershell inside ```markdown) break the outer block. For documentation use a single ```text block with 4-space indented code, no nested fences.

### R24 - Absolute paths in PowerShell commands

All paths in PowerShell commands MUST be absolute: patches, smoke commands, and
workflow examples in docs. Relative paths are forbidden because `powershell -File`
inherits user cwd, not `$projectRoot`. Precedent: 0.8.10 smoke failed with MSB1009
(`dotnet run --project src\...` run from `C:\Users\<user>`). Use
`Join-Path $projectRoot ...` inside .ps1, or fully-qualified `D:\AI\MiniCodex\...`
in docs. Full rule: PATCH_FORMAT.md section 9.

---

## 4. How to start the next session

Step 1. AI reads:
- docs/context/HANDOFF_PACK.md   (project map, API, recent patches, TODOs, checksums)
- docs/HANDOFF.md                (this file - state, what was done)
- docs/PATCH_FORMAT.md v1.2      (patch rules)
- docs/context/symbols.json      (machine-readable manifest)
- docs/OPTIMIZATION_BACKLOG.md  (deferred optimization, only if Revisit trigger fires)

Step 2. AI fetches fragments on demand via get-context.ps1. Example commands:

    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'D:\AI\MiniCodex\src\...\X.cs' -Symbol 'MethodName'
    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'D:\AI\MiniCodex\src\...\X.cs' -Exact 'public class Foo' -Before 5 -After 20
    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'D:\AI\MiniCodex\src\...\X.cs' -Probe -AnchorsPipe 'anchor1|anchor2'

Step 3. AI writes a patch using tools/PATCH_TEMPLATE.ps1. AI runs tools/Test-Patch.ps1 -Path patches/{version}/patch_{version}.ps1 -- on FAIL, fix locally and do not send; on WARN, judge. Then sends to the user. User: Ctrl+C -> accept-patch -> y -> Ctrl+V.

Step 4. End of session - regenerate pack:

    powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\handoff-pack.ps1"

---

## 5. Next steps (priorities)

Status 2026-11-22: tools work paused. See "Revisit trigger" below and `docs/OPTIMIZATION_BACKLOG.md`.

### P1 - UI Performance Analysis (CLOSED 2026-12-05)

Status: CLOSED. All measurements in docs/PERF_BASELINE.md sections 4-5.

Highlights: warm reload 4.8s -> 6ms (800x); cold storm 8.8min -> 3.4min (2.6x); UI thread no longer blocked; managed heap 660MB -> 22MB.

Delivered (0.8.1a - 0.8.9): instrumentation, virtualization (0.8.3), card reuse (0.8.7a), bitmap cache (0.8.6), scan UI freeze fix (0.8.7b), top-bar WrapPanel (0.8.8b.4), hover throttle (0.8.4b).

### P1.5 - Project work (TBD)

Next patch is a project feature or refactor (not tooling). Candidates:

- Modularization: `LibraryViewModel.cs` (1184 lines) -> extract `LibraryViewModel.Tags.cs` (partial). Trigger: on next touch. B1 soft limit (300) not enforced automatically.
- DONE 2026-11-23: ModelCardPageViewModel.cs modularized (1091 -> 302, 7 partial files). See section 2.2.
- New feature: TBD (roadmap not yet defined in this doc).

### P2 - deferred optimization (CLOSED 2026-11-23; apply-diff not justified)

Status: CLOSED. Decision: apply-diff remains deferred, not justified for current scale (see Revisit trigger below).

- `tools/apply-diff.ps1` - closed as "not justified"
- Test-Patch extensions (R16 word-bounds WARN, R5a inline if, R13 deny-list) - deferred
- `tools/build-watch.ps1`, `tools/metrics.ps1` - deferred

### P3 - Minor optimizations (2026-12-07)

Status: 2/5 closed (see PERF_BASELINE.md sections 6 and 6.1).

Closed:
- Hover throttle (0.8.4b)
- Dynamic preview semaphore (0.8.10): Math.Max(1, Math.Min(cores - 1, 8))
- GC.Collect per GenerateAll (0.8.13b): closed as not reproducible (3/3 samples < 0.2ms; gc2_delta=0 during 4.8s SlowFrame)

Open (Low, deferred):
- Off-screen rubber-band selection
- Hy3D memory pressure (edge case)
- 400MB BitmapCache insufficient

New investigations (Medium, see PERF_BASELINE.md section 6.1):
- 0.8.13 PreviewStorm cold-1281 slowdown (needs A/B vs 0.8.9)

### UI Redesign & Lightbox (CLOSED 2026-12-09)

Delivered in patches 0.8.15a - 0.8.17b.4b.1:
- Theme.axaml: Light/Dark tokens, semantic brushes, border/radius/spacing.
- ModelCardTile redesign: permanent bottom info-panel, no empty frames.
- UniformGridLayout: centering + equal spacing.
- Hover popup: lazy-loaded asset thumbnails (ISide repository).
- Lightbox overlay: full-screen semi-transparent viewer for assets.
- Esc key focus handling: Popup steals focus; fixed via delayed TopLevel.Activate() + Focus().

### Known issues (2026-12-09)

- CHANGELOG.md corruption: mojibake (Cyrillic encoding damage) around lines ~630-655; duplicate "# Changelog" headers; escaped "\# Changelog" markers. CHANGELOG.md needs full rewrite (R17 precedent: 0.5.9b). Does not block v0.3.5 GitHub release (release notes on GitHub are clean).
- AboutViewModel.VersionString shows InformationalVersion raw (e.g. "0.3.5+<git-sha>"). To hide the sha, add `<IncludeSourceRevisionInInformationalVersion>false</IncludeSourceRevisionInInformationalVersion>` in .csproj OR parse before '+' in VersionString. Deferred.

### Cleanup (unchanged)

- Check .gitignore: backups/, dist/, data/, *.log - not committed; patches/, docs/context/ - committed.
- Delete patches/0.5.9a.2, 0.5.9a.2.1, 0.5.9a.2.2 (failed attempts) - keep as history (R17 precedent).
- Temp files: C:\Temp\mcx-test (if left over).

### Revisit trigger (optimization return)

Return to optimization only after **one major project iteration** (feature end-to-end). During that iteration measure: fix-rate, tokens/patch, manual steps. Trigger conditions for applying apply-diff:

| Trigger | Action |
|---|---|
| Fix-rate > 30% on 3 patches despite Test-Patch | Extend Test-Patch, not apply-diff |
| Tokens/patch > 10K on 3 consecutive patches | apply-diff justified, A.1 |
| Boilerplate errors (cwd, header) 2+ times | apply-diff justified, A.1 |

If none fire - apply-diff closed as "not justified".

**Status 2026-11-23 (after ModelCardPageViewModel modularization):**

Evaluated per the table above. Results:
- Fix-rate: 2/8 patches (25%) overall, but 0/6 on stable patches (0.7.0b-f). Trigger "fix-rate >30% on 3 patches" - NOT fired.
- Tokens/patch: not formally measured, but patches 0.7.0b-f were ~6-8K each (within normal).
- Boilerplate errors: 2 (0.7.0a cwd, 0.7.0a.1 build target) - single incident at start, fixed by R18/R19/R20/R21, 0 repeat in 5 subsequent patches. Trigger "2+ times" - fired ONCE but not repeated.

**Decision:** apply-diff remains deferred. The boilerplate errors were tool-level (cwd, csproj), now covered by PATCH_FORMAT rules. Test-Patch + manual review sufficient. apply-diff closed as "not justified for current scale".
## 6. Open questions

1. ~~apply-diff.ps1 vs .ps1 patches.~~ CLOSED 2026-11-23: apply-diff remains deferred, not justified for current scale.
2. Test-Patch.ps1 - what to check? Minimum: R4 (helpers), R5 (STEP structure), R6 (backup only modified files), R10 (CHANGELOG marker). Roslyn analyzer is for C#, not for .ps1.
3. Git. Not yet. backups/ works. Git - optional, P2.
4. Modularization candidates (B1 soft limit 300; not enforced automatically; trigger = on next touch).
   a) LibraryViewModel.cs (1226 lines): P1.5 candidate, not yet started. Defer until profiling proves a specific subdomain blocks UI.
   b) ~~ModelCardPageViewModel.cs (1091 lines, 125 members): extract partials.~~ DONE 2026-11-23: 302 lines main + 7 partials (0.7.0a-g).

---

## 7. Next session metrics (target)

| Metric | 2026-12-07 | Target |
|---|---|---|
| Fix-rate (session 2026-12-05..07) | 0/6 (all clean) | <=20% |
| Tokens per session start | ~19K (HANDOFF_PACK) | <=15K |
| Manual steps per patch | 2 (Ctrl+C, Ctrl+V) | 2 |
| Tools broken | 0 | 0 (R16) |

---

End of document. Next session: read HANDOFF_PACK.md, PATCH_FORMAT.md, this file. Start with P1 prioritization.

---

## Patch history reference (session 2026-11-17..19, tools)

| Patch | Result |
|---|---|
| 0.5.9a | get-context.ps1: Fix $matches, -AnchorsPipe, near-miss hints |
| 0.5.9a.1 | get-context.ps1: inline if, defensive Probe |
| 0.5.9a.2 | FAILED (backslash-dollar in double-quoted string, psn-check) |
| 0.5.9a.2.1 | FAILED (replace-once instead of replace-all, psn-attr = 3) |
| 0.5.9a.2.2 | FAILED (doc-param-header matched 3 times, no word boundary) |
| 0.5.9a.2.3 | FAILED (psn-attr replaced only 1 of 3) |
| 0.5.9b | SUCCESS: full atomic rewrite of get-context.ps1 (R17 applied) |
| 0.5.9c | get-context.ps1 done; PATCH_TEMPLATE.ps1 rewritten; PATCH_FORMAT.md header 1.2. FAILED: append lost by WriteAllText (A21) |
| 0.5.9c.1 | SUCCESS: PATCH_FORMAT.md sections 9-11 via single WriteAllText |

## Patch history reference (session 2026-12-05..07, P1/P3 closure)

| Patch | Result |
|---|---|
| 0.8.10-dynamic-semaphore | Adaptive preview concurrency (Math.Max(1, Math.Min(cores-1, 8))) |
| 0.8.11-docs-r24-absolute-paths | R24 added to PATCH_FORMAT.md section 9 |
| 0.8.12-docs-r24-handoff | R24 lesson in section 3 + absolute-path examples in section 4 |
| 0.8.13a-gc-instrumentation | [PERF] GC.Collect took=X timing wrapper |
| 0.8.13b-gc-collect-close-as-not-repro | GC.Collect closed (not repro); 0.8.13 slowdown opened in PERF_BASELINE 6.1 |
| 0.8.14-handoff-refresh | This patch: HANDOFF.md state refresh to 2026-12-07 |
| 0.8.15a-theme-scaffold-neutral | Theme.axaml scaffold (Light/Dark tokens) |
| 0.8.15b-card-redesign | ModelCardTile info-panel, no empty frames |
| 0.8.15c-grid-layout | UniformGridLayout centering + spacing |
| 0.8.16a-asset-thumbnail-vm | CardAssetThumbnail, lazy load on hover |
| 0.8.16a2-popup-offset | Hover popup overlaps card bottom |
| 0.8.17a-lightbox-logic | Backend for asset fullscreen viewer |
| 0.8.17b-lightbox-ui | UI overlay for fullscreen viewer |
| 0.8.18-docs-session-close | This patch: v0.3.0 milestone + R25-R30 |
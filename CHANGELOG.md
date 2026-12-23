# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- **Gallery drop tile**: dashed drop zone for empty Reference/Photo sections
  (click or drag-drop).

### Changed
- **Dark theme buttons**: visible surface + rim (was near-invisible on glass).
- **Button hierarchy**: primary amber class (Scan folder, Open in slicer/editor,
  Detect); secondary default; link class for "No editors configured (Settings)"
  (amber, was indigo #5B5BD6).
- **Gallery tiles**: studio gradient background, remove-x hover-only.
- **Light theme**: sidebar selection amber (was blue), mono readouts darker.
- **Scale**: dropdown shows "Custom" for manual input; selecting preset clears
  manual field; preserves manual on non-preset ScaleRatio load; language switch
  updates Scale mode labels.

### Fixed
- **Scale**: ctor loads manual ScaleRatio correctly (was showing first preset).

## [0.3.8] - 2026-12-20

Photo background, glassmorphism polish, and Settings/ModelCard UX.

### Added
- **Photo background**: custom background image via theme.json `Background` section (Image, BlurRadius, DimLight, DimDark). Gaussian blur preprocessing + cache (max 1920, `{name}.blurred{radius}.jpg`, mtime-based invalidation); blur runs once on load, no runtime BlurEffect.
- **Settings UI** (tabbed): Integrations / Appearance tabs. Appearance contains background picker (jpg/png/webp/bmp), blur slider (0..100), dim sliders light/dark (0..1). Autosave (debounced 500ms); picked file copied to `data/backgrounds/bg-{timestamp}.{ext}`.
- **Glassmorphism**: new `Border.glass` style; rich background gradient + rim-light border; glass panels on Settings, About, ModelCardView (top bar, slicer row, info panel, tabs panel).
- **Scale input mode**: radio buttons "From real height" / "From model height" with disabled derived field.
- **Settings link**: "No editors configured (Settings)" and "No slicers configured (Settings)" are now clickable buttons that open Settings.
- **Numeric value** next to Shadow softness slider (F2 format).

### Changed
- **3D viewer**: LOD disabled during drag/zoom - always full resolution + SS=2.
- **Settings / About**: glass plates for readability on photo background; Settings rewritten with tabbed layout.
- **ModelCardView**: top action bar + slicer/editor row wrapped in glass; info panel + tabs panel switched from `elevated` to `glass`; TabControl background transparent.
- **AppBackgroundBrush**: 4-stop rich gradient -> 3-stop muted.

### Fixed
- **Scale**: `ModelHeightMmText` setter now calls `ScheduleSave()`; `OnScaleChanged` is mode-aware.

### Internal
- PATCH_FORMAT.md: added rules **R34-R44** and anti-patterns **A23-A32**.
- Default theme.json ships with `Background.Image = "backgrounds/bg.jpg"` (art from `docs/bg.jpg`).

## [0.3.7] - 2026-12-19

Settings UX polish and Lightbox navigation. Portable-only release (win-x64).

### Added
- **Settings UX** (Iteration 2): colored status badges (Not found / Auto / Manual), path placeholder, short path with tooltip, primary Re-detect + Clear all.
- **Lightbox** (Iteration 3): Reference/Photo groups, arrow navigation, glassmorphism info panel, keyboard (arrows + Esc), auto-hide (3s + 250ms fade), wheel zoom to center (0.5x-5x) + double-click reset.

### Fixed
- Hover thumbnails: empty on card hover (Bitmap created off UI thread).
- RU plural-forms: 1 файл / 2 файла / 5 файлов.
- EN plural-forms: 1 file / N files.

## [0.3.6] - 2026-12-11

Studio UX Update. Portable-only release (win-x64).

### Changed
- Visual polish: diagonal gradients, cyclorama floor, Skia reflections, transparent PNG previews.
- Added `theme.json` with full color customization + `ShadowEnabled` toggle.
- Added `tools/theme-editor.html` (developer-only, not in release binaries).

### Fixed
- Localization of numbers/units, `FindDuplicates` raw key, Skia alpha channel loss.
- Build: disabled NuGetAudit to prevent 150s timeouts on offline NuGet fetch.
- AboutViewModel: removed +<sha> from version display by adding IncludeSourceRevisionInInformationalVersion=false.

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

<!-- patch 0.8.32b-light-theme-fix.1 applied -->

<!-- patch 0.8.32b-light-theme-fix.2 applied -->

<!-- patch 0.8.32c-scale-single-source applied -->

<!-- patch 0.8.32d-dark-buttons.1 applied -->

<!-- patch 0.8.32e-gallery.5 applied -->

<!-- patch 0.8.32f-docs-session-close applied -->

<!-- patch 0.8.30a-changelog-rebuild.2 applied -->

# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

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

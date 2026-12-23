# Patch records (archive)

Historical patch-by-patch records for MiniCodex, extracted from CHANGELOG.md
during patch 0.8.30a-changelog-rebuild (2026-12-19).

The canonical per-patch logs are in `patches/*/patch_*.log`.

---

## 0.3.7-release-sync

### Changed
- Release version 0.3.7 (Settings UX + Lightbox Navigation). Portable-only release (win-x64).
- Settings UX (Iteration 2): colored status badges (Not found/Auto/Manual), path placeholder, short path with tooltip, primary Re-detect + Clear all.
- Lightbox (Iteration 3): Reference/Photo groups, arrow navigation, glassmorphism info panel, keyboard (arrows + Esc), auto-hide (3s + 250ms fade), wheel zoom to center (0.5x-5x) + double-click reset.

### Fixed
- Hover thumbnails: empty on card hover (Bitmap created off UI thread).
- RU plural-forms: 1 файл / 2 файла / 5 файлов.
- EN plural-forms: 1 file / N files.

<!-- patch 0.8.29c-release-v037-sync applied -->

<!-- patch 0.8.29b-en-plural-forms applied -->
## 0.8.29b-en-plural-forms - 2026-12-19

- Backlog: EN singular/plural for polygons/files counters
  - 1 polygon / N polygons
  - 1 file / N files
- ModelCardViewModel: added EN branches in FormatPolygons and FormatFiles
  - Other languages still fall back to lang keys (Loc)

<!-- patch 0.8.29a-ru-plural-forms.1 applied -->
## 0.8.29a-ru-plural-forms.1 - 2026-12-19

- Fix CS1503: _polygonCount is long, not int
  - PluralRu(int n, ...) -> PluralRu(long n, ...)
  - int m10/m100 -> long m10/m100
  - FormatPolygons(int n, ...) -> FormatPolygons(long n, ...)

<!-- patch 0.8.28f-lightbox-zoom.3 applied -->
## 0.8.28f-lightbox-zoom.3 - 2026-12-19

- Fix: zoom-to-center (round 3, R17) - transform-based approaches did not work
  - Removed Viewbox / RenderTransformOrigin / ScaleTransform entirely
  - Code-behind ApplyZoom(): explicit Image.Width/Height = bitmap.PixelSize * fitScale * ZoomLevel
  - Image centered via HorizontalAlignment/VerticalAlignment = Center inside clip slot
  - Subscribed to VM PropertyChanged (LightboxImage, ZoomLevel) -> ApplyZoom
- LibraryView.axaml: LightboxSlot + LightboxImageControl named elements
- LibraryView.Lightbox.cs: full rewrite with ApplyZoom + VM subscription

<!-- patch 0.8.28f-lightbox-zoom.2 applied -->
## 0.8.28f-lightbox-zoom.2 - 2026-12-19

- Fix: zoom-to-center (round 2) - RenderTransformOrigin did not apply on nested Border/Image
  - Replaced inner Border + Image(Stretch=Uniform) with Viewbox(Stretch=Uniform) + Image(Stretch=None)
  - Viewbox bounds = fitted bitmap; RenderTransformOrigin=0.5,0.5 scales from true center
  - Moved PointerWheelChanged/DoubleTapped to outer Border (works over whole slot)

<!-- patch 0.8.28f-lightbox-zoom.1 applied -->
## 0.8.28f-lightbox-zoom.1 - 2026-12-19

- Fix: zoom went from top-left instead of center
  - RenderTransformOrigin on Image ignored (Image bounds = full slot, not visible bitmap)
  - Wrapped Image in centered Border; RenderTransformOrigin + ScaleTransform on wrapper
  - Wrapper bounds = bitmap bounds -> zoom-to-center works

<!-- patch 0.8.28f-lightbox-zoom applied -->
## 0.8.28f-lightbox-zoom - 2026-12-12

- Lightbox (Iteration 3.5): mouse wheel zoom to center + double-click reset
  - Zoom range: 0.5x - 5.0x, step 0.1x per wheel tick
  - Mouse wheel: zoom in/out (to center, RenderTransformOrigin 0.5,0.5)
  - Double-click on image: reset zoom to 1.0
  - Zoom reset on image switch (Next/Prev/Navigate group) + open + close
  - ClipToBounds on host Border (no spill into controls)
- LibraryViewModel: ZoomLevel + ZoomIn/ZoomOut/ResetZoom + Min/Max/Step consts
- LibraryView.Lightbox.cs: OnLightboxPointerWheel + OnLightboxDoubleTapped
- LibraryView.axaml: Image wrapped in ClipToBounds Border + ScaleTransform

<!-- patch 0.8.28e-lightbox-fade applied -->
## 0.8.28e-lightbox-fade - 2026-12-12

- Lightbox (Iteration 3.4): auto-hide controls with fade (250ms)
  - All controls (arrows, panel, close) hidden on open
  - Show on PointerMoved (throttle 100ms)
  - Auto-hide after 3s idle (DispatcherTimer)
  - Fade via Panel.Opacity + DoubleTransition (250ms)
  - IsHitTestVisible tracks visibility to prevent clicking invisible controls
- LibraryViewModel: LightboxControlsOpacity/Visible + ShowLightboxControls + timer
- LibraryView.Lightbox.cs: OnLightboxPointerMoved -> vm.ShowLightboxControls()
- LibraryView.axaml: PointerMoved on LightboxBorder, controls wrapped in Panel

<!-- patch 0.8.28d-lightbox-keyboard applied -->
## 0.8.28d-lightbox-keyboard - 2026-12-12

- Lightbox (Iteration 3.3): keyboard navigation
  - Left/Right: prev/next image within group (PrevImageCommand / NextImageCommand)
  - Up/Down: prev/next group (PrevGroupCommand / NextGroupCommand)
  - Escape: close (already in place since 0.8.17b.1)
- LibraryView.axaml: added 4 KeyBindings to LightboxBorder.KeyBindings

<!-- patch 0.8.28c-lightbox-xaml.1 applied -->
## 0.8.28c-lightbox-xaml.1 - 2026-12-12

- Fix: navigation glyphs in Lightbox shifted down (ContentPresenter baseline)
  - Wrapped each Content string into explicit TextBlock
  - VerticalAlignment=Center + Margin="0,-3,0,0" (chevrons) / "0,-2,0,0" (arrows)

<!-- patch 0.8.28c-lightbox-xaml applied -->
## 0.8.28c-lightbox-xaml - 2026-12-12

- Lightbox (Iteration 3.2): arrows + glassmorphism info panel
  - Left/Right arrows: PrevImageCommand / NextImageCommand (visible if >1 item)
  - Up/Down arrows: PrevGroupCommand / NextGroupCommand (visible if >1 group)
  - Bottom panel: group name + counter + filename + size (semi-transparent)
- LibraryView.axaml: Image margin adjusted to 80,60,80,120 to fit panel

<!-- patch 0.8.28b-lightbox-groups.1 applied -->
## 0.8.28b-lightbox-groups.1 - 2026-12-12

- Fix CS0103 in LibraryViewModel: Loc() helper does not exist in this class
  - Replaced Loc("Card.AssetType.Reference", ...) with App.Loc?.Get(...) ?? ...
  - Replaced Loc("Card.AssetType.Photo", ...) with App.Loc?.Get(...) ?? ...

<!-- patch 0.8.28a-hover-thumb-fix.2 applied -->
## 0.8.28a-hover-thumb-fix.2 - 2026-12-12

- Fix: hover thumbnails rendered empty (Bitmap created off UI thread)
  - CardAssetThumbnail.LoadThumbnailAsync: wrap Thumbnail= in Dispatcher.UIThread.InvokeAsync
  - catch{ } replaced with Log.Exception
- .2: full-file rewrite (R17) - Replace-Exact anchor mismatch (indent 8 vs 4)

<!-- patch 0.8.27d-settings-redetect-clearall applied -->
## 0.8.27d-settings-redetect-clearall - 2026-12-12

- Settings (Iteration 2.4): Re-detect is now primary (accent), added Clear all
  - Re-detect button: Classes="accent" (Fluent primary style)
  - Clear all button: resets all integration path overrides (Slicers + Editors)
- SettingsViewModel: added ClearAllCommand + ClearAllAsync + ClearAllButtonText
- SettingsView.axaml: accent class on Re-detect, new Clear all button
- lang/en.json, lang/ru.json: added Settings.Integrations.ClearAll

<!-- patch 0.8.27c-settings-shortpath applied -->
## 0.8.27c-settings-shortpath - 2026-12-12

- Settings (Iteration 2.3): show executable filename only in Path column
  - Full path available via tooltip (ToolTip.Tip)
  - Empty path still shows localized placeholder (from 0.8.27b)
- IntegrationAppRowViewModel: added PathDisplayName (Path.GetFileName, "" when empty)
- SettingsView.axaml: TextBox Text bound to PathDisplayName, ToolTip.Tip to CurrentPath

<!-- patch 0.8.27b-settings-placeholder.1 applied -->
## 0.8.27b-settings-placeholder.1 - 2026-12-12

- Fix: $path: scoped-variable parse error in Insert-AfterStatusMissing (patch 0.8.27b)
- Same functional change as 0.8.27b (placeholder for empty path fields)

<!-- patch 0.8.27a-settings-badges applied -->
## 0.8.27a-settings-badges - 2026-12-12

- Settings (Iteration 2.1): colored status badges for integrations
  - Not found: red (#E5484D)
  - Auto: green (#30A46C)
  - Manual: indigo (#5B5BD6)
- IntegrationAppRowViewModel: added StatusBrush (IBrush)
- SettingsView.axaml: TextBlock status replaced by Border badge

## 0.3.6-release-sync

### Changed
- Release version 0.3.6 (Studio UX Update). Portable-only release (win-x64).
- Visual polish: diagonal gradients, cyclorama floor, Skia reflections, transparent PNG previews.
- Added `theme.json` with full color customization + `ShadowEnabled` toggle.
- Added `tools/theme-editor.html` (developer-only, not in release binaries).
- Fixed: localization of numbers/units, `FindDuplicates` raw key, Skia alpha channel loss.

<!-- patch 0.3.6-release-sync applied -->

## 0.8.22-docs-session-close-2

- PATCH_FORMAT.md: added rules R31 (convergent-set), R32 (no nested backticks), R33 (NuGetAudit=false).
- Closed out session 2026-12-09 (UI redesign, v0.3.5 release, performance fixes).
<!-- patch 0.8.22-docs-session-close-2 applied -->

## 0.8.23a-loc-card-units - 2026-12-10

### Changed
- ModelFileRowViewModel / ModelCardViewModel: FormatSize now uses localized keys Card.Units.B/KB/MB/GB and App.Loc.GetCulture() for decimal separator.
- PolygonsText / FileCountText now formatted with App.Loc.GetCulture() (comma for en-US, space for ru-RU).
- LocalizationService: added GetCulture() returning en-US or ru-RU based on Current.
- lang/en.json, lang/ru.json: added Card.Units block; Library.Hover.PolygonsFormat / FilesFormat normalized per locale.

<!-- patch 0.8.23a-loc-card-units applied -->

## 0.8.23b-nuget-audit-off - 2026-12-10

### Changed
- Added root Directory.Build.props with <NuGetAudit>false</NuGetAudit>. Disables package vulnerability lookup that produced NU1900 warnings and ~150s timeouts during dotnet run when api.nuget.org was unreachable.
- Extends R33 from patch-build to dev-run (dotnet run without -p:NuGetAudit=false is now fast).

<!-- patch 0.8.23b-nuget-audit-off applied -->

## 0.8.23a.1-loc-card-refresh - 2026-12-10

### Fixed
- ModelCardViewModel.RefreshLocalized did not recompute TotalSizeText / PolygonsText / FileCountText after language switch, so a card hover kept showing numbers formatted for the previous locale (e.g. 4,6 MB / 95 998 when UI showed English).
- Raw values are now cached as _totalSizeBytes / _polygonCount / _fileCount and re-formatted via RecomputeDisplayTexts() on RefreshLocalized.

<!-- patch 0.8.23a.1-loc-card-refresh applied -->

## 0.8.23c-findduplicates-key - 2026-12-10

### Fixed
- Library view: "Find duplicates" button showed raw key `Library.FindDuplicates` because the key was absent from both lang files, and LocalizationService.Get returns the key itself (never null) when not found, so C# null-fallback never fired. Added `Library.FindDuplicates` key to en.json and ru.json.

<!-- patch 0.8.23c-findduplicates-key applied -->

## 0.8.23d-theme-preview-bg - 2026-12-10

### Changed
- Theme.axaml: added Color.CardImageBackground (#1E1E1E) to both Light and Dark ThemeDictionaries; Card.ImageBackground brush now points to it instead of Color.SurfaceMuted.
- Rationale: white STL models were blending into the light SurfaceMuted background. Note: PNG previews are still rendered with an opaque #E0E0E0 background by RenderStyle (MiniCodex.Core); the XAML change becomes visible once the renderer emits transparent/tinted PNGs.

<!-- patch 0.8.23d-theme-preview-bg applied -->

## 0.8.23e-render-style-bg - 2026-12-10

### Changed
- RenderStyle.BackgroundArgb default: 0xFFE0E0E0 -> 0xFF1E1E1E (matches CardImageBackground from Theme.axaml). White STL models now render on a dark background, providing contrast against the card background in both Light and Dark themes.
- PreviewGenerator.RendererVersion: 0.4.5a13 -> 0.4.5a14. Forces regeneration of cached previews so existing PNGs with the old light-grey background are replaced.

### Notes
- Complements 0.8.23d-theme-preview-bg (which set the XAML card-preview background to #1E1E1E). Together they eliminate visible seams between the rendered PNG and the card surface.

<!-- patch 0.8.23e-render-style-bg applied -->

## 0.8.23g-theme-gradient-preview - 2026-12-10

### Changed
- Theme.axaml: Card.ImageBackground is now a LinearGradientBrush (vertical, 0%->100%). Adds studio-light feel and softens the solid dark preview that felt jarring in Light theme.
- Light theme: #606060 -> #303030. Dark theme: #252525 -> #121212. Colors are resource-driven (Color.CardImageBgTop / Color.CardImageBgBottom), editable without rebuild.
- Pairs with 0.8.23f-transparent-previews: gradient is only visible when PNG alpha is present.

### Tuning
- To adjust, edit Color.CardImageBgTop / Color.CardImageBgBottom in Theme.axaml. For a radial spotlight look, replace LinearGradientBrush with RadialGradientBrush (MappingMode=RelativeToBoundingBox, Center/GradientOrigin=50%,45%).

<!-- patch 0.8.23g-theme-gradient-preview applied -->

## 0.8.23f-transparent-previews - 2026-12-10

### Changed
- RenderStyle.BackgroundArgb default: 0xFF1E1E1E -> 0x00000000 (fully transparent). PNG previews now carry an alpha channel; the card-preview background is provided by XAML (Card.ImageBackground resource).
- PreviewGenerator.RendererVersion: 0.4.5a14 -> 0.4.5a15. Forces regeneration so existing opaque PNGs are replaced.

### Notes
- Prepares ground for 0.8.23g-theme-gradient-preview (gradient Card.ImageBackground). Standalone, this patch is visually no-op: Card.ImageBackground is still solid #1E1E1E.

<!-- patch 0.8.23f-transparent-previews applied -->

## 0.8.23f.1-skia-alpha - 2026-12-10

### Fixed
- SkiaPreviewRenderer: supersampling downsample loop lost alpha channel (accA not accumulated, PackPremul defaulted a=255). Transparent backgrounds produced solid-black opaque PNGs. Now accumulates A and passes it to PackPremul, preserving transparency end-to-end.
- PreviewGenerator.RendererVersion: 0.4.5a15 -> 0.4.5a16 (forces regeneration of cached previews written by 0.8.23f, which had black backgrounds).

### After
- Light theme: card preview shows vertical gradient #606060 -> #303030 with the model on top.
- Dark theme: gradient #252525 -> #121212.

<!-- patch 0.8.23f.1-skia-alpha applied -->

## 0.8.24a-radial-warm-cool - 2026-12-10

### Changed
- Theme.axaml: Card.ImageBackground is now a RadialGradientBrush (center 50%,42%, radii 0.85x0.95) instead of LinearGradientBrush. Soft studio-spotlight feel.
- Light theme palette is Warm: #80705E (center) -> #2A2620 (edge).
- Dark theme palette is Cool: #2A3548 (center) -> #0A0E14 (edge).

### Tuning
- Edit Color.CardImageBgTop / Color.CardImageBgBottom in Theme.axaml (4 hex values) for palette tweaks - no rebuild needed.
- Adjust Center/GradientOrigin (currently 50%,42%) to move the bright spot.
- Adjust RadiusX/RadiusY (currently 0.85/0.95) to tighten or spread the falloff.

<!-- patch 0.8.24a-radial-warm-cool applied -->

## 0.8.24a.1-radial-tune - 2026-12-11

### Fixed
- RadialGradientBrush radii were too large (0.85x0.95) relative to the center point (0.5,0.42), causing the entire card to fall into the outer-edge color band and making the spotlight invisible. Reduced to 0.55x0.65 so the bright center is visible.
- Boosted palette contrast: Light top #80705E -> #9C8268, Dark top #2A3548 -> #34435C; bottoms darkened accordingly.

### Notes
- Complements 0.8.24a. Use XAML values to tune further without rebuild.

<!-- patch 0.8.24a.1-radial-tune applied -->

## 0.8.24a.3-linear-warm-cool - 2026-12-11

### Fixed
- Avalonia 11.2.3 RadialGradientBrush does not render Center/Radius as expected (verified: PNGs are alpha-transparent with corner.A=0 and centerA=255, so the XAML background layer is the only unknown; radial showed uniform color, no visible spotlight). Replaced with diagonal LinearGradientBrush (StartPoint=0%,0%, EndPoint=100%,100%). Visual: warm/cool studio-light from top-left, shadow bottom-right.

### Palette retained
- Light (warm): #9C8268 (top-left) -> #241F19 (bottom-right).
- Dark (cool): #34435C (top-left) -> #07090D (bottom-right).

### Notes
- Direction adjustable via StartPoint / EndPoint. For 90-degree vertical: StartPoint=0%,0% EndPoint=0%,100%. For horizontal: 0%,0% -> 100%,0%.
- Palette still 4 hex values in Color.CardImageBgTop / Color.CardImageBgBottom; editable without rebuild.

<!-- patch 0.8.24a.3-linear-warm-cool applied -->

## 0.8.24b-floor-shadow - 2026-12-11

### Changed
- ModelCardTile.axaml: wrapped preview Image in a Grid and added a 50px bottom overlay Border with a vertical LinearGradientBrush (#00000000 -> #55000000). Models now appear to stand on a surface instead of floating in the preview frame.

### Notes
- The overlay is IsHitTestVisible=False, so clicks pass through to the card as before.
- If the shadow looks too strong / too weak, adjust the second GradientStop Color (#55000000 -> #33000000 for subtle, #77000000 for stronger) or the Height (50 -> 60 for taller fade).
- Complements 0.8.24a.3-linear-warm-cool. Next step: C (per-model tint) or Iteration 2 (Settings UX).

<!-- patch 0.8.24b-floor-shadow applied -->

## 0.8.24d-skia-reflection - 2026-12-11

### Added
- SkiaPreviewRenderer: after main render, mirror pixels below model base (floorY) into the space below, with linear alpha fade (35% at floor to 0% at frame bottom). Produces a Hy3D-like "polished surface" reflection beneath the model.
- Model is now rendered at 82% scale and lifted to 43% from top (was 100% centered at 50%), leaving ~24% of frame for the reflection band.
- BlendPremulOver helper for correct premultiplied-alpha compositing of reflection over background.
- PreviewGenerator.RendererVersion: 0.4.5a16 -> 0.4.5a17 (forces regeneration of all cached previews).

### Tuning (edit SkiaPreviewRenderer.cs, rebuild needed)
- 0.82f in "scale = fit * zoom * 0.82f" = model size (0.75 smaller, 0.90 larger).
- renderH * 0.43f = model vertical center (0.40 higher, 0.46 lower).
- (1f - t) * 0.35f = reflection max alpha (0.25 subtler, 0.50 stronger).

### Notes
- XAML floor shadow from 0.8.24b still applies; it composes with the PNG reflection. If both feel too heavy, consider reducing Floor shadow Height from 50 to 30 in ModelCardTile.axaml.

<!-- patch 0.8.24d-skia-reflection applied -->

## 0.8.24d.1-tune-size-and-floor - 2026-12-11

### Changed
- SkiaPreviewRenderer: model scale 0.82 -> 0.90, vertical center 0.43 -> 0.42. Less empty space around the model, more presence.
- ModelCardTile.axaml: Layer B floor changed to a cyclorama-style 3-stop LinearGradientBrush (transparent top, dark #55000000 middle, light #33FFFFFF bottom). Creates the illusion of a curved studio floor with a soft light reflection from below.
- PreviewGenerator.RendererVersion: 0.4.5a17 -> 0.4.5a18 (forces regeneration).

### Notes
- Tune floor glow via the 3rd GradientStop (#33FFFFFF -> #55FFFFFF for brighter floor, #00000000 to disable).
- Tune floor height via Height=100 (80 for shorter, 120 for taller).

<!-- patch 0.8.24d.1-tune-size-and-floor applied -->

## 0.8.24d.2-floor-tune - 2026-12-11

### Fixed
- Cyclorama floor gradient: removed the bright #33FFFFFF bottom glow (it was brighter than the sky, causing the model to appear floating). Replaced with a dark horizon (#66000000) at 45% and a subtle fade to transparent (#22000000 at 85%, #00000000 at 100%). The Border now stretches to cover the whole image area instead of a fixed Height="100", so the horizon aligns with the model base.

<!-- patch 0.8.24d.2-floor-tune applied -->

## 0.8.24d.3-floor-reorder - 2026-12-11

### Fixed
- ModelCardTile.axaml: cyclorama floor gradient was rendered ON TOP of the model image (Z-order bug), causing the model itself to darken and appear floating. Moved the floor Border before the Image in the Grid so the gradient is now behind the transparent PNG.

<!-- patch 0.8.24d.3-floor-reorder applied -->

## 0.8.25a.1-theme-json-fix - 2026-12-11

### Added
- ThemeService: EnsureDefaultThemeFile creates data/theme.json on first run. LoadCustomColors reads it and overrides Avalonia ThemeDictionaries at startup.
- Fixed anchors from failed 0.8.25a attempt (using exact ThemeService.cs / App.axaml.cs shapes).

### Usage
- Edit data/theme.json (4 hex colors) and restart app to apply custom gradient without rebuilding.

<!-- patch 0.8.25a.1-theme-json-fix applied -->

## 0.8.25b-theme-json-floor - 2026-12-11

### Added
- Floor gradient (Layer B cyclorama) is now fully driven by theme.json. 5 color stops x 5 offsets per theme.
- Theme.axaml: Color.FloorStop1..5 + Floor.Offset1..5 resources added to Light and Dark ThemeDictionaries.
- ModelCardTile.axaml: cyclorama floor Border now uses DynamicResource for all 5 stops (colors + offsets).
- ThemeService: EnsureDefaultThemeFile now merges missing keys into existing theme.json (old file auto-upgraded, custom values preserved).
- ThemeService.LoadCustomColors now handles numeric JSON values, mapping FloorOffsetN -> Floor.OffsetN resource.

### How to tune (no rebuild needed)
- FloorOffset3 (default 0.45): position of darkest point (horizon). 0.30 = higher, 0.60 = lower.
- Color.FloorStop3 (default #66000000): color+alpha at horizon. #AA000000 = stronger shadow, #33000000 = subtler.
- FloorOffset2 (0.20): where shadow starts fading in. FloorOffset4 (0.85): where shadow fades out.
- CardImageBgTop/Bottom: base background gradient.

### Example: darker floor with lower horizon
  "FloorOffset3": 0.60, "FloorStop3": "#AA000000"

### Example: no shadow floor
  "FloorStop3": "#00000000" (or set all stops to #00000000)

<!-- patch 0.8.25b-theme-json-floor applied -->

## 0.8.26a-theme-json-full - 2026-12-11

### Changed
- ThemeService: theme.json now contains all 19 Color keys per theme (Background, Surface, Text, Border, CardImage, Floor, etc.).
- Added ShadowEnabled boolean (Light and Dark) to turn off all BoxShadows when false.
- Merge logic ensures existing user theme.json is safely upgraded with new keys without overwriting custom values.

<!-- patch 0.8.26a-theme-json-full applied -->

## 0.8.30b-session-close (docs-only, not in main CHANGELOG)

- HANDOFF.md: added section 2.3 (Session 2026-12-19 - 0.3.7 release).
- HANDOFF.md: Companion doc bumped to rules R1-R33.

<!-- patch 0.8.30b-session-close applied -->



### 0.8.31a-scale-ux.5 - 2026-12-19 22:24:06

Restore + finalize 4.1 after direct .2 apply zeroed en/ru.

What happened:
- .1 FAIL: assert regex `\bFromRealHeight\b` matched 2x
- .2 PARTIAL (direct manual run, bypassed accept-patch): applied OnScaleChanged mode-aware + XAML radio + Scale.cs ScheduleSave, but zeroed en.json/ru.json at 21:57:09 (0 bytes)
- .3 PARTIAL: STEP 3 (radio props) saved -> fixes CS0103 at Scale.cs:107; then STEP 4 failed (regex on AppliedFormat on 0-byte file)
- .4 FAIL: preflight Assert-MatchOnce AppliedFormat -> 0 matches (0-byte file)
- .5 (this patch): restore en/ru from .1 backup + insert keys via IndexOf + build verify

State before .5:
- Scale.cs: complete (radio props + mode-aware OnScaleChanged + ScheduleSave x3)
- XAML: complete (radio group x2 + IsEnabled bindings x2)
- en.json: 0 bytes
- ru.json: 0 bytes
- build: unverified since .3 STEP 3

.5 does:
- STEP 3: restore en.json from patches/0.8.31a-scale-ux.1/backup-*/en.json (16232 bytes pristine pre-4.1), insert 3 keys via IndexOf
- STEP 4: same for ru.json (Cyrillic via Convert-UnicodeEscapes)
- STEP 5: build verify (first build since .3 STEP 3)
- STEP 6: marker

After .5: 4.1 complete. Functionally identical to original 0.8.31a-scale-ux intent.

Lessons for PATCH_FORMAT.md:
- Direct manual runs of patch scripts can zero files (JSON manipulation bugs) - always go through accept-patch.ps1.
- Backups are the recovery lifeline. Without .1/.2 backup, en/ru content would have been permanently lost.
- Pre-flight should verify file size > 0 and JSON validity before editing.
- Save-Text for JSON must always be preceded by ConvertFrom-Json check.

### 0.8.31b-settings-link - 2026-12-19 22:34:54

Iteration 4.2: Settings link in Editor/Slicer row of ModelCardView.

Changes:
- ModelCardPageViewModel: ctor param `Action? onOpenSettings = null` (backward-compat), field _onOpenSettings, ICommand OpenSettingsCommand (RelayCommand invokes _onOpenSettings)
- MainWindowViewModel: extract OpenSettings() private method (was inline lambda in ShowSettingsCommand); pass onOpenSettings: OpenSettings to card ctor
- ModelCardView.axaml: NoSlicer/NoEditor TextBlock -> Button (link style: transparent bg, no border, padding 0, indigo #5B5BD6, hand cursor); both bind Command=OpenSettingsCommand, keep existing IsVisible bindings
- Localization: no new keys (existing NoSlicerText/NoEditorText keep wording "... (Settings)")

Behavior:
- Click "No editors configured (Settings)" -> Settings page opens
- Click "No slicers configured (Settings)" -> Settings page opens
- Navigation: OpenSettingsCommand -> MainWindowVM.OpenSettings -> CurrentPage = new SettingsViewModel + LoadAsync
- Back from Settings: current onBack of card still points to Library, no conflict (card VM is discarded when CurrentPage changes)

### 0.8.31c-slider-value - 2026-12-19 22:39:18

Iteration 4.3: numeric value next to Shadow softness slider. FINAL patch chain (.c -> .c.1).

Code changes (applied by .c, saved):
- ModelCardPageViewModel.ThreeDViewer.cs:
  - Added MinLambertValueText => _minLambert.ToString("F2", InvariantCulture)
  - MinLambertValue setter now raises MinLambertValueText
- ModelCardPageViewModel.cs:
  - LoadAsync raises MinLambertValueText after MinLambertValue
- ModelCardView.axaml:
  - After Shadow softness Slider, added TextBlock bound to MinLambertValueText
  - Width=32, TextAlignment=Right, FontFamily="Cascadia Mono,Consolas,monospace" FontSize=12
  - Foreground uses Theme Brush.TextMuted

Build: exit 0 (STEP 6 of .c, before the STEP 7 crash).
Marker in .c was NOT written (see .c.1 for crash details).

No localization keys added (number, not text).
No change to WireframeMode (checkbox, not slider).

### 0.8.31c-slider-value.1 - 2026-12-19 22:39:18

Fix: FormatException at .c STEP 7 marker.

What happened:
- .c applied STEP 3-6 successfully (ThreeDViewer getter + raise, LoadAsync raise, XAML TextBlock, build OK exit 0)
- .c STEP 7 crashed: `$markerText = $markerTemplate -f $tsLog` with template containing
  `Foreground={DynamicResource Brush.TextMuted}`. The `{DynamicResource ...}` was parsed as a
  format placeholder by -f, causing FormatException (input string was not in a correct format).
- Result: code fully applied, build OK, only marker missing in CHANGELOG.patches.md.

Fix (.c.1):
- Pre-flight R31: verify .c code changes applied (4 anchors) + .c marker absent
- STEP 3: append .c marker with .Replace(2026-12-19 22:39:18) (no -f, no format placeholder parsing)
- STEP 4: append .c.1 marker (this one)

Lesson for PATCH_FORMAT.md:
- Never use `-f` on templates that may contain literal `{` `}` (XAML bindings, JSON, code snippets).
- Use .Replace('2026-12-19 22:39:18', $value) or -replace for single-shot substitution in mixed content.
- Corollary of the `Write-Host -f` trap from earlier sessions: any `-f` on a string that is not
  strictly a format template is a landmine.

### 0.8.31d-patch-format-lessons - 2026-12-19 22:50:10

B4: add lessons from sessions 2026-12-19 (iter 2-3 + iter 4.1-4.3) to PATCH_FORMAT.md.

Added rules (R34-R42) to section 9, anti-patterns (A23-A31) to section 10:
- R34/A23: `return if (...)` trap (if is statement, not expression)
- R35/A24: `Write-Host "..." -f (...)` trap (-f parsed as -ForegroundColor)
- R36/A25: `$path:` in double quotes (scoped-var parse error)
- R37/A26: mixed line endings break `-split "\r\n"` -> use ReadAllLines
- R38/A27: `-f` on template with literal `{}` (XAML/JSON/code) -> FormatException
- R39/A28: regex on JSON keys/values (fragile with padding/NBSP) -> use IndexOf + ConvertFrom-Json
- R40/A29: Save-Text immediately after each replace (not batched at end of STEP)
- R41/A30: never run patch .ps1 directly + keep backups (recovery lifeline)
- R42/A31: diagnostic first on partial-apply recovery

Precedents: 0.8.29a.1 (R35/R36), 0.8.30a CHANGELOG rebuild (R37),
0.8.31a.1 (R34/R40), 0.8.31a.2 (R41), 0.8.31a.3 (R39/R42),
0.8.31c STEP 7 (R38).

Meta: this patch uses `.Replace(2026-12-19 22:50:10, ...)` for the marker (R38 compliance).
No `-f` anywhere on the template.

### 0.8.31e-disable-drag-lod - 2026-12-19 22:56:24

B0: disable LOD during drag/zoom on 3D viewer (user request).

Before:
- RenderLoop had internal drag optimization: during _isDragging render at
  half resolution (renderWidth/2 x renderHeight/2, min 96x96) + supersample=1
  (4x faster, blurred). After release -> full res + SS=2.
- User reported wanting full quality during rotation/wheel too.

After:
- Removed the `if (_isDragging)` block in RenderLoop; always `w=_renderWidth`,
  `h=_renderHeight`, `ss=2`.
- `_isDragging` field still set in OnPointerMoved, still cleared in
  OnPointerReleased (the release-triggered RequestRender is kept, harmless).
- Wheel zoom path (OnPointerWheelChanged) was already always full-res + SS=2
  (only _isDragging gated the LOD), so no change there.

Trade-off: heavy models will now re-render at full res during drag (slower
per-frame latency). Trade is intentional per user request; user values
sharpness over framerate.

Files: src/MiniCodex.App/Views/ThreeDViewer.axaml.cs (only)

### 0.8.31f-glass-tune - 2026-12-19 23:11:12

B2 (part 1): tune glass resources in App.axaml - real glassmorphism look.

Context: LibraryView sidebar, top bar, multi-selection bar, and MainWindow nav
bar already had GlassPanel* attributes. But values were:
- Light bg: #E6FFFFFF (alpha 90%, near-solid white)
- Dark bg:  #CC252525 (alpha 80%, barely translucent)
- GlassPanelShadow: 0 8 24 0 #1A000000 (alpha 10%, nearly invisible)
- Dark border: #33FFFFFF (alpha 20%, weak edge)

Result: panels looked flat/solid, not "floating glass".

Changes (App.axaml, Light and Dark theme dictionaries):
- Light GlassPanelBackgroundBrush: SolidColorBrush #E6FFFFFF ->
  LinearGradientBrush vertical 0%,0%->0%,100%
  stops #CCFFFFFF (80%) -> #9EFFFFFF (62%)
- Dark GlassPanelBackgroundBrush: SolidColorBrush #CC252525 ->
  LinearGradientBrush vertical 0%,0%->0%,100%
  stops #B3252525 (70%) -> #8C252525 (55%)
- Light GlassPanelShadow: 0 8 24 0 #1A000000 -> 0 8 28 0 #24000000
- Dark GlassPanelShadow: 0 8 24 0 #1A000000 -> 0 8 28 0 #30000000
- Dark GlassPanelBorderBrush: #33FFFFFF -> #40FFFFFF

Effect (all glass surfaces consistently):
- MainWindow top nav bar
- LibraryView left sidebar (tags/collections)
- LibraryView top bar (search/filters)
- LibraryView multi-selection bar
- Lightbox info panel (bottom)
- Lightbox controls (arrow buttons)

Visual: gradient + lower alpha lets the AppBackgroundBrush (cream->lavender
in light, gray-purple->near-black in dark) show through the panels = "floating
glass over gradient" per VISUAL_STYLE_GUIDE.md.

Not touched: ModelCardView (Border Classes="elevated" - content-heavy panels,
solid + shadow is correct), ModelCardTile (thumbnail content), SettingsView,
AboutView - all pending "result review" per user instruction.

### 0.8.31g-glass-rich - 2026-12-19 23:23:23

B2 (part 2): A + E. Rich background + stronger glass panels.

Problem (from user): after 0.8.31f glass was barely visible. Cause:
- Background itself was near-uniform (light: cream->lavender smooth; dark: mid->dark smooth)
- Glass panel alpha still high (light 80/62%, dark 70/55%)
- No top highlight / rim light
- Weak shadow

Solution A - AppBackgroundBrush 4-stop gradient (direction 0,0% -> 100%,100%):
- Light: #FFFDF8 (0.00) -> #F2E4D8 (0.35) -> #D5C0EB (0.70) -> #B89CE0 (1.00)
  (cream -> warm beige -> lavender -> deeper lavender)
- Dark:  #352363 (0.00) -> #221540 (0.35) -> #140A2A (0.70) -> #08040F (1.00)
  (bright purple -> violet -> deep violet -> near-black, per reference_01)

Solution E - Glass panels:
- Light GlassPanelBackgroundBrush: #CCFFFFFF/#9EFFFFFF (80/62%) -> #99FFFFFF/#66FFFFFF (60/40%)
- Dark  GlassPanelBackgroundBrush: #B3252525/#8C252525 (70/55%) -> #99252525/#59252525 (60/35%)
- Light GlassPanelBorderBrush: solid #80FFFFFF -> vertical gradient #B3FFFFFF (top, 70%) -> #4DFFFFFF (bottom, 30%)
- Dark  GlassPanelBorderBrush: solid #40FFFFFF -> vertical gradient #66FFFFFF (top, 40%) -> #1AFFFFFF (bottom, 10%)
  (rim light effect: bright top edge, dim bottom edge = glass edge catching light)
- Light GlassPanelShadow: 0 8 28 0 #24000000 -> 0 12 32 0 #28000000
- Dark  GlassPanelShadow: 0 8 28 0 #30000000 -> 0 12 32 0 #45000000

Affected surfaces (all via shared GlassPanel* resources):
- MainWindow nav bar
- LibraryView sidebar (tags/collections)
- LibraryView top bar (search/filters)
- LibraryView multi-selection bar
- Lightbox info panel + control buttons

Not touched: ModelCardView (elevated borders), ModelCardTile, SettingsView, AboutView.

Files: src/MiniCodex.App/App.axaml only.

### 0.8.31h-bg-soften - 2026-12-19 23:27:54

B2 (part 3): soften AppBackgroundBrush (4-stop saturated -> 3-stop muted).

Feedback on 0.8.31g: "beautiful, but a bit too colorful - decorative effect
overpowers functionality. Keep transparency settings, background less
contrast, closer to original; then move on to C (photo background)."

Changes (App.axaml):
- Light AppBackgroundBrush:
  before: #FFFDF8 (0.00) -> #F2E4D8 (0.35) -> #D5C0EB (0.70) -> #B89CE0 (1.00)
  after:  #FEFCF8 (0.00) -> #F1EAF5 (0.50) -> #D9CCEC (1.00)
  (dropped warm beige; softer lavender end; closer to original #FFFDF8 -> #C8BFF0)
- Dark AppBackgroundBrush:
  before: #352363 (0.00) -> #221540 (0.35) -> #140A2A (0.70) -> #08040F (1.00)
  after:  #443D52 (0.00) -> #2A2335 (0.50) -> #131019 (1.00)
  (muted purple-gray, close to original #4A454E -> #0F0D12; hint of violet kept)

Not touched (preserved from 0.8.31g = E effects):
- Light/Dark GlassPanelBackgroundBrush alpha (60/40 and 60/35)
- Light/Dark GlassPanelBorderBrush vertical gradients (rim light)
- Light/Dark GlassPanelShadow stronger (0 12 32 0 #28000000 / #45000000)

Result: glass panels still readable (alpha + rim light + shadow), background
softer / less colorful. Moving on to C (photo background) next.

### 0.8.31i-photo-bg-core.2 - 2026-12-19 23:48:44

C: photo background feature - COMPLETED (chain .i -> .1 -> .2).

Chain history:
- .i  FAIL at STEP 1 pre-flight: `""Background"":` matched the pre-existing
       light-theme color key `"Background": "#FFFFFF"` (that is the theme color,
       not the new Background section). False positive. Nothing written.
- .1  PARTIAL: STEPs 1-12 completed. All 4 files written + code asserts passed.
       STEP 13 post-write verify FAILED at `post:mvm-prop` assert:
       BackgroundImageSource count = 3, expected 1 (case-sensitive regex - the
       name appears in property decl + ctor assign + handler assign).
       Build not run, marker not written.
- .2  FINAL: pre-flight verifies state from .1 (all patterns now use unique
       anchors or correct counts), build, marker. No new file edits.

Feature summary (C - photo background, minimum: theme.json only, no UI):

theme.json new section (auto-added by EnsureDefaultThemeFile to existing files):
  "Background": {
    "Image": "",
    "DimLight": 0.4,
    "DimDark": 0.65
  }

Files modified (by .1 STEPs 3-12):
- App.axaml: BackgroundDimBrush SolidColorBrush x2 (Light #66000000, Dark #A6000000)
- ThemeService.cs:
  - using Avalonia.Media.Imaging
  - CurrentBackgroundImage property (Bitmap?), BackgroundImageChanged event
  - LoadCustomColors: skip "Background" root key from main loop (continue);
    read Background section:
    - Image -> resolve absolute or relative-to-dataDir path -> new Bitmap(path)
    - DimLight/DimDark -> override ThemeDictionaries["BackgroundDimBrush"]
    - fire BackgroundImageChanged if bitmap reference changed
  - EnsureDefaultThemeFile: defaultJson adds Background section
- MainWindowViewModel.cs:
  - using Avalonia.Media.Imaging
  - BackgroundImageSource (Bitmap?), HasBackgroundImage (bool)
  - ctor reads App.Theme.CurrentBackgroundImage + subscribes to event
  - OnBackgroundImageChanged handler updates BackgroundImageSource
- MainWindow.axaml:
  - <Image Grid.RowSpan="2" Source="{Binding BackgroundImageSource}" Stretch="UniformToFill" IsVisible="{Binding HasBackgroundImage}"/>
  - <Border Grid.RowSpan="2" Background="{DynamicResource BackgroundDimBrush}" IsVisible="{Binding HasBackgroundImage}"/>
  (inserted before the nav bar Border = behind glass panels)

How to use:
1. Copy photo: D:\AI\MiniCodex\data\backgrounds\bg.jpg
2. Edit D:\AI\MiniCodex\data\theme.json -> "Background": { "Image": "backgrounds/bg.jpg", ... }
3. Restart app -> photo behind glass panels
4. Dark theme: dim = 0.65 (stronger than light 0.4 by +25% per user request)
5. Empty Image ("" or "") -> fallback to AppBackgroundBrush gradient

Design decisions (user-confirmed):
- Blur: NOT applied (only opacity via dim)
- Storage: relative to dataDir (portable - photo travels with app)
- One photo shared between themes; dark dims +25%
- Dim: 0.4 light / 0.65 dark defaults

Lessons:
- Post-write verify regex on generic names (BackgroundImageSource) hits
  multiple legitimate occurrences. Use unique anchors (e.g. property decl with
  "public Bitmap?" prefix) or explicit expected count (Assert-Count).
- Pre-flight detecting "new section absent" should use UNIQUE NEW markers
  (e.g. ""DimLight"") not common existing keys (e.g. "Background":).

Next: 0.8.31j-photo-bg-settings (UI: file picker + dim sliders).

### 0.8.31j-photo-bg-blur-cache - 2026-12-20 00:19:22

C: Gaussian blur preprocessing + cache (preload blur once, no runtime BlurEffect).

Rationale (user idea, endorsed):
- Runtime BlurEffect in Avalonia re-runs on every frame / resize = expensive
- Preprocess the background image ONCE (on first load or after source change) ->
  cache blurred JPG on disk -> runtime just shows a plain Bitmap (0 cost)
- Images normalized to max 1920 (single standard for any source size)
- Result: real "frosted glass" look because background is already blurred,
  panels (glass) provide depth via their own alpha + rim light + shadow

New file: src/MiniCodex.App/Services/BackgroundImageProcessor.cs
  - static Bitmap? LoadOrCreateBlurred(string sourcePath, int blurRadius)
  - Cache: {name}.blurred{blurRadius}.jpg in same dir as source
  - Cache invalidation: cache mtime >= source mtime -> use cache
  - Otherwise: SKBitmap.Decode -> resize max 1920 (preserve aspect) ->
    Gaussian blur (SKImageFilter.CreateBlur, sigma = radius/2) with 3*sigma
    padding for edge correctness (2-stage: padded surface then crop center) ->
    encode JPG 90% -> save cache -> load via Avalonia Bitmap
  - blurRadius = 0: skip blur (just resize)
  - Missing source -> return null -> fallback gradient (per user choice b)

Modified: src/MiniCodex.App/Services/ThemeService.cs
  - defaultJson: Background section adds ""BlurRadius"": 20
  - LoadCustomColors:
    - read Background.BlurRadius (default 20 if missing, clamp 0..100)
    - replace `new Bitmap(absPath)` with
      `BackgroundImageProcessor.LoadOrCreateBlurred(absPath, bgBlurRadius)`

Technical notes:
- SkiaSharp 2.88.8 available transitively via ProjectReference to
  MiniCodex.Render.csproj (which has PackageReference SkiaSharp + NativeAssets.Win32)
- Cache filename includes blurRadius so changing radius creates a new file
  (old cache files accumulate; can be manually cleaned; acceptable)
- MaxDimension = 1920 (per user; 2560 UI option deferred to future iteration)

User decisions (2026-12-20):
- BlurRadius default 20 (single value shared between light/dark)
- MaxDimension 1920 (2560 option deferred to UI iteration)
- One blur radius for both themes (dim split light/dark, blur shared)
- Gaussian (SKImageFilter.CreateBlur)
- Source missing -> fallback to gradient (do not use stale cache)

Smoke after restart:
1. theme.json auto-gets "BlurRadius": 20 (EnsureDefaultThemeFile merge)
2. First run: log shows "[BackgroundImageProcessor] Generated cache: ..."
   and bg.blurred20.jpg appears in data/backgrounds/
3. Background visually blurred; panels stay glass (over frosted bg)
4. Second run: cache used silently (no generation log)
5. Change BlurRadius to 30 -> new cache bg.blurred30.jpg, blurred harder
6. Delete source -> fallback gradient (log: BackgroundImage not found)

### 0.8.31k-photo-bg-settings.1 - 2026-12-20 17:19:32

C: photo background Settings UI - COMPLETED (chain .k -> .k.1).

Chain history:
- .k  PARTIAL: STEPs 3-13 applied (ThemeService.SaveBackgroundSettingsFile,
      SettingsViewModel Appearance props/commands/event/methods, SettingsView.axaml.cs
      file picker + subscribe/unsubscribe, SettingsView.axaml Appearance section,
      en.json + ru.json Appearance object inserted). STEP 14 post-verify FAILED at
      scs-handler assert: OnBrowseBackgroundRequested count = 3, expected 1
      (attach + detach + definition). Build not run, marker not written.
- .k.1 FINAL: pre-flight verifies .k state (unique anchors + explicit counts
      for OnBrowseBackgroundRequested=3, Appearance=2), build, marker.
      No new file edits.

Feature summary (C - photo background Settings UI):

Appearance section in Settings (new, at bottom, after Integrations):
  - Header: "Appearance" (en) / localized ru
  - Row 1: background image path display (or "No image (gradient)") + Choose + Clear buttons
  - Row 2: Blur radius slider 0..100 + value TextBlock
  - Row 3: Dim (light) slider 0..1 + value TextBlock
  - Row 4: Dim (dark) slider 0..1 + value TextBlock

Behavior:
- Open Settings -> LoadAsync reads theme.json Background section -> properties
- Choose -> IStorageProvider.OpenFilePickerAsync (jpg/jpeg/png/webp/bmp) ->
  File.Copy source to data/backgrounds/bg-{yyyyMMdd-HHmmss}{ext} ->
  save theme.json -> LoadCustomColors -> new image visible immediately
- Blur slider change -> 500ms debounce -> SaveBackgroundSettingsFile ->
  LoadCustomColors -> BackgroundImageProcessor regenerates cache for new radius
- Dim sliders -> 500ms debounce -> SaveBackgroundSettingsFile -> LoadCustomColors
  -> BackgroundDimBrush overrides in light/dark dictionaries
- Clear -> Image = "" -> save -> LoadCustomColors -> gradient fallback
  (files in data/backgrounds/ stay on disk, user can re-pick or delete manually)

Files modified (by .k STEPs 3-13):
- ThemeService.cs: + SaveBackgroundSettingsFile (JSON I/O via JsonNode)
- SettingsViewModel.cs: + Appearance labels/state/commands/event/methods; usings Globalization+Logging
- SettingsView.axaml.cs: + OnBrowseBackgroundRequested + subscribe/unsubscribe
- SettingsView.axaml: + Appearance section (4 rows)
- lang/en.json + ru.json: + Settings.Appearance.* (8 keys each, sibling of Integrations)

Lessons (add to PATCH_FORMAT.md in next session):
- Post-write verify regex on handler names hits multiple occurrences
  (event-attach + event-detach + definition = 3). Use unique prefix
  (e.g. `private async Task<string?> OnXxx`) or explicit Assert-Count(3).
- Same trap repeated from .i.1 (BackgroundImageSource) - 2 occurrences in 1 day.
  R43 candidate: "post-verify asserts must be unique-anchor or explicit-count."

R38 compliance: marker uses .Replace(2026-12-20 17:19:32) not -f.

Testing:
- Open Settings -> Appearance section present with current theme.json values
- Choose -> picker -> image copied, background updates live
- Sliders -> change values, save on debounce, cache regen (blur) or dim update
- Clear -> gradient returns
- Language switch -> labels update
- Restart -> values persisted

### 0.8.31l-settings-about-glass-tabs - 2026-12-20 17:40:11

GUI fixes after photo background was added:
- Settings and About views lost readability on photo background (no glass plate)
- Appearance section was hidden under long integrations list (no discoverability)

SettingsView.axaml (full rewrite):
- Outer Border with glass resources (GlassPanelBackgroundBrush/Border/Shadow/CornerRadiusLarge, Margin=8)
- Inside: Grid RowDefinitions=Auto,* with page title (HeaderText) + TabControl
- TabControl has two TabItems:
  - Header={Binding IntegrationsHeader} - Hint + Detect/Clear buttons + Slicers + Editors
  - Header={Binding AppearanceHeader} - Image row + Blur + DimLight + DimDark sliders
- Each tab has its own ScrollViewer
- TabControl Background=Transparent so tabs sit on the glass plate

AboutView.axaml (full rewrite):
- Outer Border with glass resources (same, Margin=8, Padding=0)
- Existing ScrollViewer + StackPanel kept inside (Margin=32, content unchanged)

No VM changes: IntegrationsHeader and AppearanceHeader already existed in SettingsViewModel
(from previous settings work; now used as TabItem.Header instead of section TextBlock).

No localization changes: tab headers reuse Settings.Integrations.SectionHeader / Settings.Appearance.SectionHeader.

Behavior:
- Open Settings: glass panel with 2 tabs (Integrations / Appearance)
- Appearance tab content is now one click away (was scroll-to-bottom)
- Open About: glass panel behind content

R38 compliance: marker uses .Replace(2026-12-20 17:40:11) not -f.
R7 compliance: marker ASCII only.

### 0.8.31m-modelcard-glass.2 - 2026-12-20 17:51:59

ModelCardView glass-ification - COMPLETED (chain .m -> .m.1 -> .m.2).

Chain history:
- .m   PARTIAL: STEP 3 (Style Border.glass in App.axaml) saved. STEP 4 post-verify
       FAILED at assert: <StackPanel Orientation="Horizontal" Spacing="8"> count = 2
       (also exists in Scale tab - Manual/Apply row). ModelCardView.axaml NOT saved.
- .m.1 FAIL at STEP 1 pre-flight: elevated-count assert 5, actual 6.
       Counted wrong (3D viewer + info + tabs + Reference + Photo + Other = 6
       elevated in pre-.m state). Nothing written.
- .m.2 FINAL: pre-flight uses count 6. ModelCardView edits applied with
       anchored assert (Border glass Row=0 + inner StackPanel), saved, built,
       marker written.

Final state:
- App.axaml: Style Border.glass present (from .m STEP 3)
- ModelCardView.axaml:
  - Classes="glass" = 4 (top bar, slicer row, info panel, tabs panel)
  - Classes="elevated" = 4 (3D viewer + Reference + Photo + Other)
  - TabControl Background="Transparent"

Lessons (R43 candidate, now 4th instance in session):
- post-verify / pre-flight count assertions must be verified against ACTUAL
  file contents, not from memory. Elevated in ModelCardView.axaml was 6 (not 5).
- When touching multiple panels in one file, do a full count audit first:
  Select-String -Path <file> -Pattern 'Classes="elevated"' | Measure-Object

R38 compliance: marker .Replace(2026-12-20 17:51:59), no -f.
R7 compliance: marker ASCII only.

Smoke:
- Card view: all 4 panels glass; inner Reference/Photo/Other + 3D viewer solid
- Both light and dark themes consistent

### 0.8.31n-release-038-core - 2026-12-20 18:46:49

Release 0.3.8 core changes.

Changes:
- csproj version bump 0.3.7 -> 0.3.8 (Version, AssemblyVersion, FileVersion, InformationalVersion)
- ThemeService defaultJson Background.Image: "" -> "backgrounds/bg.jpg"
  (mountain art from docs/bg.jpg)
- docs/bg.jpg copied to data/backgrounds/bg.jpg (dev convenience, for testing default)
- CHANGELOG.md: added [0.3.8] - 2026-12-20 section under [Unreleased]

Notes:
- Current data/theme.json (user's photo bg-xxx.jpg, custom dims/blur) NOT modified.
  Merge (EnsureDefaultThemeFile) preserves user's values.
- To see the mountain default: delete data/theme.json + restart, or
  manually set Background.Image = "backgrounds/bg.jpg" in theme.json
- Release prepare script (0.8.31p) will copy bg.jpg into dist (and NOT copy
  theme.json - first-run creates fresh default with Image="backgrounds/bg.jpg")

Binary verify: FileVersion = 0.3.8.0, ProductVersion = 0.3.8

Smoke: app still runs, version in About shows 0.3.8.

### 0.8.31o-release-038-docs - 2026-12-20 18:50:48

Release 0.3.8 docs: PATCH_FORMAT (R43/R44/A32), HANDOFF (header + 2.4), README.

PATCH_FORMAT.md:
- Added R43: post-verify asserts must be anchored/unique or count-explicit
  (4 false positives in one session: .i.1, .k.1, .m.1, .m.2)
- Added R44: CHANGELOG.patches.md marker ASCII-only
  (3 rejections: .31a.4 em-dash, .31c.1 Cyrillic, .31k.1 Cyrillic)
- Added A32: bare post-verify regex on common patterns anti-pattern

HANDOFF.md:
- Header: v0.3.7 -> v0.3.8, Date 2026-12-19 -> 2026-12-20,
  Companion doc rules R1-R33 -> R1-R44
- Added section 2.4: Session 2026-12-20 (0.3.8 release) - summary of
  Iteration 4 + backlog + photo bg + glass + all patches 0.8.31a..n
- Preserved section 2.3 (historical) and section 3 (lessons)

README.md:
- Status line: v0.1.0-alpha -> v0.3.8
- Screenshots block: 5 old -> 4 new (SCR01-04.png, correct captions):
  SCR01 Library light, SCR02 Library dark, SCR03 Settings Appearance, SCR04 Model card Scale
- Features: + Photo background, + Glassmorphism bullets
- Portable: + data/backgrounds/ bullet
- Installation: download link v0.1.0-alpha -> v0.3.8
- Build portable zip: output version line v0.1.0-alpha -> v0.3.8
- Development status: "Latest release: v0.3.8 (2026-12-20)"

NOT touched (noted for future):
- README "Build from source" section has `dotnet build src/MiniCodex.sln` -
  stale (no .sln), R19. Left as-is, out of release scope.
- README "Build portable zip" references `build-release.ps1` (stale);
  actual scripts = prepare_release_038.ps1 + pack_release_038.ps1 (next patch).
- PATCH_FORMAT section 9/10 headers still say "v1.2" (cosmetic).

R44 compliance: marker ASCII-only.
R38 compliance: marker .Replace(2026-12-20 18:50:48), no -f.

Binary still 0.3.8 (from .n). Build OK after docs edits.

### 0.8.31p-release-038-scripts - 2026-12-20 20:10:44

Release 0.3.8 packaging scripts (adapted from 037).

New files:
- tools/prepare_release_038.ps1 - build portable win-x64 self-contained
  - version 0.3.8
  - publishDir dist/MiniCodex-v0.3.8-win-x64/
  - copies lang/*.json
  - copies docs/bg.jpg -> data/backgrounds/bg.jpg (default background image)
  - SKIPS theme.json copy (unlike 037): fresh app creates default theme.json
    with Image="backgrounds/bg.jpg" on first run
  - README.txt updated: data/backgrounds/ entry, Settings -> Appearance note,
    default bg mention
- tools/pack_release_038.ps1 - zip + SHA256 + SHA256SUMS.txt
  - version 0.3.8
  - same flow as pack_release_037

Preserved: tools/prepare_release_037.ps1, tools/pack_release_037.ps1 (history)

Post-write: both new .ps1 parse-checked with [Parser]::ParseFile (0 errors)

Next: run prepare_release_038.ps1 then pack_release_038.ps1, then GitHub release.

R44: marker ASCII-only.
R38: marker .Replace(2026-12-20 20:10:44).
R43: post-verify asserts use unique anchors.

### 0.8.32a-repo-hygiene.1 - 2026-12-21 13:39:36

Repo hygiene after external audit - COMPLETED (chain .32a -> .32a.1).

Chain history:
- .32a PARTIAL: STEP 3 rewrote .gitignore (clean rules saved on disk).
       Then assert `(?m)^patches/$` FAILED: count = 0.
       Root cause: CRLF file has `patches/\r\n`. In .NET regex, `$` matches
       before `\n` only, not before `\r\n`. So `patches/$` does not match
       `patches/\r\n`. Classic CRLF trap in anchored regex.
       CHANGELOG.md NOT cleaned (STEP 4 never ran).
- .32a.1 FINAL: pre-flight verifies .gitignore is new (via -split + -contains,
       CRLF-safe) and CHANGELOG still has HTML markers. STEP 3 cleans CHANGELOG.
       STEP 4 verify (CRLF-safe -contains). STEP 5 build. STEP 6 marker.

Final state after .32a.1:
- .gitignore: clean rules (patches/, backups/, !docs/bg.jpg, user data etc.)
- CHANGELOG.md: HTML patch markers removed, [0.3.8] / [0.3.7] / [Unreleased] preserved
- Build: exit 0

Next manual git operations (user):
  cd D:\AI\MiniCodex
  # Clean safety-net marker for .32a.1 (accept-patch adds one)
  $p = 'D:\AI\MiniCodex\CHANGELOG.md'
  $t = [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8)
  $t = [regex]::Replace($t, '(?m)^\s*<!-- patch 0\.8\.32a-repo-hygiene\.1 applied -->\r?\n', '')
  [System.IO.File]::WriteAllText($p, $t, (New-Object System.Text.UTF8Encoding($false)))

  git rm -r --cached patches/ backups/
  git add -A
  git commit -m "Release 0.3.8: photo background, glassmorphism, Settings tabs; repo hygiene"
  git tag v0.3.8
  git push origin main --tags

Expected GitHub effects:
- primary language: PowerShell -> C#
- clone size: ~1700 files -> ~260 files
- Release 0.3.8 visible + README v0.3.8 + CHANGELOG [0.3.8]

Lessons (R45 candidate, new in this session):
- R45: regex `^...$` anchored to end-of-line FAILS on CRLF files because
  `$` matches before `\n` only, not `\r\n`. Use `\r?$` OR split-by-lines
  (`-split "\r?\n"` + `-contains`). Same class as R37 (mixed EOL).
  Precedent: 0.8.32a STEP 3 `(?m)^patches/$` matched 0 in CRLF .gitignore.

R43: post-verify uses -contains (count-explicit, CRLF-safe).
R44: marker ASCII-only.
R38: marker .Replace(2026-12-21 13:39:36), no -f.

### 0.8.32b-light-theme-fix.1 - 2026-12-21 13:55:04

Light theme UX fixes from external audit - COMPLETED (chain .32b -> .32b.1).

Chain history:
- .32b FAIL at STEP 1 pre-flight: #E67E22 count = 9, expected 3.
       My assumption was wrong - amber appears 9 times in App.axaml:
         - SystemAccentColor (Light)
         - SystemAccentColorBrush (Light)
         - SystemAccentColor (Dark)
         - SystemAccentColorBrush (Dark)
         - TextBox SelectionBrush
         - Button.statusActive Background
         - ListBoxItem:selected /template/ ContentPresenter
         - ListBoxItem:selected
         - ComboBoxItem:selected /template/ ContentPresenter
       Nothing written (pre-flight failed before backup).
- .32b.1 FINAL: pre-flight #E67E22 count = 9 (was 3), post-verify = 11 (was 5).
       All other STEPs identical.

Changes:
- App.axaml: added TreeViewItem:selected styles (amber #E67E22 bg + White fg),
  fixing blue selection in sidebar (Light theme) - now amber, consistent with Dark
  and with ListBoxItem:selected / ComboBoxItem:selected.
- SettingsView.axaml: 3 mono readouts (blur/dim-light/dim-dark) switched
  Brush.TextMuted -> SystemControlForegroundBaseMediumHighBrush
  (Light: #666666 vs #8A8A8A, Dark: #999999 vs #707070).
- ModelCardView.axaml: 1 mono readout (MinLambertValueText) same change.

Not touched (deferred to next patches):
- Preview background for Light theme (cyclorama darker) - needs cache regeneration
- Inactive TabItem contrast in Settings - subjective
- Scale dropdown/manual single source of truth - separate patch
- Status icons need labels/tooltips/legend - separate patch
- Preview white models on light gradient - B5 deferred

R44: marker ASCII-only.
R43: post-verify explicit counts (11 / 3 / 1).
R38: marker .Replace(2026-12-21 13:55:04).
R45: no regex $ anchors (used literal string Replace + explicit count).

Testing:
- Light theme + Library -> sidebar "All models" is amber now (was blue)
- Light/Dark + Settings -> mono readouts (blur/dim) darker (Light) / lighter (Dark)
- Light/Dark + ModelCard -> MinLambertValueText darker/lighter

### 0.8.32b-light-theme-fix.2 - 2026-12-21 14:03:37

Fix TreeView selected state after .32b.1 (sidebar "All models" looked bad).

Screenshot issues after .32b.1:
- Double highlight: amber fill + blue frame around it
- Square corners (did not match rounded ListBoxItem:selected style)

Root causes:
- .32b.1 set amber Background on BOTH TreeViewItem:selected (root) AND
  /template/ ContentPresenter#PART_HeaderPresenter. Result: double paint.
- Blue border was not from our amber - it was from FocusAdorner (shown
  when selected item receives focus after click) AND/OR from FluentTheme's
  default BorderBrush on Border#PART_LayoutRoot when :selected.
- No CornerRadius set - TreeViewItem default is square (ListBoxItem had
  base style with CornerRadius=8 from earlier).

Changes (App.axaml):
- Base TreeViewItem style (new):
  CornerRadius = 8
  FocusAdorner = {x:Null}   (kill blue focus border)
- TreeViewItem:selected /template/ Border#PART_LayoutRoot (new):
  Background = #E67E22
  BorderBrush = Transparent
  BorderThickness = 0
  CornerRadius = 8
- TreeViewItem:selected /template/ ContentPresenter#PART_HeaderPresenter (kept as fallback):
  Background = #E67E22
- TreeViewItem:selected (simplified):
  Foreground = White  (no Background - moved to PART_LayoutRoot)

Why both PART_LayoutRoot AND ContentPresenter styles kept:
- PART_LayoutRoot is the real container in FluentTheme; override there
  kills the theme's default border/selection.
- ContentPresenter style is a fallback if PART_LayoutRoot does not exist
  in some template variant. Same amber = no visual double.

Expected result:
- Sidebar "All models" -> amber rounded fill, white text, no border,
  no blue outline, matches ListBoxItem:selected look.

Not touched:
- Preview background light theme (cyclorama) - needs cache regen, separate
- Inactive TabItem contrast - deferred
- Scale dropdown/manual single source - separate
- Status icon tooltips/legend - separate

R43: explicit counts + unique anchors.
R44: marker ASCII-only.
R38: marker .Replace(2026-12-21 14:03:37).
R45: no regex $ anchors.

### 0.8.32c-scale-single-source - 2026-12-22 16:08:36

Scale: single source of truth (audit item).

Problem before:
- Dropdown showed preset (e.g. "1:48") + Manual field "1:24" + Apply button.
- What wins on Apply? Unclear from UI.
- Manual input did not visibly change dropdown (still showed a preset).
- Ctor load: if model.ScaleRatio not in presets, manual text set but
  _selectedScale stayed on first preset (bug: dropdown showed 1:6, manual
  "1:17" ignored in TryGetDenom).

Changes:
- Scale.cs:
  - Added static readonly ScalePreset _customPreset("custom", "Custom", 0)
  - SelectedScale getter: _selectedScale ?? _customPreset (never null ->
    dropdown always shows a value; "Custom" when manual)
  - SelectedScale setter:
    - effectiveCurrent comparison via Equals(effectiveCurrent, value)
    - _selectedScale = (value && Denom > 0) ? value : null (Custom = null)
    - if real preset selected AND manual text non-empty -> clear manual,
      raise ManualScaleText, clear ScaleStatus
  - SelectedScaleLabel: SelectedScale?.Label ?? "" (getter never null now)
  - Added ApplyManualScaleTooltip: Loc("Card.Scale.ApplyTooltip",
      "Apply manual scale (recalculate heights)")
  - RefreshScaleChoices: append _customPreset to list; preserve custom state
    (manual non-empty -> stay null/custom; manual empty -> first preset,
    which preserves old fresh-model default)
  - TryGetDenom: guard `_selectedScale != null && _selectedScale.Denominator > 0`
    (custom preset has Denom=0 -> falls through to manual parse)
- ModelCardPageViewModel.cs:
  - ctor: else branch now also sets _selectedScale = null (manual-only model
    starts with Custom dropdown, not first preset)
  - RefreshLocalized: added Raise for ScaleModeLabel, ScaleModeFromRealHeightLabel,
    ScaleModeFromModelHeightLabel, SelectedScaleLabel, ApplyManualScaleTooltip
    (the ScaleMode* were added in .32a.1 but forgotten from RefreshLocalized -
    language switch did not update them)
- ModelCardView.axaml: Apply button ToolTip.Tip="{Binding ApplyManualScaleTooltip}"
- lang/en.json + ru.json: Card.Scale.ApplyTooltip key

Behavior after:
- Pick real preset (e.g. 1:24) -> manual cleared, dropdown = "1:24", heights recalc
- Type manual (e.g. 1:17) -> press Apply -> dropdown = "Custom", manual "1:17",
  ScaleStatus = "Applied: 1:17", heights recalc
- Model loaded with manual ScaleRatio (e.g. "1:17") -> dropdown = "Custom",
  manual "1:17" (not first preset anymore)
- Model loaded with preset ScaleRatio (e.g. "1:48") -> dropdown = "1:48", manual empty
- Fresh model -> first preset (default, preserved) - matches old behavior
- PrototypeType change: custom state preserved if manual non-empty;
  preset state kept if preset still in filtered list; otherwise -> Custom
- Save: unchanged behavior (Save.cs uses _selectedScale?.Denominator? no -
  actually Save.cs does `if (_selectedScale != null) Model.ScaleRatio = ...`
  and since custom = null, falls to ParseManual branch -> works)

Hmm - wait Save.cs concern:
  Save.cs checks `if (_selectedScale != null) Model.ScaleRatio = _selectedScale.Label;`
  If _selectedScale is null (custom) -> falls to ParseManual. OK.
  Our setter ensures _selectedScale = null for custom. So Save.cs works without changes.
  (Confirmed by inspection of prior session Save.cs.)

Not touched:
- ManualScaleText setter auto-recalc (Apply stays explicit commit)
- ScaleCatalog preset list (no new presets)
- Layout / styling of Scale tab

R44: marker ASCII-only.
R43: explicit asserts.
R38: marker .Replace(2026-12-22 16:08:36).
R39: JSON insertion via IndexOf/Substring (Add-JsonScalarKey), no regex on keys.
R45: no `$`-anchored regex.

Testing:
- Card -> Scale tab -> pick 1:24 -> manual cleared, heights recalculated
- Type 1:17 -> Apply -> dropdown shows "Custom", heights recalculated
- Re-open same model -> still shows Custom + 1:17
- Fresh model -> shows 1:6 (first preset default preserved)
- Model with saved manual 1:17 -> opens with Custom + 1:17
- Model with saved preset 1:48 -> opens with 1:48
- Language switch (ru<->en) -> Apply tooltip and Scale input mode labels update
- PrototypeType change with manual set -> Custom preserved

### 0.8.32d-dark-buttons.1 - 2026-12-22 16:33:45

Dark button affordance + primary/secondary hierarchy + amber link (audit #2) - COMPLETED (chain .32d -> .32d.1).

Chain history:
- .32d PARTIAL: STEP 3-6 modified $app.Norm in memory (tokens + Button base style
       swapped to Button.Surface/Button.Rim; hover/pressed tokens).
       STEP 7 anchor FAILED: `app:add-primary-link-styles : anchor not found`.
       My anchor had 4-space indent before <Style Selector="ToggleButton:checked...">
       but actual file has 8-space (nested inside Application.Styles).
       Write-Norm was only at end of STEP 7 -> disk untouched (clean pre-.32d state).
       STEP 8-14 not run.
- .32d.1 FINAL: redo all steps. STEP 7 now uses position-based insert
       (find ToggleButton marker -> detect line indent -> insert Button.primary
       and Button.link styles BEFORE it). Indent-agnostic.

Changes (same as intended .32d):
- App.axaml theme tokens (Light + Dark):
  Light: Button.Surface #FFFFFF, Button.Rim #E2E8F0,
         Button.HoverSurface #E2E8F0, Button.HoverRim #CBD5E1,
         Button.PressedSurface #CBD5E1, Button.PressedRim #94A3B8,
         Accent.LinkBrush #E67E22, Accent.LinkHoverBrush #CC6E1C
  Dark:  Button.Surface #12FFFFFF, Button.Rim #1FFFFFFF,
         Button.HoverSurface #1FFFFFFF, Button.HoverRim #2EFFFFFF,
         Button.PressedSurface #26FFFFFF, Button.PressedRim #38FFFFFF,
         Accent.LinkBrush #E67E22, Accent.LinkHoverBrush #CC6E1C
- App.axaml base Button style: Background/ BorderBrush -> Button.Surface/Button.Rim
- App.axaml hover/pressed styles -> Button.HoverSurface/Button.PressedSurface
- App.axaml new Button.primary class (amber bg #E67E22 + white fg,
  hover #CC6E1C, pressed #B25F18, disabled #66E67E22)
- App.axaml new Button.link class (transparent bg, Accent.LinkBrush fg, Cursor Hand)
- LibraryView: Scan folder button -> Classes="primary"
- ModelCardView: OpenInSlicer/Editor -> Classes="primary"
- ModelCardView: NoSlicer/NoEditor -> Classes="link" (removed inline #5B5BD6 styles)
- SettingsView: Detect accent -> primary (accent was never defined -> was no-op)

Not touched:
- ToggleButton:checked still uses ButtonPressedBrush (unchanged)
- ButtonHoverBrush / ButtonPressedBrush tokens still exist (used elsewhere)
- Palette (violet in dark bg) - per user: keep as-is
- Bbox on card - per user: skip
- Cards / Border.elevated - unchanged

Lessons:
- R46 candidate: XAML Style blocks are indented inside Application.Styles
  (8 spaces for <Style>, 12 for <Setter>), not 4/8. When anchoring on Style
  blocks, ALWAYS verify exact indent via Select-String BEFORE writing anchor
  OR use position-based insert (IndexOf + detect line indent).
  Precedent: 0.8.32d STEP 7 4-space anchor on 8-space block failed.
- R40 confirmed: my .32d modified $app.Norm in memory across STEP 3-6 but saved
  at end of STEP 7 -> lost all work when STEP 7 failed. Fix .32d.1 redoes all.
  Rule: save per-file within the same STEP, or at least at end of each logical
  unit (per Style block), not batched at file end.
- R43: explicit counts.
- R44: marker ASCII-only.
- R38: marker .Replace(2026-12-22 16:33:45).
- R45: no $ anchors in regex.

Testing:
- Light theme: buttons unchanged look (white pills with grey rim)
- Dark theme: buttons visible (translucent white overlay + rim)
- Scan folder (Library) amber primary
- Open in slicer/editor (ModelCard, if configured) amber primary
- Detect (Settings) amber primary
- NoSlicer/NoEditor link buttons amber (was indigo #5B5BD6)

### 0.8.32e-gallery.5 - 2026-12-22 16:57:20

Gallery polish (audit #2 item 5) - COMPLETED (chain .32e -> .32e.1 -> .32e.2 -> .32e.3 -> .32e.4 -> .32e.5).

Chain history:
- .32e   FAIL pre-flight: SystemControlBackgroundBaseLowBrush 4 vs 3 (missed tag chip bg)
- .32e.1 FAIL pre-flight: Content="&#x00D7;" 5 vs 4 (missed tag chip x-button)
- .32e.2 FAIL pre-flight: cx:1-tag-chip-x 0 vs 1 (tag chip Content+Command on same line)
- .32e.3 FAIL pre-flight: cx:AddFileButtonText 0 vs 1 (Text= vs Content=)
- .32e.4 PARTIAL: all STEPs 1-9 passed. App.axaml styles + ModelCardView rewrites
         written to disk. STEP 10 build FAILED with AVLN1000:
         "The input string '4 4' was not in a correct format" x2 (line 197, 278).
         Marker NOT written (STEP 11 not reached).
- .32e.5 FINAL: replace StrokeDashArray="4 4" -> "4,4" (2x). Build OK. Marker.

Root cause of .32e.4 fail: Avalonia DoubleCollection parses comma-separated
("4,4"), NOT space-separated ("4 4") like WPF. I copied WPF syntax from
memory. Lesson: Avalonia XAML != WPF XAML for collection-typed values.

Changes (full .32e scope, applied across .32e.4 + .32e.5):
A. App.axaml - 2 new style groups (position-based insert before ToggleButton):
   - Border.tile Button.removeX -> IsVisible=False; :pointerover -> True
   - Button.dropTile -> transparent, no border, padding 0, cursor Hand, Stretch x4;
     :pointerover/:pressed /template/ ContentPresenter -> Background Transparent
B. ModelCardView.axaml:
   - 3x container bg -> Transparent (context CornerRadius="6")
   - 3x tile bg -> Card.ImageBackground (studio gradient)
   - 3x tile Border: Classes="tile"
   - 3x tile x-Button: Classes="removeX" (context HorizontalAlignment="Right")
   - 2x empty hint TextBlock -> Button Classes="dropTile" with:
     * Rectangle Stretch="Fill" Stroke="#66FFFFFF" StrokeThickness="2"
       StrokeDashArray="4,4" RadiusX="6" RadiusY="6" Fill="Transparent"
     * StackPanel "+" FontSize=32 + TextBlock AddFileButtonText
     * Click=OnAddReference/PhotoClick + IsVisible=!HasReference/PhotoAssets

Preserved (verified):
- Tag chip bg + x-button (Tags tab)
- Fullscreen close x
- 5 x-buttons total
- AddFileButtonText Content= count 2 (original Add buttons) + Text= 2 (dropTiles)
- Other section unchanged
- 256x256 tile size unchanged
- Drag-drop handlers unchanged

Lessons (cumulative):
- R47: grep -Context before count-based pre-flight (missed tag chip 4x)
- R48: context-anchored regex for global replace (CornerRadius=6/12 etc)
- R49: match exact whitespace shape (same-line vs newline for Content/Command)
- R50: Content= vs Text= - check control type before asserting
- R51 (META): after 2 pre-flight fails on same file, run full Select-String
  audit before writing next fix patch
- NEW R52: Avalonia XAML collection values use COMMA ("4,4"), not SPACE ("4 4")
  (WPF convention). StrokeDashArray, Thickness (actually Thickness uses spaces!),
  DoubleCollection, etc. - check per property.
  Precedent: .32e.4 build AVLN1000 "4 4".

Testing:
- Empty Reference -> dashed drop tile (comma-separated dash) + click / drag-drop
- Has tiles -> studio gradient letterbox, hover shows x only
- Tags tab -> tag chip unchanged
- Dark theme -> same

### 0.8.32f-docs-session-close - 2026-12-23 16:55:50

Session close (2026-12-22): docs updated for transfer to new dialog.

Changes:
- docs/HANDOFF.md:
  * Header: Date 2026-12-20 -> 2026-12-22; Companion doc R1-R44 -> R1-R52
  * New section 2.5 (Session 2026-12-22, Phase A: UI System Polish) -
    full summary of 5 chains (repo-hygiene / light-theme-fix / scale-single-
    source / dark-buttons / gallery), audit #2 progress, next session items
- docs/PATCH_FORMAT.md:
  * Section 9: added R45-R52 (CRLF + $, XAML position-based insert,
    grep -Context before count, context-anchored regex, whitespace shape,
    Content vs Text, META audit after 2 fails, Avalonia comma dash)
  * Section 10: added A33-A35 (global replace / count without grep /
    one-missed-count per patch)
- CHANGELOG.md: [Unreleased] populated with post-0.3.8 user-facing changes
  (gallery drop tile, dark buttons, button hierarchy, gallery tiles,
  light theme fixes, scale single source)

No code changes. Binary still 0.3.8 (from .32n).

Session summary (for future reference):
- 0.8.32a-repo-hygiene (.32a/.32a.1): fixed .gitignore (was PowerShell),
  cleaned CHANGELOG HTML markers, untracked patches/ + backups/
- 0.8.32b-light-theme-fix (.32b/.32b.1/.32b.2): sidebar amber, mono readouts
- 0.8.32c-scale-single-source: Scale "Custom" dropdown, single source of truth
- 0.8.32d-dark-buttons (.32d/.32d.1): dark affordance + primary/link classes
- 0.8.32e-gallery (.32e/.32e.1/.32e.2/.32e.3/.32e.4/.32e.5): transparent
  containers, studio gradient tiles, hover-x, dashed drop-tile

Fix-rate: chains with fixes: .32a (1), .32b (2), .32d (1), .32e (5).
Worst chain: .32e - 4 pre-flight fails on same file (ModelCardView.axaml)
before success. Root cause: not grepping actual file for exact markup
(tag chip bg/x-button, whitespace, Content= vs Text=, Avalonia comma).
Lesson: R51 (META audit after 2 pre-flight fails).

Git log this session:
- bbe1536 UX: light theme fixes, scale single source, dark buttons + primary/link
- (pending) UX: scale single source, dark buttons, gallery polish (.32c/e chains)
- d2379ad UX fixes: repo hygiene + light theme (0.8.32a/b chains)
- 3b520d4 Revise README description for clarity and detail (remote web edit)
- c436438 (tag: v0.3.8) Release 0.3.8

Next session:
- 0.8.32f-typography: typo scale, tabular digits, RU clip, light contrast
- 0.8.32g-elevation: e1/e2/e3 tokens, popup shadow
- ModelCardTile badges (audit #1): status dot, file count, extension, tag strip
- Status legend + sidebar filter + counters
- B5-compact-assets-layout, B3 pluralization (deferred), B1 reflection (declined)
- Distribution (GIF, badges, Ko-fi) - deferred by user
- Data reliability: export/import JSON, DB backup, update check
- Features (v0.4): archives, fits-on-bed, open-in-slicer+scale, watch folder

R44: marker ASCII-only.
R38: marker .Replace(2026-12-23 16:55:50), no -f.
R43: explicit asserts / counts.
R45: no $ anchors (grep-free).
R47: doc structure verified by anchors before replace (no count-first).

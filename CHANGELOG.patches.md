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

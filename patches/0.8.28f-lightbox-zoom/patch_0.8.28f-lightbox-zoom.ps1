# patch_0.8.28f-lightbox-zoom.ps1 - Iteration 3.5: mouse wheel zoom (to center) + double-click reset
$version = '0.8.28f-lightbox-zoom'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot "patches\$version"
$backupDir = Join-Path $patchDir 'backup'
$logPath = Join-Path $patchDir "patch_$version.log"
$ErrorActionPreference = 'Stop'
Write-Host "=== MiniCodex patch $version STARTING ==="

New-Item -ItemType Directory -Force -Path $patchDir | Out-Null

function Log {
    param([string]$msg)
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Assert {
    param([string]$name, [bool]$cond)
    if ($cond) { Log "  $name : OK" }
    else { Log "  $name : FAIL"; throw "Assert failed: $name" }
}

function Replace-Exact {
    param([string]$path, [string]$old, [string]$new, [int]$expected = 1)
    $content = [System.IO.File]::ReadAllText($path)
    $cnt = [regex]::Matches($content, [regex]::Escape($old)).Count
    if ($cnt -ne $expected) { throw "Replace-Exact '${path}': expected $expected occurrence(s), found $cnt" }
    $content = $content.Replace($old, $new)
    [System.IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding($false)))
    Log ("  replaced in {0} ({1} occurrence(s))" -f (Split-Path -Leaf $path), $cnt)
}

Set-Location -LiteralPath $projectRoot

$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\LibraryViewModel.cs'
$cbPath = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.Lightbox.cs'
$xamlPath = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.axaml'
$appCsproj = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log "projectRoot = $projectRoot"
Log "vmPath      = $vmPath"
Log "cbPath      = $cbPath"
Log "xamlPath    = $xamlPath"

# STEP 1: backup
Log "STEP 1: backup"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
Copy-Item -LiteralPath $vmPath -Destination (Join-Path $backupDir 'LibraryViewModel.cs') -Force
Copy-Item -LiteralPath $cbPath -Destination (Join-Path $backupDir 'LibraryView.Lightbox.cs') -Force
Copy-Item -LiteralPath $xamlPath -Destination (Join-Path $backupDir 'LibraryView.axaml') -Force
Log "  backed up 3 files"

$vmContent = [System.IO.File]::ReadAllText($vmPath)
$nl = "`r`n"
if (-not $vmContent.Contains("`r`n") -and $vmContent.Contains("`n")) { $nl = "`n" }
$nlDesc = 'CRLF'; if ($nl -eq "`n") { $nlDesc = 'LF' }
Log "  nl=$nlDesc"

# STEP 2: pre-flight
Log "STEP 2: pre-flight checks"

$g1 = [regex]::Matches($vmContent, [regex]::Escape('    public bool LightboxHasMultipleItems => (CurrentLightboxGroup?.Items.Count ?? 0) > 1;')).Count
Log "  gate1: VM LightboxHasMultipleItems anchor = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($vmContent, [regex]::Escape('ZoomLevel')).Count
Log "  gate2: VM ZoomLevel count = $g2 (must be 0)"; Assert "gate2" ($g2 -eq 0)

$g3 = [regex]::Matches($vmContent, [regex]::Escape('public void ZoomIn')).Count
Log "  gate3: VM ZoomIn method count = $g3 (must be 0)"; Assert "gate3" ($g3 -eq 0)

$g4 = [regex]::Matches($vmContent, [regex]::Escape('public void ZoomOut')).Count
Log "  gate4: VM ZoomOut method count = $g4 (must be 0)"; Assert "gate4" ($g4 -eq 0)

$g5 = [regex]::Matches($vmContent, [regex]::Escape('public void ResetZoom')).Count
Log "  gate5: VM ResetZoom method count = $g5 (must be 0)"; Assert "gate5" ($g5 -eq 0)

$cbContent = [System.IO.File]::ReadAllText($cbPath)
$g6 = [regex]::Matches($cbContent, [regex]::Escape('OnLightboxPointerWheel')).Count
Log "  gate6: code-behind OnLightboxPointerWheel count = $g6 (must be 0)"; Assert "gate6" ($g6 -eq 0)

$g7 = [regex]::Matches($cbContent, [regex]::Escape('OnLightboxDoubleTapped')).Count
Log "  gate7: code-behind OnLightboxDoubleTapped count = $g7 (must be 0)"; Assert "gate7" ($g7 -eq 0)

$xamlContent = [System.IO.File]::ReadAllText($xamlPath)
$oldImage = '<Image Source="{Binding LightboxImage}" Stretch="Uniform" Margin="80,60,80,120" HorizontalAlignment="Center" VerticalAlignment="Center"/>'
$g8 = [regex]::Matches($xamlContent, [regex]::Escape($oldImage)).Count
Log "  gate8: XAML old Image anchor = $g8 (must be 1)"; Assert "gate8" ($g8 -eq 1)

# STEP 3: VM - add zoom fields + methods
Log "STEP 3: VM - add zoom fields + methods"

$vmAnchor = '    public bool LightboxHasMultipleItems => (CurrentLightboxGroup?.Items.Count ?? 0) > 1;'
$vmAddLines = @(
    $vmAnchor,
    '',
    '    private const double LightboxMinZoom = 0.5;',
    '    private const double LightboxMaxZoom = 5.0;',
    '    private const double LightboxZoomStep = 0.1;',
    '',
    '    private double _zoomLevel = 1.0;',
    '    public double ZoomLevel',
    '    {',
    '        get => _zoomLevel;',
    '        set',
    '        {',
    '            double clamped = System.Math.Round(value, 2);',
    '            if (clamped < LightboxMinZoom) clamped = LightboxMinZoom;',
    '            if (clamped > LightboxMaxZoom) clamped = LightboxMaxZoom;',
    '            if (System.Math.Abs(_zoomLevel - clamped) > 0.0001) { _zoomLevel = clamped; Raise(); }',
    '        }',
    '    }',
    '',
    '    public void ZoomIn() => ZoomLevel = _zoomLevel + LightboxZoomStep;',
    '    public void ZoomOut() => ZoomLevel = _zoomLevel - LightboxZoomStep;',
    '    public void ResetZoom() => ZoomLevel = 1.0;'
)
$vmAdd = $vmAddLines -join $nl
Replace-Exact $vmPath $vmAnchor $vmAdd 1

# STEP 4: VM - reset zoom on OpenAssetLightbox
Log "STEP 4: VM - reset zoom in OpenAssetLightbox"
$openAnchorLines = @(
    '            LightboxControlsOpacity = 0.0;',
    '            LightboxControlsVisible = false;',
    '            StopLightboxHideTimer();'
)
$openAnchor = $openAnchorLines -join $nl
$openNewLines = @(
    '            LightboxControlsOpacity = 0.0;',
    '            LightboxControlsVisible = false;',
    '            StopLightboxHideTimer();',
    '            ZoomLevel = 1.0;'
)
$openNew = $openNewLines -join $nl
Replace-Exact $vmPath $openAnchor $openNew 1

# STEP 5: VM - reset zoom on CloseLightbox
Log "STEP 5: VM - reset zoom in CloseLightbox"
$closeAnchorLines = @(
    '    private void CloseLightbox()',
    '    {',
    '        StopLightboxHideTimer();',
    '        LightboxControlsOpacity = 0.0;',
    '        LightboxControlsVisible = false;',
    '        DisposeLightboxGroups();'
)
$closeAnchor = $closeAnchorLines -join $nl
$closeNewLines = @(
    '    private void CloseLightbox()',
    '    {',
    '        StopLightboxHideTimer();',
    '        LightboxControlsOpacity = 0.0;',
    '        LightboxControlsVisible = false;',
    '        ZoomLevel = 1.0;',
    '        DisposeLightboxGroups();'
)
$closeNew = $closeNewLines -join $nl
Replace-Exact $vmPath $closeAnchor $closeNew 1

# STEP 6: VM - reset zoom on NextImageAsync
Log "STEP 6: VM - reset zoom in NextImageAsync"
$nextAnchorLines = @(
    '    private async Task NextImageAsync()',
    '    {',
    '        var g = CurrentLightboxGroup;',
    '        if (g == null || g.Items.Count <= 1) return;',
    '        g.CurrentIndex = (g.CurrentIndex + 1) % g.Items.Count;',
    '        await LoadCurrentLightboxBitmapAsync();',
    '        RaiseLightboxTextProps();',
    '    }'
)
$nextAnchor = $nextAnchorLines -join $nl
$nextNewLines = @(
    '    private async Task NextImageAsync()',
    '    {',
    '        var g = CurrentLightboxGroup;',
    '        if (g == null || g.Items.Count <= 1) return;',
    '        ZoomLevel = 1.0;',
    '        g.CurrentIndex = (g.CurrentIndex + 1) % g.Items.Count;',
    '        await LoadCurrentLightboxBitmapAsync();',
    '        RaiseLightboxTextProps();',
    '    }'
)
$nextNew = $nextNewLines -join $nl
Replace-Exact $vmPath $nextAnchor $nextNew 1

# STEP 7: VM - reset zoom on PrevImageAsync
Log "STEP 7: VM - reset zoom in PrevImageAsync"
$prevAnchorLines = @(
    '    private async Task PrevImageAsync()',
    '    {',
    '        var g = CurrentLightboxGroup;',
    '        if (g == null || g.Items.Count <= 1) return;',
    '        g.CurrentIndex = (g.CurrentIndex - 1 + g.Items.Count) % g.Items.Count;',
    '        await LoadCurrentLightboxBitmapAsync();',
    '        RaiseLightboxTextProps();',
    '    }'
)
$prevAnchor = $prevAnchorLines -join $nl
$prevNewLines = @(
    '    private async Task PrevImageAsync()',
    '    {',
    '        var g = CurrentLightboxGroup;',
    '        if (g == null || g.Items.Count <= 1) return;',
    '        ZoomLevel = 1.0;',
    '        g.CurrentIndex = (g.CurrentIndex - 1 + g.Items.Count) % g.Items.Count;',
    '        await LoadCurrentLightboxBitmapAsync();',
    '        RaiseLightboxTextProps();',
    '    }'
)
$prevNew = $prevNewLines -join $nl
Replace-Exact $vmPath $prevAnchor $prevNew 1

# STEP 8: VM - reset zoom on NavigateGroupAsync
Log "STEP 8: VM - reset zoom in NavigateGroupAsync"
$navAnchorLines = @(
    '    private async Task NavigateGroupAsync(int delta)',
    '    {',
    '        if (LightboxGroups.Count <= 1) return;',
    '        int newIdx = (_lightboxGroupIndex + delta + LightboxGroups.Count) % LightboxGroups.Count;',
    '        LightboxGroupIndex = newIdx;',
    '        if (CurrentLightboxGroup != null) CurrentLightboxGroup.CurrentIndex = 0;',
    '        await LoadCurrentLightboxBitmapAsync();',
    '        RaiseLightboxTextProps();',
    '    }'
)
$navAnchor = $navAnchorLines -join $nl
$navNewLines = @(
    '    private async Task NavigateGroupAsync(int delta)',
    '    {',
    '        if (LightboxGroups.Count <= 1) return;',
    '        ZoomLevel = 1.0;',
    '        int newIdx = (_lightboxGroupIndex + delta + LightboxGroups.Count) % LightboxGroups.Count;',
    '        LightboxGroupIndex = newIdx;',
    '        if (CurrentLightboxGroup != null) CurrentLightboxGroup.CurrentIndex = 0;',
    '        await LoadCurrentLightboxBitmapAsync();',
    '        RaiseLightboxTextProps();',
    '    }'
)
$navNew = $navNewLines -join $nl
Replace-Exact $vmPath $navAnchor $navNew 1

# STEP 9: code-behind - add handlers
Log "STEP 9: code-behind - add OnLightboxPointerWheel + OnLightboxDoubleTapped"
$cbAnchorLines = @(
    '    private void OnLightboxPointerMoved(object? sender, Avalonia.Input.PointerEventArgs e)',
    '    {',
    '        if (DataContext is MiniCodex.App.ViewModels.LibraryViewModel vm)',
    '            vm.ShowLightboxControls();',
    '    }',
    '}'
)
$cbAnchor = $cbAnchorLines -join $nl
$cbNewLines = @(
    '    private void OnLightboxPointerMoved(object? sender, Avalonia.Input.PointerEventArgs e)',
    '    {',
    '        if (DataContext is MiniCodex.App.ViewModels.LibraryViewModel vm)',
    '            vm.ShowLightboxControls();',
    '    }',
    '',
    '    private void OnLightboxPointerWheel(object? sender, Avalonia.Input.PointerWheelEventArgs e)',
    '    {',
    '        if (DataContext is not MiniCodex.App.ViewModels.LibraryViewModel vm) return;',
    '        if (e.Delta.Y > 0) vm.ZoomIn();',
    '        else if (e.Delta.Y < 0) vm.ZoomOut();',
    '        e.Handled = true;',
    '        vm.ShowLightboxControls();',
    '    }',
    '',
    '    private void OnLightboxDoubleTapped(object? sender, Avalonia.Input.TappedEventArgs e)',
    '    {',
    '        if (DataContext is not MiniCodex.App.ViewModels.LibraryViewModel vm) return;',
    '        vm.ResetZoom();',
    '        e.Handled = true;',
    '        vm.ShowLightboxControls();',
    '    }',
    '}'
)
$cbNew = $cbNewLines -join $nl
Replace-Exact $cbPath $cbAnchor $cbNew 1

# STEP 10: XAML - wrap Image in Border with ScaleTransform
Log "STEP 10: XAML - wrap Image in Border with ScaleTransform"
$newImageLines = @(
    '<Border ClipToBounds="True" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" Margin="80,60,80,120">',
    '                                    <Image Source="{Binding LightboxImage}" Stretch="Uniform"',
    '                                           HorizontalAlignment="Center" VerticalAlignment="Center"',
    '                                           RenderTransformOrigin="0.5,0.5"',
    '                                           PointerWheelChanged="OnLightboxPointerWheel"',
    '                                           DoubleTapped="OnLightboxDoubleTapped">',
    '                                        <Image.RenderTransform>',
    '                                            <ScaleTransform ScaleX="{Binding ZoomLevel}" ScaleY="{Binding ZoomLevel}"/>',
    '                                        </Image.RenderTransform>',
    '                                    </Image>',
    '                                </Border>'
)
$newImage = $newImageLines -join $nl
Replace-Exact $xamlPath $oldImage $newImage 1

# STEP 11: build gatekeeper
Log "STEP 11: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

# STEP 12: CHANGELOG
Log "STEP 12: prepend CHANGELOG"
if (Test-Path -LiteralPath $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    $clNl = "`r`n"
    if (-not $cl.Contains("`r`n") -and $cl.Contains("`n")) { $clNl = "`n" }
    $marker = '<!-- patch ' + $version + ' applied -->'
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG already contains marker, skip"
    } else {
        $entryLines = @(
            $marker,
            '## 0.8.28f-lightbox-zoom - 2026-12-12',
            '',
            '- Lightbox (Iteration 3.5): mouse wheel zoom to center + double-click reset',
            '  - Zoom range: 0.5x - 5.0x, step 0.1x per wheel tick',
            '  - Mouse wheel: zoom in/out (to center, RenderTransformOrigin 0.5,0.5)',
            '  - Double-click on image: reset zoom to 1.0',
            '  - Zoom reset on image switch (Next/Prev/Navigate group) + open + close',
            '  - ClipToBounds on host Border (no spill into controls)',
            '- LibraryViewModel: ZoomLevel + ZoomIn/ZoomOut/ResetZoom + Min/Max/Step consts',
            '- LibraryView.Lightbox.cs: OnLightboxPointerWheel + OnLightboxDoubleTapped',
            '- LibraryView.axaml: Image wrapped in ClipToBounds Border + ScaleTransform',
            ''
        )
        $entry = $entryLines -join $clNl
        $newCl = $entry + $clNl + $cl
        [System.IO.File]::WriteAllText($changelogPath, $newCl, (New-Object System.Text.UTF8Encoding($false)))
        Log "  prepended CHANGELOG"
    }
} else {
    Log "  CHANGELOG.md not found, skip"
}

Log "=== patch $version DONE ==="
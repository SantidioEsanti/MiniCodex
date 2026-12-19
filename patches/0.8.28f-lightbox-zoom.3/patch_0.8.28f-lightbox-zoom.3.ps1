# patch_0.8.28f-lightbox-zoom.3.ps1 - fix: zoom-to-center via explicit Width/Height in code-behind
$version = '0.8.28f-lightbox-zoom.3'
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

$g1 = [regex]::Matches($vmContent, [regex]::Escape('public double ZoomLevel')).Count
Log "  gate1: VM ZoomLevel prop count = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($vmContent, [regex]::Escape('public void ZoomIn')).Count
Log "  gate2: VM ZoomIn count = $g2 (must be 1)"; Assert "gate2" ($g2 -eq 1)

$xamlContent = [System.IO.File]::ReadAllText($xamlPath)
$g3 = [regex]::Matches($xamlContent, [regex]::Escape('<Viewbox Stretch="Uniform"')).Count
Log "  gate3: XAML Viewbox count = $g3 (must be 1)"; Assert "gate3" ($g3 -eq 1)

$g4 = [regex]::Matches($xamlContent, [regex]::Escape('x:Name="LightboxImageControl"')).Count
Log "  gate4: XAML LightboxImageControl count = $g4 (must be 0)"; Assert "gate4" ($g4 -eq 0)

$g5 = [regex]::Matches($xamlContent, [regex]::Escape('x:Name="LightboxSlot"')).Count
Log "  gate5: XAML LightboxSlot count = $g5 (must be 0)"; Assert "gate5" ($g5 -eq 0)

$cbContent = [System.IO.File]::ReadAllText($cbPath)
$g6 = [regex]::Matches($cbContent, [regex]::Escape('ApplyZoom')).Count
Log "  gate6: code-behind ApplyZoom count = $g6 (must be 0)"; Assert "gate6" ($g6 -eq 0)

$g7 = [regex]::Matches($cbContent, [regex]::Escape('LightboxImageControl')).Count
Log "  gate7: code-behind LightboxImageControl count = $g7 (must be 0)"; Assert "gate7" ($g7 -eq 0)

$g8 = [regex]::Matches($cbContent, [regex]::Escape('using System.ComponentModel;')).Count
Log "  gate8: code-behind System.ComponentModel using = $g8 (must be 0)"; Assert "gate8" ($g8 -eq 0)

# STEP 3: XAML - replace Viewbox block with named Border + Image
Log "STEP 3: XAML - replace Viewbox with named Border + Image"
$oldLines = @(
    '<Border ClipToBounds="True" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" Margin="80,60,80,120"',
    '                                        PointerWheelChanged="OnLightboxPointerWheel"',
    '                                        DoubleTapped="OnLightboxDoubleTapped">',
    '                                    <Viewbox Stretch="Uniform" HorizontalAlignment="Center" VerticalAlignment="Center"',
    '                                             RenderTransformOrigin="0.5,0.5">',
    '                                        <Viewbox.RenderTransform>',
    '                                            <ScaleTransform ScaleX="{Binding ZoomLevel}" ScaleY="{Binding ZoomLevel}"/>',
    '                                        </Viewbox.RenderTransform>',
    '                                        <Image Source="{Binding LightboxImage}" Stretch="None"/>',
    '                                    </Viewbox>',
    '                                </Border>'
)
$oldBlock = $oldLines -join $nl

$newLines = @(
    '<Border x:Name="LightboxSlot" ClipToBounds="True" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" Margin="80,60,80,120"',
    '                                        PointerWheelChanged="OnLightboxPointerWheel"',
    '                                        DoubleTapped="OnLightboxDoubleTapped">',
    '                                    <Image x:Name="LightboxImageControl" Source="{Binding LightboxImage}"',
    '                                           HorizontalAlignment="Center" VerticalAlignment="Center"/>',
    '                                </Border>'
)
$newBlock = $newLines -join $nl
Replace-Exact $xamlPath $oldBlock $newBlock 1

# STEP 4: code-behind - full rewrite (small file, R17)
Log "STEP 4: code-behind - full rewrite of LibraryView.Lightbox.cs"
$cbNewLines = @(
    'using System;',
    'using System.ComponentModel;',
    'using Avalonia;',
    'using Avalonia.Controls;',
    'using Avalonia.Threading;',
    'using MiniCodex.App.ViewModels;',
    '',
    'namespace MiniCodex.App.Views;',
    '',
    'public partial class LibraryView',
    '{',
    '    private LibraryViewModel? _lightboxVm;',
    '',
    '    private void OnLightboxPropertyChanged(object? sender, AvaloniaPropertyChangedEventArgs e)',
    '    {',
    '        if (e.Property != Visual.IsVisibleProperty) return;',
    '        if (e.NewValue is not bool visible || !visible)',
    '        {',
    '            DetachLightboxVm();',
    '            return;',
    '        }',
    '',
    '        AttachLightboxVm();',
    '',
    '        // Popup closes asynchronously; immediate Post may fire while popup still owns focus.',
    '        // 50ms delay guarantees popup close complete, then we activate window and focus lightbox.',
    '        DispatcherTimer.RunOnce(() =>',
    '        {',
    '            (TopLevel.GetTopLevel(this) as Window)?.Activate();',
    '            this.FindControl<Border>("LightboxBorder")?.Focus();',
    '            ApplyZoom();',
    '        }, TimeSpan.FromMilliseconds(50));',
    '    }',
    '',
    '    private void AttachLightboxVm()',
    '    {',
    '        if (_lightboxVm != null) return;',
    '        if (DataContext is LibraryViewModel vm)',
    '        {',
    '            _lightboxVm = vm;',
    '            vm.PropertyChanged += OnLightboxVmPropertyChanged;',
    '        }',
    '    }',
    '',
    '    private void DetachLightboxVm()',
    '    {',
    '        if (_lightboxVm == null) return;',
    '        _lightboxVm.PropertyChanged -= OnLightboxVmPropertyChanged;',
    '        _lightboxVm = null;',
    '    }',
    '',
    '    private void OnLightboxVmPropertyChanged(object? sender, PropertyChangedEventArgs e)',
    '    {',
    '        if (e.PropertyName == nameof(LibraryViewModel.LightboxImage) ||',
    '            e.PropertyName == nameof(LibraryViewModel.ZoomLevel))',
    '        {',
    '            ApplyZoom();',
    '        }',
    '    }',
    '',
    '    private void OnLightboxPointerMoved(object? sender, Avalonia.Input.PointerEventArgs e)',
    '    {',
    '        if (DataContext is LibraryViewModel vm)',
    '            vm.ShowLightboxControls();',
    '    }',
    '',
    '    private void OnLightboxPointerWheel(object? sender, Avalonia.Input.PointerWheelEventArgs e)',
    '    {',
    '        if (DataContext is not LibraryViewModel vm) return;',
    '        if (e.Delta.Y > 0) vm.ZoomIn();',
    '        else if (e.Delta.Y < 0) vm.ZoomOut();',
    '        e.Handled = true;',
    '        vm.ShowLightboxControls();',
    '    }',
    '',
    '    private void OnLightboxDoubleTapped(object? sender, Avalonia.Input.TappedEventArgs e)',
    '    {',
    '        if (DataContext is not LibraryViewModel vm) return;',
    '        vm.ResetZoom();',
    '        e.Handled = true;',
    '        vm.ShowLightboxControls();',
    '    }',
    '',
    '    private void ApplyZoom()',
    '    {',
    '        var img = this.FindControl<Image>("LightboxImageControl");',
    '        var slot = this.FindControl<Border>("LightboxSlot");',
    '        if (img == null || slot == null) return;',
    '        if (DataContext is not LibraryViewModel vm) return;',
    '        var bmp = vm.LightboxImage;',
    '        if (bmp == null) return;',
    '        double slotW = slot.Bounds.Width;',
    '        double slotH = slot.Bounds.Height;',
    '        if (slotW <= 0 || slotH <= 0) return;',
    '        double natW = bmp.PixelSize.Width;',
    '        double natH = bmp.PixelSize.Height;',
    '        if (natW <= 0 || natH <= 0) return;',
    '        double fitScale = Math.Min(slotW / natW, slotH / natH);',
    '        double finalScale = fitScale * vm.ZoomLevel;',
    '        img.Width = natW * finalScale;',
    '        img.Height = natH * finalScale;',
    '    }',
    '}',
    ''
)
$cbNew = $cbNewLines -join $nl
[System.IO.File]::WriteAllText($cbPath, $cbNew, (New-Object System.Text.UTF8Encoding($false)))
Log ("  wrote LibraryView.Lightbox.cs ({0} bytes)" -f ([System.IO.File]::ReadAllBytes($cbPath).Length))

# STEP 5: build gatekeeper
Log "STEP 5: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

# STEP 6: CHANGELOG
Log "STEP 6: prepend CHANGELOG"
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
            '## 0.8.28f-lightbox-zoom.3 - 2026-12-19',
            '',
            '- Fix: zoom-to-center (round 3, R17) - transform-based approaches did not work',
            '  - Removed Viewbox / RenderTransformOrigin / ScaleTransform entirely',
            '  - Code-behind ApplyZoom(): explicit Image.Width/Height = bitmap.PixelSize * fitScale * ZoomLevel',
            '  - Image centered via HorizontalAlignment/VerticalAlignment = Center inside clip slot',
            '  - Subscribed to VM PropertyChanged (LightboxImage, ZoomLevel) -> ApplyZoom',
            '- LibraryView.axaml: LightboxSlot + LightboxImageControl named elements',
            '- LibraryView.Lightbox.cs: full rewrite with ApplyZoom + VM subscription',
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
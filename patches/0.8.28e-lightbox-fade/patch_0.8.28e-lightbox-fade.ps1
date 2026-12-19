# patch_0.8.28e-lightbox-fade.ps1 - Iteration 3.4: auto-hide controls with fade in Lightbox
$version = '0.8.28e-lightbox-fade'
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

$g2 = [regex]::Matches($vmContent, [regex]::Escape('LightboxControlsOpacity')).Count
Log "  gate2: VM LightboxControlsOpacity count = $g2 (must be 0)"; Assert "gate2" ($g2 -eq 0)

$g3 = [regex]::Matches($vmContent, [regex]::Escape('ShowLightboxControls')).Count
Log "  gate3: VM ShowLightboxControls count = $g3 (must be 0)"; Assert "gate3" ($g3 -eq 0)

$g4 = [regex]::Matches($vmContent, [regex]::Escape('_lightboxHideTimer')).Count
Log "  gate4: VM _lightboxHideTimer count = $g4 (must be 0)"; Assert "gate4" ($g4 -eq 0)

$openAnchorLines = @(
    '            IsLightboxOpen = true;',
    '            await LoadCurrentLightboxBitmapAsync();',
    '            RaiseLightboxTextProps();'
)
$openAnchor = $openAnchorLines -join $nl
$g5 = [regex]::Matches($vmContent, [regex]::Escape($openAnchor)).Count
Log "  gate5: VM OpenAssetLightbox anchor = $g5 (must be 1)"; Assert "gate5" ($g5 -eq 1)

$closeAnchorLines = @(
    '    private void CloseLightbox()',
    '    {',
    '        DisposeLightboxGroups();'
)
$closeAnchor = $closeAnchorLines -join $nl
$g6 = [regex]::Matches($vmContent, [regex]::Escape($closeAnchor)).Count
Log "  gate6: VM CloseLightbox anchor = $g6 (must be 1)"; Assert "gate6" ($g6 -eq 1)

$cbContent = [System.IO.File]::ReadAllText($cbPath)
$g7 = [regex]::Matches($cbContent, [regex]::Escape('OnLightboxPointerMoved')).Count
Log "  gate7: code-behind OnLightboxPointerMoved count = $g7 (must be 0)"; Assert "gate7" ($g7 -eq 0)

$xamlContent = [System.IO.File]::ReadAllText($xamlPath)
$g8 = [regex]::Matches($xamlContent, [regex]::Escape('PointerMoved="OnLightboxPointerMoved"')).Count
Log "  gate8: XAML PointerMoved count = $g8 (must be 0)"; Assert "gate8" ($g8 -eq 0)

$g9 = [regex]::Matches($xamlContent, [regex]::Escape('LightboxControlsOpacity')).Count
Log "  gate9: XAML LightboxControlsOpacity count = $g9 (must be 0)"; Assert "gate9" ($g9 -eq 0)

$g10 = [regex]::Matches($xamlContent, [regex]::Escape('<Panel Opacity="{Binding LightboxControlsOpacity}"')).Count
Log "  gate10: XAML Panel-with-opacity count = $g10 (must be 0)"; Assert "gate10" ($g10 -eq 0)

# STEP 3: VM - add fields + methods after LightboxHasMultipleItems
Log "STEP 3: VM - add fields + methods"

$vmAnchor = '    public bool LightboxHasMultipleItems => (CurrentLightboxGroup?.Items.Count ?? 0) > 1;'
$vmAddLines = @(
    $vmAnchor,
    '',
    '    private double _lightboxControlsOpacity = 0;',
    '    public double LightboxControlsOpacity',
    '    {',
    '        get => _lightboxControlsOpacity;',
    '        private set { if (Math.Abs(_lightboxControlsOpacity - value) > 0.005) { _lightboxControlsOpacity = value; Raise(); } }',
    '    }',
    '',
    '    private bool _lightboxControlsVisible;',
    '    public bool LightboxControlsVisible',
    '    {',
    '        get => _lightboxControlsVisible;',
    '        private set { if (_lightboxControlsVisible != value) { _lightboxControlsVisible = value; Raise(); } }',
    '    }',
    '',
    '    private Avalonia.Threading.DispatcherTimer? _lightboxHideTimer;',
    '    private DateTime _lastLightboxMoveUtc = DateTime.MinValue;',
    '',
    '    public void ShowLightboxControls()',
    '    {',
    '        var now = DateTime.UtcNow;',
    '        if ((now - _lastLightboxMoveUtc).TotalMilliseconds < 100) return;',
    '        _lastLightboxMoveUtc = now;',
    '        LightboxControlsOpacity = 1.0;',
    '        LightboxControlsVisible = true;',
    '        RestartLightboxHideTimer();',
    '    }',
    '',
    '    private void RestartLightboxHideTimer()',
    '    {',
    '        if (_lightboxHideTimer == null)',
    '        {',
    '            _lightboxHideTimer = new Avalonia.Threading.DispatcherTimer { Interval = TimeSpan.FromSeconds(3) };',
    '            _lightboxHideTimer.Tick += (_, _) =>',
    '            {',
    '                _lightboxHideTimer?.Stop();',
    '                LightboxControlsOpacity = 0.0;',
    '                LightboxControlsVisible = false;',
    '            };',
    '        }',
    '        _lightboxHideTimer.Stop();',
    '        _lightboxHideTimer.Start();',
    '    }',
    '',
    '    private void StopLightboxHideTimer()',
    '    {',
    '        _lightboxHideTimer?.Stop();',
    '        _lastLightboxMoveUtc = DateTime.MinValue;',
    '    }'
)
$vmAdd = $vmAddLines -join $nl
Replace-Exact $vmPath $vmAnchor $vmAdd 1

# STEP 4: VM - hook in OpenAssetLightbox
Log "STEP 4: VM - hook in OpenAssetLightbox"
$openNewLines = @(
    '            IsLightboxOpen = true;',
    '            await LoadCurrentLightboxBitmapAsync();',
    '            RaiseLightboxTextProps();',
    '            LightboxControlsOpacity = 0.0;',
    '            LightboxControlsVisible = false;',
    '            StopLightboxHideTimer();'
)
$openNew = $openNewLines -join $nl
Replace-Exact $vmPath $openAnchor $openNew 1

# STEP 5: VM - hook in CloseLightbox
Log "STEP 5: VM - hook in CloseLightbox"
$closeNewLines = @(
    '    private void CloseLightbox()',
    '    {',
    '        StopLightboxHideTimer();',
    '        LightboxControlsOpacity = 0.0;',
    '        LightboxControlsVisible = false;',
    '        DisposeLightboxGroups();'
)
$closeNew = $closeNewLines -join $nl
Replace-Exact $vmPath $closeAnchor $closeNew 1

# STEP 6: code-behind - add handler
Log "STEP 6: code-behind - add OnLightboxPointerMoved handler"
$cbAnchorLines = @(
    '        }, TimeSpan.FromMilliseconds(50));',
    '    }',
    '}'
)
$cbAnchor = $cbAnchorLines -join $nl
$cbNewLines = @(
    '        }, TimeSpan.FromMilliseconds(50));',
    '    }',
    '',
    '    private void OnLightboxPointerMoved(object? sender, Avalonia.Input.PointerEventArgs e)',
    '    {',
    '        if (DataContext is MiniCodex.App.ViewModels.LibraryViewModel vm)',
    '            vm.ShowLightboxControls();',
    '    }',
    '}'
)
$cbNew = $cbNewLines -join $nl
Replace-Exact $cbPath $cbAnchor $cbNew 1

# STEP 7: XAML - add PointerMoved attribute on LightboxBorder
Log "STEP 7: XAML - add PointerMoved on LightboxBorder"
$borderOld = '<Border x:Name="LightboxBorder" Focusable="True" PropertyChanged="OnLightboxPropertyChanged" IsVisible="{Binding IsLightboxOpen}" Background="{DynamicResource Brush.OverlayBackdrop}" ZIndex="100">'
$borderNew = '<Border x:Name="LightboxBorder" Focusable="True" PropertyChanged="OnLightboxPropertyChanged" PointerMoved="OnLightboxPointerMoved" IsVisible="{Binding IsLightboxOpen}" Background="{DynamicResource Brush.OverlayBackdrop}" ZIndex="100">'
Replace-Exact $xamlPath $borderOld $borderNew 1

# STEP 8: XAML - open Panel before PrevImage button
Log "STEP 8: XAML - open Panel before PrevImage"
$panelOpenAnchor = '                <Button Command="{Binding PrevImageCommand}"'
$panelOpenLines = @(
    '                <Panel Opacity="{Binding LightboxControlsOpacity}" IsHitTestVisible="{Binding LightboxControlsVisible}">',
    '                    <Panel.Transitions>',
    '                        <Transitions>',
    '                            <DoubleTransition Property="Opacity" Duration="0:0:0.25"/>',
    '                        </Transitions>',
    '                    </Panel.Transitions>',
    '                <Button Command="{Binding PrevImageCommand}"'
)
$panelOpen = $panelOpenLines -join $nl
Replace-Exact $xamlPath $panelOpenAnchor $panelOpen 1

# STEP 9: XAML - close Panel after close button (before </Grid>)
Log "STEP 9: XAML - close Panel after close button"
$panelCloseAnchorLines = @(
    '                        FontWeight="Bold"/>',
    '            </Grid>'
)
$panelCloseAnchor = $panelCloseAnchorLines -join $nl
$panelCloseLines = @(
    '                        FontWeight="Bold"/>',
    '                </Panel>',
    '            </Grid>'
)
$panelClose = $panelCloseLines -join $nl
Replace-Exact $xamlPath $panelCloseAnchor $panelClose 1

# STEP 10: build gatekeeper
Log "STEP 10: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

# STEP 11: CHANGELOG
Log "STEP 11: prepend CHANGELOG"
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
            '## 0.8.28e-lightbox-fade - 2026-12-12',
            '',
            '- Lightbox (Iteration 3.4): auto-hide controls with fade (250ms)',
            '  - All controls (arrows, panel, close) hidden on open',
            '  - Show on PointerMoved (throttle 100ms)',
            '  - Auto-hide after 3s idle (DispatcherTimer)',
            '  - Fade via Panel.Opacity + DoubleTransition (250ms)',
            '  - IsHitTestVisible tracks visibility to prevent clicking invisible controls',
            '- LibraryViewModel: LightboxControlsOpacity/Visible + ShowLightboxControls + timer',
            '- LibraryView.Lightbox.cs: OnLightboxPointerMoved -> vm.ShowLightboxControls()',
            '- LibraryView.axaml: PointerMoved on LightboxBorder, controls wrapped in Panel',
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
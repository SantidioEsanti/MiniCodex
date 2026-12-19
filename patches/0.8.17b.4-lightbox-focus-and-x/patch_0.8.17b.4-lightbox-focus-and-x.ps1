# patch_0.8.17b.4-lightbox-focus-and-x.ps1 - Focus lightbox for Esc + fix X button
Write-Host "=== MiniCodex patch 0.8.17b.4-lightbox-focus-and-x STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.17b.4-lightbox-focus-and-x'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$axFile        = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.axaml'
$csFile        = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.axaml.cs'

New-Item -ItemType Directory -Path $patchDir  -Force | Out-Null
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
if (Test-Path $logPath) { Remove-Item -LiteralPath $logPath -Force }

function Log {
    param([string]$Message)
    $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Message"
    Write-Host $line
    [System.IO.File]::AppendAllText($logPath, "$line`r`n", (New-Object System.Text.UTF8Encoding($false)))
}

function Assert {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) {
        Log "ASSERT FAILED: $Message"
        throw $Message
    }
}

function Replace-Exact {
    param([string]$Content, [string]$Old, [string]$New, [int]$ExpectedCount = 1)
    $cnt = [regex]::Matches($Content, [regex]::Escape($Old)).Count
    if ($cnt -ne $ExpectedCount) {
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount (first 60: '$($Old.Substring(0,[Math]::Min(60,$Old.Length)))')"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"

# STEP 1: Backup
Log "STEP 1: backup 2 files"
Copy-Item -LiteralPath $axFile -Destination (Join-Path $backupDir "LibraryView.axaml.bak_$version") -Force
Copy-Item -LiteralPath $csFile -Destination (Join-Path $backupDir "LibraryView.axaml.cs.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"

$ax = [System.IO.File]::ReadAllText($axFile)
$cs = [System.IO.File]::ReadAllText($csFile)

# 2a: lightbox Border anchor
$borderOld = '        <Border IsVisible="{Binding IsLightboxOpen}" Background="{DynamicResource Brush.OverlayBackdrop}" ZIndex="100">'
$cnt1 = [regex]::Matches($ax, [regex]::Escape($borderOld)).Count
Log "  gate1: lightbox Border anchor count = $cnt1 (must be 1)"
Assert ($cnt1 -eq 1) "lightbox Border anchor count=$cnt1"

# 2b: LightboxBorder not yet named
$cnt2 = [regex]::Matches($ax, [regex]::Escape('x:Name="LightboxBorder"')).Count
Log "  gate2: LightboxBorder name count = $cnt2 (must be 0)"
Assert ($cnt2 -eq 0) "LightboxBorder already named - patch may already be applied"

# 2c: X button (from 3a.1)
$btnOld = '<Button Content="&#x00D7;" Command="{Binding CloseLightboxCommand}" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="20" Background="#80000000" Foreground="White" CornerRadius="16" Width="32" Height="32" FontSize="16"/>'
$cnt3 = [regex]::Matches($ax, [regex]::Escape($btnOld)).Count
Log "  gate3: old X button anchor count = $cnt3 (must be 1)"
Assert ($cnt3 -eq 1) "old X button anchor count=$cnt3"

# 2d: X button with Padding=0 not yet present
$cnt4 = [regex]::Matches($ax, [regex]::Escape('Content="&#x00D7;"') + '.*?Padding="0"').Count
# regex .*? won't match across newlines by default; use inline flag
$cnt4 = [regex]::Matches($ax, '(?s)Content="&#x00D7;".*?Padding="0"').Count
Log "  gate4: X-button Padding=0 count = $cnt4 (must be 0)"
Assert ($cnt4 -eq 0) "X button Padding=0 already present - patch may already be applied"

# 2e: class anchor for code-behind
$classAnchor = 'public partial class LibraryView : UserControl' + "`r`n" + '{' + "`r`n" + '    // --- rubber-band state ---'
$cnt5 = [regex]::Matches($cs, [regex]::Escape($classAnchor)).Count
Log "  gate5: class + brace + comment anchor count = $cnt5 (must be 1)"
Assert ($cnt5 -eq 1) "class anchor count=$cnt5 - structure unexpected"

# 2f: OnVmPropertyChanged not yet present
$cnt6 = [regex]::Matches($cs, [regex]::Escape('OnVmPropertyChanged')).Count
Log "  gate6: OnVmPropertyChanged count = $cnt6 (must be 0)"
Assert ($cnt6 -eq 0) "OnVmPropertyChanged already present - patch may already be applied"

# STEP 3: XAML - add Focusable + x:Name + KeyBindings to lightbox Border
Log "STEP 3: XAML - lightbox Border: add name, Focusable, KeyBindings"
$borderNew = '        <Border x:Name="LightboxBorder" Focusable="True" IsVisible="{Binding IsLightboxOpen}" Background="{DynamicResource Brush.OverlayBackdrop}" ZIndex="100">' + "`r`n" +
             '            <Border.KeyBindings>' + "`r`n" +
             '                <KeyBinding Gesture="Escape" Command="{Binding CloseLightboxCommand}" />' + "`r`n" +
             '            </Border.KeyBindings>'
$ax = Replace-Exact -Content $ax -Old $borderOld -New $borderNew -ExpectedCount 1
Log "  step3: Border modified"

# STEP 4: XAML - replace X button
Log "STEP 4: XAML - restructure X button (Padding=0, centered, FontSize=20)"
$btnNew = @'
<Button Command="{Binding CloseLightboxCommand}"
                        HorizontalAlignment="Right" VerticalAlignment="Top"
                        Margin="20" Width="36" Height="36"
                        Padding="0"
                        CornerRadius="18"
                        Background="#80000000"
                        HorizontalContentAlignment="Center"
                        VerticalContentAlignment="Center"
                        Content="&#x00D7;"
                        Foreground="White"
                        FontSize="20"
                        FontWeight="Bold"/>
'@
$btnNewNorm = $btnNew.Replace("`r`n","`n").Replace("`n","`r`n").TrimEnd()
$ax = Replace-Exact -Content $ax -Old $btnOld -New $btnNewNorm -ExpectedCount 1
Log "  step4: X button restructured"

[System.IO.File]::WriteAllText($axFile, $ax, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote LibraryView.axaml"

# STEP 5: C# - subscribe to VM.PropertyChanged, focus LightboxBorder when open
Log "STEP 5: C# - focus LightboxBorder on IsLightboxOpen=true"
$csNew = @'
public partial class LibraryView : UserControl
{
    protected override void OnDataContextChanged(EventArgs e)
    {
        base.OnDataContextChanged(e);
        if (DataContext is LibraryViewModel oldVm)
            oldVm.PropertyChanged -= OnVmPropertyChanged;
        if (DataContext is LibraryViewModel vm)
            vm.PropertyChanged += OnVmPropertyChanged;
    }

    protected override void OnDetachedFromVisualTree(Avalonia.VisualTreeAttachmentEventArgs e)
    {
        if (DataContext is LibraryViewModel vm)
            vm.PropertyChanged -= OnVmPropertyChanged;
        base.OnDetachedFromVisualTree(e);
    }

    private void OnVmPropertyChanged(object? sender, System.ComponentModel.PropertyChangedEventArgs e)
    {
        if (e.PropertyName == nameof(LibraryViewModel.IsLightboxOpen)
            && sender is LibraryViewModel vm
            && vm.IsLightboxOpen)
        {
            Avalonia.Threading.Dispatcher.UIThread.Post(() =>
            {
                this.FindControl<Border>("LightboxBorder")?.Focus();
            }, Avalonia.Threading.DispatcherPriority.Loaded);
        }
    }

    // --- rubber-band state ---
'@
$csNewNorm = $csNew.Replace("`r`n","`n").Replace("`n","`r`n").TrimEnd()

$cs = Replace-Exact -Content $cs -Old $classAnchor -New $csNewNorm -ExpectedCount 1
[System.IO.File]::WriteAllText($csFile, $cs, (New-Object System.Text.UTF8Encoding($false)))
Log "  step5: code-behind updated"

# STEP 6: Build
Log "STEP 6: build gatekeeper (App.csproj, Debug)"
Push-Location $projectRoot
try {
    $buildOut = & dotnet build 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1
    $buildExit = $LASTEXITCODE
    foreach ($ln in $buildOut) {
        Write-Host $ln
        [System.IO.File]::AppendAllText($logPath, "$ln`r`n", (New-Object System.Text.UTF8Encoding($false)))
    }
} finally {
    Pop-Location
}
Assert ($buildExit -eq 0) "dotnet build failed (exit=$buildExit)"
Log "  build OK"

# STEP 7: CHANGELOG
Log "STEP 7: CHANGELOG"
$marker = '<!-- patch 0.8.17b.4-lightbox-focus-and-x applied -->'
$entry = @'
## 0.8.17b.4 - Esc via focus, X button layout

- Esc root cause: after popup closes (thumbnail click), focus is lost (element removed). Panel.KeyBindings requires focus inside Panel to fire.
- Fix: LightboxBorder now Focusable=True, has its own Border.KeyBindings (Escape -> CloseLightboxCommand). LibraryView subscribes to VM.PropertyChanged; on IsLightboxOpen=true, posts Dispatcher focus on LightboxBorder.
- X button: Padding=0, HorizontalContentAlignment/VerticalContentAlignment=Center, FontSize 16->20, Width 32->36, CornerRadius 16->18. Glyph now centered, no clipping.

'@
if (Test-Path $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    if ($cl.Contains($marker)) { Log "  marker already present - skipping" }
    else {
        $cl2 = $entry + $marker + "`r`n`r`n" + $cl
        [System.IO.File]::WriteAllText($changelogPath, $cl2, (New-Object System.Text.UTF8Encoding($false)))
        Log "  prepended entry + marker"
    }
}

Log ""
Log "=== patch $version DONE ==="
Write-Host ""
Write-Host "Smoke (run manually, R24 absolute path):"
Write-Host "  dotnet run --project 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'"
Write-Host ""
Write-Host "Expected:"
Write-Host "  - Click thumbnail: lightbox opens, focus moves to lightbox."
Write-Host "  - Press Esc: closes."
Write-Host "  - X button: clean, centered, visible."
Write-Host "  - Click X or backdrop: closes."
# patch_0.8.17b.4b-lightbox-focus.ps1 - Focus lightbox for Esc (delayed 50ms, after popup close)
Write-Host "=== MiniCodex patch 0.8.17b.4b-lightbox-focus STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.17b.4b-lightbox-focus'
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
$newCsFile     = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.Lightbox.cs'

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
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"

# STEP 1: Backup
Log "STEP 1: backup LibraryView.axaml"
Copy-Item -LiteralPath $axFile -Destination (Join-Path $backupDir "LibraryView.axaml.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$ax = [System.IO.File]::ReadAllText($axFile)

$newFileExists = Test-Path -LiteralPath $newCsFile
Log "  gate1: LibraryView.Lightbox.cs exists = $newFileExists (must be False)"
Assert (-not $newFileExists) "LibraryView.Lightbox.cs already exists - patch may already be applied"

$borderOld = '        <Border IsVisible="{Binding IsLightboxOpen}" Background="{DynamicResource Brush.OverlayBackdrop}" ZIndex="100">'
$cnt = [regex]::Matches($ax, [regex]::Escape($borderOld)).Count
Log "  gate2: lightbox Border anchor count = $cnt (must be 1)"
Assert ($cnt -eq 1) "lightbox Border anchor count=$cnt"

$cntName = [regex]::Matches($ax, [regex]::Escape('x:Name="LightboxBorder"')).Count
Log "  gate3: LightboxBorder name count = $cntName (must be 0)"
Assert ($cntName -eq 0) "LightboxBorder already named - patch may already be applied"

# STEP 3: Write new partial file
Log "STEP 3: write LibraryView.Lightbox.cs"
$csContent = @'
using System;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Threading;

namespace MiniCodex.App.Views;

public partial class LibraryView
{
    private void OnLightboxPropertyChanged(object? sender, AvaloniaPropertyChangedEventArgs e)
    {
        if (e.Property != Visual.IsVisibleProperty) return;
        if (e.NewValue is not bool visible || !visible) return;

        // Popup closes asynchronously; immediate Post may fire while popup still owns focus.
        // 50ms delay guarantees popup close complete, then we activate window and focus lightbox.
        DispatcherTimer.RunOnce(() =>
        {
            TopLevel.GetTopLevel(this)?.Activate();
            this.FindControl<Border>("LightboxBorder")?.Focus();
        }, TimeSpan.FromMilliseconds(50));
    }
}
'@
[System.IO.File]::WriteAllText($newCsFile, $csContent, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote LibraryView.Lightbox.cs"

# STEP 4: XAML - Border: name + focusable + PropertyChanged + KeyBindings
Log "STEP 4: XAML - Border Focusable + x:Name + PropertyChanged + KeyBindings"
$borderNew = '        <Border x:Name="LightboxBorder" Focusable="True" PropertyChanged="OnLightboxPropertyChanged" IsVisible="{Binding IsLightboxOpen}" Background="{DynamicResource Brush.OverlayBackdrop}" ZIndex="100">' + "`r`n" +
             '            <Border.KeyBindings>' + "`r`n" +
             '                <KeyBinding Gesture="Escape" Command="{Binding CloseLightboxCommand}" />' + "`r`n" +
             '            </Border.KeyBindings>'
$ax = Replace-Exact -Content $ax -Old $borderOld -New $borderNew -ExpectedCount 1
Log "  step4: Border extended"

[System.IO.File]::WriteAllText($axFile, $ax, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote LibraryView.axaml"

# STEP 5: Build
Log "STEP 5: build gatekeeper (App.csproj, Debug)"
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

# STEP 6: CHANGELOG
Log "STEP 6: CHANGELOG"
$marker = '<!-- patch 0.8.17b.4b-lightbox-focus applied -->'
$entry = @'
## 0.8.17b.4b - Focus lightbox after popup closes

- Root cause (confirmed by user): after clicking thumbnail, popup closes async; focus lost -> Panel.KeyBindings never fires.
- Symptom: Esc works only after alt-tab back to window (Windows restores focus).
- Fix: LightboxBorder now x:Name + Focusable=True + PropertyChanged handler.
- New file LibraryView.Lightbox.cs (partial): OnLightboxPropertyChanged -> 50ms DispatcherTimer -> TopLevel.Activate() + LightboxBorder.Focus().
- Delayed 50ms (not DispatcherPriority.Loaded) to guarantee popup fully closed before focusing.
- Belt-and-suspenders: Border.KeyBindings has Escape too (in case Panel.KeyBindings doesn't fire for any reason).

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
Write-Host "  - Click thumbnail: lightbox opens."
Write-Host "  - Press Esc IMMEDIATELY (without alt-tab): closes."
Write-Host "  - Esc twice in a row: closes on first."
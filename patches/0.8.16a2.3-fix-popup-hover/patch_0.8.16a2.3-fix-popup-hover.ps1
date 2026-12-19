# patch_0.8.16a2.3-fix-popup-hover.ps1 - Poll IsPointerOver instead of relying on PointerEntered/Exited in Popup
Write-Host "=== MiniCodex patch 0.8.16a2.3-fix-popup-hover STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.16a2.3-fix-popup-hover'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$axFile        = Join-Path $projectRoot 'src\MiniCodex.App\Views\ModelCardTile.axaml'
$csFile        = Join-Path $projectRoot 'src\MiniCodex.App\Views\ModelCardTile.axaml.cs'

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
Log "STEP 1: backup 2 files"
Copy-Item -LiteralPath $axFile -Destination (Join-Path $backupDir "ModelCardTile.axaml.bak_$version") -Force
Copy-Item -LiteralPath $csFile -Destination (Join-Path $backupDir "ModelCardTile.axaml.cs.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"

$ax = [System.IO.File]::ReadAllText($axFile)
$cs = [System.IO.File]::ReadAllText($csFile)

$cntPopup = [regex]::Matches($ax, [regex]::Escape('        <Popup IsOpen="{Binding IsHovered, Mode=OneWay}"')).Count
Log "  gate1: Popup opening tag count = $cntPopup (must be 1)"
Assert ($cntPopup -eq 1) "Popup opening tag count=$cntPopup"

$cntName = [regex]::Matches($ax, [regex]::Escape('x:Name="CardPopup"')).Count
Log "  gate2: x:Name=CardPopup count = $cntName (must be 0)"
Assert ($cntName -eq 0) "CardPopup already named - patch may already be applied"

$cntOldTick = [regex]::Matches($cs, [regex]::Escape('        if (DataContext is ModelCardViewModel vm)
            vm.IsHovered = false;')).Count
Log "  gate3: old tick body count = $cntOldTick (must be 1)"
Assert ($cntOldTick -eq 1) "old tick body count=$cntOldTick - code-behind may be modified"

# STEP 3: add x:Name to Popup
Log "STEP 3: add x:Name=CardPopup to Popup"
$ax = Replace-Exact -Content $ax `
    -Old '        <Popup IsOpen="{Binding IsHovered, Mode=OneWay}"' `
    -New '        <Popup x:Name="CardPopup" IsOpen="{Binding IsHovered, Mode=OneWay}"' -ExpectedCount 1
[System.IO.File]::WriteAllText($axFile, $ax, (New-Object System.Text.UTF8Encoding($false)))
Log "  step3: XAML updated"

# STEP 4: replace OnHoverExitTick body (poll IsPointerOver)
Log "STEP 4: replace OnHoverExitTick body"
$oldTick = '    private void OnHoverExitTick(object? sender, EventArgs e)
    {
        _hoverExitTimer?.Stop();
        if (DataContext is ModelCardViewModel vm)
            vm.IsHovered = false;
    }'
$newTick = '    private void OnHoverExitTick(object? sender, EventArgs e)
    {
        // 0.8.16a2.3: poll pointer state - Popup pointer events are unreliable in Avalonia 11.2.3.
        if (this.IsPointerOver) return;
        var popup = this.FindControl<Avalonia.Controls.Primitives.Popup>("CardPopup");
        if (popup?.Child is Avalonia.Input.InputElement pe && pe.IsPointerOver) return;

        _hoverExitTimer?.Stop();
        if (DataContext is ModelCardViewModel vm)
            vm.IsHovered = false;
    }'
$cs = Replace-Exact -Content $cs -Old $oldTick -New $newTick -ExpectedCount 1
[System.IO.File]::WriteAllText($csFile, $cs, (New-Object System.Text.UTF8Encoding($false)))
Log "  step4: code-behind updated"

# STEP 5: build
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
$marker = '<!-- patch 0.8.16a2.3-fix-popup-hover applied -->'
$entry = @'
## 0.8.16a2.3 - Popup hover: poll IsPointerOver

- Previous fix relied on PointerEntered on Border inside Popup.Child - unreliable in Avalonia 11.2.3 (Popup renders in separate top-level; pointer events may not propagate to content).
- Fix: DispatcherTimer (100ms) polls this.IsPointerOver + popup.Child.IsPointerOver.
- Popup named CardPopup; FindControl<Popup> used to access Child.
- Close only when pointer is over neither card nor popup.

'@
$cl = [System.IO.File]::ReadAllText($changelogPath)
if (-not $cl.Contains($marker)) {
    $cl2 = $entry + $marker + "`r`n`r`n" + $cl
    [System.IO.File]::WriteAllText($changelogPath, $cl2, (New-Object System.Text.UTF8Encoding($false)))
}
Log "=== patch $version DONE ==="
Write-Host ""
Write-Host "Smoke (run manually, R24 absolute path):"
Write-Host "  dotnet run --project 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'"
Write-Host ""
Write-Host "Expected:"
Write-Host "  - Hover card with assets: popup below, 4 thumbnails."
Write-Host "  - Move mouse into popup: STAYS OPEN (poll detects IsPointerOver)."
Write-Host "  - Move mouse off card and popup: closes after ~100ms."
Write-Host "  - Click thumbnail: opens image file."
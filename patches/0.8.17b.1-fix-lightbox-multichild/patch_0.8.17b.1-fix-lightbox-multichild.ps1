# patch_0.8.17b.1-fix-lightbox-multichild.ps1 - Wrap lightbox content in Grid (single Border child)
Write-Host "=== MiniCodex patch 0.8.17b.1-fix-lightbox-multichild STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.17b.1-fix-lightbox-multichild'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$target        = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.axaml'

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
Log "target      = $target"

# STEP 1: Backup
Log "STEP 1: backup LibraryView.axaml"
Copy-Item -LiteralPath $target -Destination (Join-Path $backupDir "LibraryView.axaml.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)

$oldBlock = @'
        <!-- 0.8.17b: Lightbox overlay for asset viewing -->
        <Border IsVisible="{Binding IsLightboxOpen}" Background="{DynamicResource Brush.OverlayBackdrop}" ZIndex="100">
            <Button Command="{Binding CloseLightboxCommand}" Background="Transparent" BorderThickness="0" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" />
            <Image Source="{Binding LightboxImage}" Stretch="Uniform" Margin="40" HorizontalAlignment="Center" VerticalAlignment="Center" IsHitTestVisible="False"/>
            <Button Content="&#x2715;" Command="{Binding CloseLightboxCommand}" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="20" Background="#80000000" Foreground="White" CornerRadius="16" Width="32" Height="32" FontSize="16"/>
        </Border>
'@
$oldBlockNorm = $oldBlock.Replace("`r`n","`n").Replace("`n","`r`n").TrimEnd()

$cnt1 = [regex]::Matches($content, [regex]::Escape($oldBlockNorm)).Count
Log "  gate1: broken overlay block count = $cnt1 (must be 1)"
Assert ($cnt1 -eq 1) "broken overlay block not found or ambiguous - state unexpected"

$cnt2 = [regex]::Matches($content, [regex]::Escape('<!-- 0.8.17b.1: lightbox fixed (single Border child) -->')).Count
Log "  gate2: fixed overlay marker count = $cnt2 (must be 0)"
Assert ($cnt2 -eq 0) "fixed overlay already present - patch may already be applied"

# STEP 3: replace overlay with Grid-wrapped version
Log "STEP 3: replace overlay (Grid wrapper)"
$newBlock = @'
        <!-- 0.8.17b.1: lightbox fixed (single Border child) -->
        <Border IsVisible="{Binding IsLightboxOpen}" Background="{DynamicResource Brush.OverlayBackdrop}" ZIndex="100">
            <Grid>
                <Button Command="{Binding CloseLightboxCommand}" Background="Transparent" BorderThickness="0" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" />
                <Image Source="{Binding LightboxImage}" Stretch="Uniform" Margin="40" HorizontalAlignment="Center" VerticalAlignment="Center" IsHitTestVisible="False"/>
                <Button Content="&#x2715;" Command="{Binding CloseLightboxCommand}" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="20" Background="#80000000" Foreground="White" CornerRadius="16" Width="32" Height="32" FontSize="16"/>
            </Grid>
        </Border>
'@
$newBlockNorm = $newBlock.Replace("`r`n","`n").Replace("`n","`r`n").TrimEnd()

$content = Replace-Exact -Content $content -Old $oldBlockNorm -New $newBlockNorm -ExpectedCount 1
Log "  replaced [overlay with Grid wrapper]"

[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

# STEP 4: Build
Log "STEP 4: build gatekeeper (App.csproj, Debug)"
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

# STEP 5: CHANGELOG
Log "STEP 5: CHANGELOG"
$marker = '<!-- patch 0.8.17b.1-fix-lightbox-multichild applied -->'
$entry = @'
## 0.8.17b.1 - Fix lightbox multi-child Border

- AVLN3000: Border is ContentControl (single child); 0.8.17b had 3 direct children.
- Fix: wrap in Grid. Children order: bg Button (stretch) -> Image (centered, hit-test disabled) -> close Button (top-right).
- Lesson reinforced: Border / UserControl / Window must have exactly ONE direct child. Same mistake as 0.8.16a2.2.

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
Write-Host "  - Click thumbnail in hover popup -> fullscreen dark overlay with image."
Write-Host "  - Click background or X (top-right) -> closes."
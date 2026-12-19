# patch_0.8.15b-card-redesign.ps1 - Full-file rewrite of ModelCardTile.axaml
Write-Host "=== MiniCodex patch 0.8.15b-card-redesign STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.15b-card-redesign'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$target        = Join-Path $projectRoot 'src\MiniCodex.App\Views\ModelCardTile.axaml'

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

Log "projectRoot = $projectRoot"
Log "target      = $target"

# STEP 1: Backup (R5, R6)
Log "STEP 1: backup ModelCardTile.axaml"
$bkPath = Join-Path $backupDir "ModelCardTile.axaml.bak_$version"
Copy-Item -LiteralPath $target -Destination $bkPath -Force
Log "  backed up -> $bkPath"

# STEP 2: Pre-flight markers (R21, A1, A9; robust to whitespace)
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)
$sha = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
Log "  SHA256 prefix: $($sha.Substring(0,16)) (PACK expected: 83191D20C990EB7C)"
if ($sha.Substring(0,16) -ne '83191D20C990EB7C') {
    Log "  WARN: SHA256 differs from PACK; proceeding on marker gates only"
}

$gate1 = [regex]::Matches($content, [regex]::Escape('RowDefinitions="180,*,Auto"')).Count
Log "  gate1: old RowDefinitions anchor count = $gate1 (must be 1)"
Assert ($gate1 -eq 1) "old RowDefinitions not found - already applied or structure changed"

$gate2 = [regex]::Matches($content, [regex]::Escape('Card.InfoBackground')).Count
Log "  gate2: Card.InfoBackground count = $gate2 (must be 0)"
Assert ($gate2 -eq 0) "Card.InfoBackground already present - patch may already be applied"

$gate3 = [regex]::Matches($content, [regex]::Escape('Source="{Binding PreviewImage}"')).Count
Log "  gate3: PreviewImage binding count = $gate3 (must be >= 1)"
Assert ($gate3 -ge 1) "PreviewImage binding missing - wrong file?"

$gate4 = [regex]::Matches($content, [regex]::Escape('{Binding MoreActionsTooltip}')).Count
Log "  gate4: MoreActionsTooltip binding count = $gate4 (must be >= 1)"
Assert ($gate4 -ge 1) "MoreActionsTooltip binding missing - wrong file?"

# STEP 3: write full new content (R17-precedent for whole-file rewrite)
Log "STEP 3: write full new ModelCardTile.axaml"
$newContent = @'
<UserControl xmlns="https://github.com/avaloniaui"
             xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
             xmlns:vm="clr-namespace:MiniCodex.App.ViewModels"
             x:Class="MiniCodex.App.Views.ModelCardTile"
             x:DataType="vm:ModelCardViewModel" Margin="6,6,6,20" ClipToBounds="False">
    <!-- patch 0.5.0a2 applied -->
    <!-- patch 0.5.6b.2 applied -->
    <!-- patch 0.8.15b-card-redesign applied -->
    <UserControl.Styles>
        <Style Selector="Border.card">
            <Setter Property="BorderBrush" Value="{DynamicResource Border.ThinBrush}"/>
            <Setter Property="BorderThickness" Value="{DynamicResource Border.Thickness.Thin}"/>
        </Style>
        <Style Selector="Border.card.selected">
            <Setter Property="BorderBrush" Value="#E67E22"/>
            <Setter Property="BorderThickness" Value="2"/>
        </Style>
    </UserControl.Styles>
    <Border Classes="card" Classes.selected="{Binding IsSelected}" Width="220" Height="270" CornerRadius="{DynamicResource Radius.Lg}" BoxShadow="{DynamicResource Shadow.Card}" Background="{DynamicResource Brush.Surface}" ClipToBounds="False">
        <Border.ContextMenu>
            <ContextMenu>
                <MenuItem Header="{Binding ContextMenuOpenCard}" Command="{Binding OpenCommand}"/>
                <MenuItem Header="{Binding ContextMenuCopyPath}" Command="{Binding CopyPathCommand}"/>
                <MenuItem Header="{Binding ContextMenuAddTag}" Command="{Binding AddTagCommand}"/>
                <MenuItem Header="{Binding QuickActionShowInFolder}" Command="{Binding ShowInFolderCommand}"/>
                <Separator/>
                <MenuItem Header="{Binding QuickActionToSlicer}" Command="{Binding ToSlicerCommand}" IsEnabled="{Binding CanOpenInSlicer}"/>
                <MenuItem Header="{Binding QuickActionToEditor}" Command="{Binding ToEditorCommand}" IsEnabled="{Binding CanOpenInEditor}"/>
                <Separator/>
                <MenuItem Header="{Binding ContextMenuRemoveFromLibrary}" Command="{Binding RemoveFromLibraryCommand}"/>
            </ContextMenu>
        </Border.ContextMenu>
        <Grid RowDefinitions="*,Auto">
            <Grid Grid.Row="0">
                <Border Background="{DynamicResource Card.ImageBackground}" CornerRadius="11,11,0,0" ClipToBounds="True">
                    <Image Source="{Binding PreviewImage}" Stretch="Uniform"/>
                </Border>

                <Button HorizontalAlignment="Right" VerticalAlignment="Top"
                        Margin="8" Padding="6,0" MinWidth="26" MinHeight="26"
                        Content="&#x22EF;"
                        ToolTip.Tip="{Binding MoreActionsTooltip}"
                        IsVisible="{Binding IsHovered}">
                    <Button.Flyout>
                        <MenuFlyout Placement="BottomEdgeAlignedRight">
                            <MenuItem Header="{Binding ContextMenuOpenCard}" Command="{Binding OpenCommand}"/>
                            <MenuItem Header="{Binding ContextMenuCopyPath}" Command="{Binding CopyPathCommand}"/>
                            <MenuItem Header="{Binding ContextMenuAddTag}" Command="{Binding AddTagCommand}"/>
                            <MenuItem Header="{Binding QuickActionShowInFolder}" Command="{Binding ShowInFolderCommand}"/>
                            <Separator/>
                            <MenuItem Header="{Binding QuickActionToSlicer}" Command="{Binding ToSlicerCommand}" IsEnabled="{Binding CanOpenInSlicer}"/>
                            <MenuItem Header="{Binding QuickActionToEditor}" Command="{Binding ToEditorCommand}" IsEnabled="{Binding CanOpenInEditor}"/>
                            <Separator/>
                            <MenuItem Header="{Binding ContextMenuRemoveFromLibrary}" Command="{Binding RemoveFromLibraryCommand}"/>
                        </MenuFlyout>
                    </Button.Flyout>
                </Button>
            </Grid>

            <Border Grid.Row="1" Background="{DynamicResource Card.InfoBackground}" CornerRadius="0,0,11,11"
                    BorderBrush="{DynamicResource Border.ThinBrush}"
                    BorderThickness="0,1,0,0"
                    Padding="{DynamicResource Padding.CardInfo}">
                <StackPanel Spacing="2">
                    <TextBlock Text="{Binding Title}"
                               FontWeight="Bold" TextTrimming="CharacterEllipsis"
                               FontSize="{DynamicResource FontSize.Sm}"
                               Foreground="{DynamicResource Card.TitleForeground}"/>
                    <Grid ColumnDefinitions="*,Auto">
                        <StackPanel Grid.Column="0" Orientation="Horizontal" Spacing="6">
                            <TextBlock Text="{Binding TotalSizeText}" FontSize="{DynamicResource FontSize.Xs}" Foreground="{DynamicResource Card.MetaForeground}"/>
                            <TextBlock Text="&#x2022;" FontSize="{DynamicResource FontSize.Xs}" Foreground="{DynamicResource Card.MetaForeground}"/>
                            <TextBlock Text="{Binding PolygonsText}" FontSize="{DynamicResource FontSize.Xs}" Foreground="{DynamicResource Card.MetaForeground}"/>
                            <TextBlock Text="&#x2022;" FontSize="{DynamicResource FontSize.Xs}" Foreground="{DynamicResource Card.MetaForeground}" IsVisible="{Binding HasMultipleFiles}"/>
                            <TextBlock Text="{Binding FileCountText}" FontSize="{DynamicResource FontSize.Xs}" Foreground="{DynamicResource Card.MetaForeground}" IsVisible="{Binding HasMultipleFiles}"/>
                        </StackPanel>
                        <TextBlock Grid.Column="1" Text="{Binding StatusText}" FontSize="{DynamicResource FontSize.Xs}" Foreground="{DynamicResource Card.MetaForeground}"/>
                    </Grid>
                </StackPanel>
            </Border>
        </Grid>
    </Border>
</UserControl>
'@

[System.IO.File]::WriteAllText($target, $newContent, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target ($($newContent.Length) chars)"

# STEP 4: build gatekeeper (R19, R22, Debug)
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

# STEP 5: CHANGELOG (R10)
Log "STEP 5: CHANGELOG prepend entry + marker"
$marker = '<!-- patch 0.8.15b-card-redesign applied -->'
$entry = @'
## 0.8.15b - ModelCardTile redesign (permanent info panel)

- Full-file rewrite (previous surgical attempt failed on whitespace anchor).
- Empty frame removed: image fills Row 0.
- Info panel (always visible) in Row 1: Title, Size, Polygons, FileCount, Status.
- Hover overlay removed (info no longer blocks preview).
- Tokens used: Brush.Surface, Border.ThinBrush, Radius.Lg, Card.*, FontSize.*, Padding.CardInfo.
- Height 260 -> 270; preview area effectively larger.
- Hover ... button kept for quick actions.

'@
if (Test-Path $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    if ($cl.Contains($marker)) {
        Log "  marker already present - skipping CHANGELOG"
    } else {
        $cl2 = $entry + $marker + "`r`n`r`n" + $cl
        [System.IO.File]::WriteAllText($changelogPath, $cl2, (New-Object System.Text.UTF8Encoding($false)))
        Log "  prepended entry + marker"
    }
} else {
    Log "  WARN: CHANGELOG.md not found - skipping"
}

Log ""
Log "=== patch $version DONE ==="
Write-Host ""
Write-Host "Smoke (run manually, R24 absolute path):"
Write-Host "  dotnet run --project 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'"
Write-Host ""
Write-Host "Expected: cards with white bottom info panel, no empty frame, larger preview."
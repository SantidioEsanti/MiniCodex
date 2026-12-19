# patch_0.8.16a2-asset-overlay-ui.ps1 - Add hover overlay to card UI
Write-Host "=== MiniCodex patch 0.8.16a2-asset-overlay-ui STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.16a2-asset-overlay-ui'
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

# STEP 1: Backup
Log "STEP 1: backup ModelCardTile.axaml"
Copy-Item -LiteralPath $target -Destination (Join-Path $backupDir "ModelCardTile.axaml.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)

$cntApplied = [regex]::Matches($content, [regex]::Escape('CardRoot')).Count
Assert ($cntApplied -eq 0) "CardRoot already present - patch may already be applied"

$cntCard = [regex]::Matches($content, [regex]::Escape('    <Border Classes="card"')).Count
Assert ($cntCard -eq 1) "Card Border anchor count=$cntCard"

# STEP 3: write full new ModelCardTile.axaml
Log "STEP 3: write full new ModelCardTile.axaml"
$newContent = @'
<UserControl xmlns="https://github.com/avaloniaui"
             xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
             xmlns:vm="clr-namespace:MiniCodex.App.ViewModels"
             x:Class="MiniCodex.App.Views.ModelCardTile"
             x:DataType="vm:ModelCardViewModel" Margin="0" ClipToBounds="False">
    <!-- patch 0.5.0a2 applied -->
    <!-- patch 0.5.6b.2 applied -->
    <!-- patch 0.8.16a2-asset-overlay-ui applied -->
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
    <Grid>
        <Border x:Name="CardRoot" Classes="card" Classes.selected="{Binding IsSelected}" Width="220" Height="270" CornerRadius="{DynamicResource Radius.Lg}" BoxShadow="{DynamicResource Shadow.Card}" Background="{DynamicResource Brush.Surface}" ClipToBounds="False">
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

                    <!-- 0.8.15d.1: quick actions disabled; set IsVisible="{Binding IsHovered}" to re-enable -->
                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Bottom"
                                Margin="8" Spacing="4" IsVisible="False">
                        <Button Command="{Binding ToSlicerCommand}" IsVisible="{Binding CanOpenInSlicer}"
                                ToolTip.Tip="{Binding QuickActionToSlicer}" Content="Slicer"
                                Padding="6,2" Background="#CC000000" Foreground="White" FontSize="11" BorderThickness="0" CornerRadius="4"/>
                        <Button Command="{Binding ToEditorCommand}" IsVisible="{Binding CanOpenInEditor}"
                                ToolTip.Tip="{Binding QuickActionToEditor}" Content="Editor"
                                Padding="6,2" Background="#CC000000" Foreground="White" FontSize="11" BorderThickness="0" CornerRadius="4"/>
                        <Button Command="{Binding ShowInFolderCommand}"
                                ToolTip.Tip="{Binding QuickActionShowInFolder}" Content="Folder"
                                Padding="6,2" Background="#CC000000" Foreground="White" FontSize="11" BorderThickness="0" CornerRadius="4"/>
                    </StackPanel>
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

        <!-- 0.8.16a2: hover overlay for associated files (ZIndex=10, Margin hangs it below) -->
        <Border IsVisible="{Binding IsHovered}" ZIndex="10" VerticalAlignment="Bottom" Margin="0,0,0,-70"
                Width="220" Padding="8" Background="{DynamicResource Card.InfoBackground}"
                CornerRadius="0,0,11,11" BorderBrush="{DynamicResource Border.ThinBrush}"
                BorderThickness="0,0,1,1">
            <StackPanel>
                <ItemsControl ItemsSource="{Binding HoverAssets}">
                    <ItemsControl.ItemsPanel>
                        <ItemsPanelTemplate>
                            <WrapPanel Orientation="Horizontal" />
                        </ItemsPanelTemplate>
                    </ItemsControl.ItemsPanel>
                    <ItemsControl.ItemTemplate>
                        <DataTemplate>
                            <Button Command="{Binding OpenCommand}" Margin="0,0,4,4" Padding="0" CornerRadius="4" ClipToBounds="True" Background="Transparent" Width="46" Height="46" ToolTip.Tip="{Binding Asset.AbsolutePath}">
                                <Image Source="{Binding Thumbnail}" Stretch="UniformToFill" Width="46" Height="46"/>
                            </Button>
                        </DataTemplate>
                    </ItemsControl.ItemTemplate>
                </ItemsControl>
            </StackPanel>
        </Border>
    </Grid>
</UserControl>
'@

[System.IO.File]::WriteAllText($target, $newContent, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target ($($newContent.Length) chars)"

# STEP 4: build gatekeeper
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
$marker = '<!-- patch 0.8.16a2-asset-overlay-ui applied -->'
$entry = @'
## 0.8.16a2 - Asset overlay UI (hover expansion)

- ModelCardTile wrapped in Grid, card root named CardRoot.
- Added hover overlay Border: IsVisible bound to IsHovered, ZIndex=10.
- Overlay uses Margin="0,0,0,-70" to hang below the info panel.
- Shows up to 4 thumbnails via ItemsControl + WrapPanel.
- Click opens the card (via OpenCommand).
- ClipToBounds="False" on UserControl ensures overlay is visible.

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
}

Log ""
Log "=== patch $version DONE ==="
Write-Host ""
Write-Host "Smoke (run manually, R24 absolute path):"
Write-Host "  dotnet run --project 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'"
Write-Host ""
Write-Host "Expected: hover on a card with associated images shows a small panel below the card with thumbnails."
Write-Host "Hover exit hides the panel. Clicking a thumbnail opens the card."
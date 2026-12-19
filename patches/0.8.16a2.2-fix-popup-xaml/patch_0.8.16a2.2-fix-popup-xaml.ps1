# patch_0.8.16a2.2-fix-popup-xaml.ps1 - Fix Popup: single root child + Popup.Child, no ShouldUseOverlayLayer
Write-Host "=== MiniCodex patch 0.8.16a2.2-fix-popup-xaml STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.16a2.2-fix-popup-xaml'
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

$cntBroken = [regex]::Matches($content, [regex]::Escape('ShouldUseOverlayLayer="True"')).Count
Log "  gate1: ShouldUseOverlayLayer count = $cntBroken (must be 1 - broken state)"
Assert ($cntBroken -eq 1) "ShouldUseOverlayLayer count=$cntBroken - already fixed or unexpected"

$cntFix = [regex]::Matches($content, [regex]::Escape('<Popup.Child>')).Count
Log "  gate2: Popup.Child count = $cntFix (must be 0)"
Assert ($cntFix -eq 0) "Popup.Child already present - patch may already be applied"

# STEP 3: full rewrite of ModelCardTile.axaml
Log "STEP 3: rewrite ModelCardTile.axaml (single root child, Popup.Child, no ShouldUseOverlayLayer)"
$newContent = @'
<UserControl xmlns="https://github.com/avaloniaui"
             xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
             xmlns:vm="clr-namespace:MiniCodex.App.ViewModels"
             x:Class="MiniCodex.App.Views.ModelCardTile"
             x:DataType="vm:ModelCardViewModel" Margin="0" ClipToBounds="False">
    <!-- patch 0.5.0a2 applied -->
    <!-- patch 0.5.6b.2 applied -->
    <!-- patch 0.8.16a2.2-fix-popup-xaml applied -->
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

        <!-- 0.8.16a2.2: hover overlay via Popup, single root Grid above -->
        <Popup IsOpen="{Binding IsHovered, Mode=OneWay}"
               IsLightDismissEnabled="False"
               Focusable="False"
               PlacementTarget="{Binding #CardRoot}"
               Placement="Bottom"
               HorizontalOffset="0"
               VerticalOffset="0">
            <Popup.Child>
                <Border IsVisible="{Binding HasHoverAssets}"
                        PointerEntered="OnPopupPointerEntered"
                        PointerExited="OnPopupPointerExited"
                        Width="220" Padding="8"
                        Background="{DynamicResource Card.InfoBackground}"
                        CornerRadius="0,0,11,11"
                        BorderBrush="{DynamicResource Border.ThinBrush}"
                        BorderThickness="0,0,1,1">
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
                </Border>
            </Popup.Child>
        </Popup>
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
$marker = '<!-- patch 0.8.16a2.2-fix-popup-xaml applied -->'
$entry = @'
## 0.8.16a2.2 - Fix Popup XAML (single root child, explicit Popup.Child)

- AVLN3000: UserControl content multiple assignments - wrapped Grid+Popup in single Grid root.
- AVLN2000: ShouldUseOverlayLayer not in Avalonia 11.2.3 - removed.
- Popup content wrapped in explicit <Popup.Child> element for unambiguous API.
- No code-behind changes (0.8.16a2.1 already correct).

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
Write-Host "Expected:"
Write-Host "  - Hover card with associated images: popup appears BELOW, overlapping next row."
Write-Host "  - Card without associated images: no popup."
Write-Host "  - Click thumbnail: opens image file (not card)."
Write-Host "  - Move from card to popup: stays open (150ms grace from a2.1)."
Write-Host "  - Hover exit: popup closes after 150ms."
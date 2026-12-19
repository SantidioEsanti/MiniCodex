# patch_0.8.16a2.1-fix-overlay-popup.ps1 - Popup overlay + file-open on click + hide when empty
Write-Host "=== MiniCodex patch 0.8.16a2.1-fix-overlay-popup STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.16a2.1-fix-overlay-popup'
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
$thumbFile     = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\CardAssetThumbnail.cs'
$mvmFile       = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardViewModel.cs'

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
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount (first 40: '$($Old.Substring(0,[Math]::Min(40,$Old.Length)))')"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"

# STEP 1: Backup (R5, R6)
Log "STEP 1: backup 4 files"
foreach ($f in @($axFile, $csFile, $thumbFile, $mvmFile)) {
    $name = Split-Path -Leaf $f
    Copy-Item -LiteralPath $f -Destination (Join-Path $backupDir "$name.bak_$version") -Force
}
Log "  backed up 4 files"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"

$mvm = [System.IO.File]::ReadAllText($mvmFile)
$thumbOld = [System.IO.File]::ReadAllText($thumbFile)

$cnt1 = [regex]::Matches($mvm, [regex]::Escape('    public ObservableCollection<CardAssetThumbnail> HoverAssets { get; } = new();')).Count
Log "  gate1: HoverAssets property count = $cnt1 (must be 1)"
Assert ($cnt1 -eq 1) "HoverAssets property count=$cnt1"

$cnt2 = [regex]::Matches($mvm, [regex]::Escape('HoverAssets.Add(new CardAssetThumbnail(img, _ => OpenCommand.Execute(null)));')).Count
Log "  gate2: HoverAssets.Add call count = $cnt2 (must be 1)"
Assert ($cnt2 -eq 1) "HoverAssets.Add call count=$cnt2"

$cnt3 = [regex]::Matches($mvm, [regex]::Escape('public bool HasHoverAssets =>')).Count
Log "  gate3: HasHoverAssets count = $cnt3 (must be 0)"
Assert ($cnt3 -eq 0) "HasHoverAssets already present - patch may already be applied"

$cnt4 = [regex]::Matches($thumbOld, [regex]::Escape('public CardAssetThumbnail(Asset asset, Action<Asset> onOpen)')).Count
Log "  gate4: CardAssetThumbnail ctor count = $cnt4 (must be 1)"
Assert ($cnt4 -eq 1) "CardAssetThumbnail ctor count=$cnt4"

# STEP 3: Modify ModelCardViewModel.cs (add HasHoverAssets + raise)
Log "STEP 3: modify ModelCardViewModel.cs"

$mvm = Replace-Exact -Content $mvm `
    -Old '    public ObservableCollection<CardAssetThumbnail> HoverAssets { get; } = new();' `
    -New '    public bool HasHoverAssets => HoverAssets.Count > 0;
    public ObservableCollection<CardAssetThumbnail> HoverAssets { get; } = new();' -ExpectedCount 1
Log "  step3a: added HasHoverAssets"

$mvm = Replace-Exact -Content $mvm `
    -Old 'HoverAssets.Add(new CardAssetThumbnail(img, _ => OpenCommand.Execute(null)));' `
    -New 'HoverAssets.Add(new CardAssetThumbnail(img));
                    Raise(nameof(HasHoverAssets));' -ExpectedCount 1
Log "  step3b: replaced Add call + raise"

[System.IO.File]::WriteAllText($mvmFile, $mvm, (New-Object System.Text.UTF8Encoding($false)))

# STEP 4: Rewrite CardAssetThumbnail.cs (open file directly)
Log "STEP 4: rewrite CardAssetThumbnail.cs"
$thumbNew = @'
using System.ComponentModel;
using System.Runtime.CompilerServices;
using System.Windows.Input;
using Avalonia.Media.Imaging;
using MiniCodex.Core.Models;

namespace MiniCodex.App.ViewModels;

public class CardAssetThumbnail : INotifyPropertyChanged
{
    public event PropertyChangedEventHandler? PropertyChanged;
    private void Raise([CallerMemberName] string? name = null) => PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));

    public Asset Asset { get; }
    public ICommand OpenCommand { get; }
    private Bitmap? _thumbnail;
    public Bitmap? Thumbnail { get => _thumbnail; private set { _thumbnail = value; Raise(); } }

    public CardAssetThumbnail(Asset asset)
    {
        Asset = asset;
        OpenCommand = new RelayCommand(() =>
        {
            try
            {
                System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(Asset.AbsolutePath) { UseShellExecute = true });
            }
            catch { }
        });
        _ = LoadThumbnailAsync();
    }

    private async Task LoadThumbnailAsync()
    {
        if (!System.IO.File.Exists(Asset.AbsolutePath)) return;
        try
        {
            var bmp = await Task.Run(() =>
            {
                using var stream = System.IO.File.OpenRead(Asset.AbsolutePath);
                return Bitmap.DecodeToWidth(stream, 128);
            });
            if (bmp != null) Thumbnail = bmp;
        }
        catch { }
    }
}
'@
[System.IO.File]::WriteAllText($thumbFile, $thumbNew, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote CardAssetThumbnail.cs"

# STEP 5: Rewrite ModelCardTile.axaml.cs (add popup hover handlers + timer)
Log "STEP 5: rewrite ModelCardTile.axaml.cs"
$csNew = @'
using System;
using Avalonia.Controls;
using Avalonia.Input;
using MiniCodex.App.ViewModels;

namespace MiniCodex.App.Views;

public partial class ModelCardTile : UserControl
{
    private DateTime _lastHoverUpdate = DateTime.MinValue;
    private Avalonia.Threading.DispatcherTimer? _hoverExitTimer;

    public ModelCardTile()
    {
        InitializeComponent();
        DoubleTapped += OnDoubleTapped;
    }

    private void OnDoubleTapped(object? sender, TappedEventArgs e)
    {
        if (DataContext is ModelCardViewModel vm)
        {
            if (vm.OpenCommand.CanExecute(null))
                vm.OpenCommand.Execute(null);
            e.Handled = true;
        }
    }

    protected override void OnPointerEntered(PointerEventArgs e)
    {
        base.OnPointerEntered(e);
        _hoverExitTimer?.Stop();
        if (DataContext is ModelCardViewModel vm)
        {
            vm.IsHovered = true;
            vm.EnsureHoverAssetsLoaded();
        }
    }

    protected override void OnPointerExited(PointerEventArgs e)
    {
        base.OnPointerExited(e);
        StartHoverExitTimer();
        _lastHoverUpdate = DateTime.MinValue;
    }

    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        if (DataContext is not ModelCardViewModel vm) return;
        if (!vm.IsHovered || !vm.HasRotation) return;

        var now = DateTime.UtcNow;
        if ((now - _lastHoverUpdate).TotalMilliseconds < 50) return;

        var pos = e.GetPosition(this);
        var width = Bounds.Width;
        if (width <= 0) return;

        var relative = Math.Clamp(pos.X / width, 0.0, 0.9999);
        var index = (int)(relative * 4);
        vm.RotateTo(index);
        _lastHoverUpdate = now;
    }

    private void OnPopupPointerEntered(object? sender, PointerEventArgs e)
    {
        _hoverExitTimer?.Stop();
    }

    private void OnPopupPointerExited(object? sender, PointerEventArgs e)
    {
        StartHoverExitTimer();
    }

    private void StartHoverExitTimer()
    {
        _hoverExitTimer ??= new Avalonia.Threading.DispatcherTimer { Interval = TimeSpan.FromMilliseconds(150) };
        _hoverExitTimer.Stop();
        _hoverExitTimer.Tick -= OnHoverExitTick;
        _hoverExitTimer.Tick += OnHoverExitTick;
        _hoverExitTimer.Start();
    }

    private void OnHoverExitTick(object? sender, EventArgs e)
    {
        _hoverExitTimer?.Stop();
        if (DataContext is ModelCardViewModel vm)
            vm.IsHovered = false;
    }
}
'@
[System.IO.File]::WriteAllText($csFile, $csNew, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote ModelCardTile.axaml.cs"

# STEP 6: Rewrite ModelCardTile.axaml (Popup instead of Border)
Log "STEP 6: rewrite ModelCardTile.axaml"
$axNew = @'
<UserControl xmlns="https://github.com/avaloniaui"
             xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
             xmlns:vm="clr-namespace:MiniCodex.App.ViewModels"
             x:Class="MiniCodex.App.Views.ModelCardTile"
             x:DataType="vm:ModelCardViewModel" Margin="0" ClipToBounds="False">
    <!-- patch 0.5.0a2 applied -->
    <!-- patch 0.5.6b.2 applied -->
    <!-- patch 0.8.16a2.1-fix-overlay-popup applied -->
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
    </Grid>

    <!-- 0.8.16a2.1: hover overlay as Popup (escapes repeater ZIndex, tracks hover) -->
    <Popup IsOpen="{Binding IsHovered, Mode=OneWay}" IsLightDismissEnabled="False" Focusable="False"
           PlacementTarget="{Binding #CardRoot}" Placement="Bottom"
           HorizontalOffset="0" VerticalOffset="0" ShouldUseOverlayLayer="True">
        <Border IsVisible="{Binding HasHoverAssets}"
                PointerEntered="OnPopupPointerEntered" PointerExited="OnPopupPointerExited"
                Width="220" Padding="8" Background="{DynamicResource Card.InfoBackground}"
                CornerRadius="0,0,11,11" BorderBrush="{DynamicResource Border.ThinBrush}"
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
    </Popup>
</UserControl>
'@
[System.IO.File]::WriteAllText($axFile, $axNew, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote ModelCardTile.axaml"

# STEP 7: Build
Log "STEP 7: build gatekeeper (App.csproj, Debug)"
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

# STEP 8: CHANGELOG
Log "STEP 8: CHANGELOG"
$marker = '<!-- patch 0.8.16a2.1-fix-overlay-popup applied -->'
$entry = @'
## 0.8.16a2.1 - Overlay via Popup, thumbnail click opens file

- Fixed: panel rendered behind next row. Now uses Popup (ShouldUseOverlayLayer=true) to escape repeater ZIndex.
- Fixed: thumbnail click opened card instead of the file. CardAssetThumbnail.OpenCommand now opens the asset file in default viewer.
- Fixed: panel shown when empty. Now Border.IsVisible bound to HasHoverAssets (new property in ModelCardViewModel).
- Added 150ms hover-exit grace period (DispatcherTimer) so mouse can move from card to popup without closing.
- Popup pointer entered/exited handlers keep popup open while mouse is over panel.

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
Write-Host "  - Hover card with associated images: popup appears BELOW, overlapping next row."
Write-Host "  - Move mouse from card to popup: panel stays open (150ms grace)."
Write-Host "  - Click thumbnail: opens the image file, NOT the card."
Write-Host "  - Card without associated images: no popup appears."
# patch_0.8.3-virtualize.ps1 - Virtualize library card list: ItemsControl+WrapPanel to ItemsRepeater+UniformGridLayout

$version = '0.8.3-virtualize'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.8.3-virtualize STARTING ==="
$ErrorActionPreference = 'Stop'

function Log {
    param([string]$msg)
    $line = '[' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '] ' + $msg
    Write-Host $line
    [System.IO.File]::AppendAllText($logPath, $line + [Environment]::NewLine, [System.Text.Encoding]::UTF8)
}

function Assert {
    param([bool]$cond, [string]$msg)
    if (-not $cond) { throw ("ASSERT FAILED: " + $msg) }
}

function Replace-Exact {
    param([string]$path, [string]$old, [string]$new, [string]$label)
    if (-not (Test-Path -LiteralPath $path)) { throw ("file missing: " + $path) }
    $bytes = [System.IO.File]::ReadAllBytes($path)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $content = [System.IO.File]::ReadAllText($path)
    $isCrlf = $content.Contains("`r`n")
    $contentNorm = $content -replace "`r`n", "`n"
    $oldNorm = $old -replace "`r`n", "`n"
    $newNorm = $new -replace "`r`n", "`n"
    $cnt = [regex]::Matches($contentNorm, [regex]::Escape($oldNorm)).Count
    Assert ($cnt -eq 1) ("Replace-Exact [" + $label + "]: expected 1, found " + $cnt)
    $newContentNorm = $contentNorm.Replace($oldNorm, $newNorm)
    $newContent = $newContentNorm
    if ($isCrlf) { $newContent = $newContent -replace "`n", "`r`n" }
    $enc = [System.Text.UTF8Encoding]::new($hasBom)
    [System.IO.File]::WriteAllText($path, $newContent, $enc)
    Log ("  replaced [" + $label + "]")
}

if (-not (Test-Path -LiteralPath $patchDir)) { New-Item -ItemType Directory -Force -Path $patchDir | Out-Null }
if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Force -Path $backupDir | Out-Null }
Set-Location -LiteralPath $projectRoot

$xamlPath = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.axaml'
$csPath = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.axaml.cs'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log ("projectRoot=" + $projectRoot + " version=" + $version)
Log ("backupDir=" + $backupDir)

Log "STEP 1: backup"
Assert (Test-Path -LiteralPath $xamlPath) ("missing " + $xamlPath)
Assert (Test-Path -LiteralPath $csPath) ("missing " + $csPath)
Copy-Item -LiteralPath $xamlPath -Destination (Join-Path $backupDir 'LibraryView.axaml') -Force
Copy-Item -LiteralPath $csPath -Destination (Join-Path $backupDir 'LibraryView.axaml.cs') -Force
Log "  backup LibraryView.axaml"
Log "  backup LibraryView.axaml.cs"
if (Test-Path -LiteralPath $changelogPath) {
    Copy-Item -LiteralPath $changelogPath -Destination (Join-Path $backupDir 'CHANGELOG.md') -Force
    Log "  backup CHANGELOG.md"
} else {
    Log "  CHANGELOG.md not found; skip backup"
}

Log "STEP 2: XAML ItemsControl to ItemsRepeater with UniformGridLayout"
$xamlOld = @'
                    <ItemsControl x:Name="CardsItemsControl" ItemsSource="{Binding Cards}" Margin="4">
                        <ItemsControl.ItemsPanel>
                            <ItemsPanelTemplate>
                                <WrapPanel Orientation="Horizontal" />
                            </ItemsPanelTemplate>
                        </ItemsControl.ItemsPanel>
                        <ItemsControl.ItemTemplate>
                            <DataTemplate DataType="vm:ModelCardViewModel">
                                <views:ModelCardTile/>
                            </DataTemplate>
                        </ItemsControl.ItemTemplate>
                    </ItemsControl>
'@
$xamlNew = @'
                    <ItemsRepeater x:Name="CardsItemsControl" ItemsSource="{Binding Cards}" Margin="4">
                        <ItemsRepeater.Layout>
                            <UniformGridLayout MinItemWidth="232" MinItemHeight="272"
                                               MinColumnSpacing="0" MinRowSpacing="0"
                                               ItemsStretch="Fill"
                                               Orientation="Horizontal" />
                        </ItemsRepeater.Layout>
                        <ItemsRepeater.ItemTemplate>
                            <DataTemplate DataType="vm:ModelCardViewModel">
                                <views:ModelCardTile/>
                            </DataTemplate>
                        </ItemsRepeater.ItemTemplate>
                    </ItemsRepeater>
'@
Replace-Exact $xamlPath $xamlOld $xamlNew "XAML ItemsRepeater"

Log "STEP 3: code-behind rename CardsItemsControl and UpdateRubberSelection visual tree traversal"
$csOld = @'
        if (CardsItemsControl == null || CardsHost == null) return;
        var wrapPanel = FindVisualChild<WrapPanel>(CardsItemsControl);
        if (wrapPanel == null) return;

        var intersecting = new HashSet<ModelCardViewModel>();
        foreach (var child in wrapPanel.Children)
        {
            if (child is ContentPresenter cp && cp.Child is ModelCardTile tile
                && tile.DataContext is ModelCardViewModel card)
            {
                var topLeft = tile.TranslatePoint(new Point(0, 0), CardsHost);
                if (topLeft == null) continue;
                var tileRect = new Rect(topLeft.Value, tile.Bounds.Size);
                if (tileRect.Intersects(rubberRect))
                    intersecting.Add(card);
            }
        }
'@
$csNew = @'
        if (CardsHost == null) return;

        var intersecting = new HashSet<ModelCardViewModel>();
        foreach (var tile in CardsHost.GetVisualDescendants().OfType<ModelCardTile>())
        {
            if (tile.DataContext is not ModelCardViewModel card) continue;
            var topLeft = tile.TranslatePoint(new Point(0, 0), CardsHost);
            if (topLeft == null) continue;
            var tileRect = new Rect(topLeft.Value, tile.Bounds.Size);
            if (tileRect.Intersects(rubberRect))
                intersecting.Add(card);
        }
'@
Replace-Exact $csPath $csOld $csNew "UpdateRubberSelection visual tree"

Log "STEP 4: build gatekeeper (App.csproj R22)"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1 | Out-String
Log $buildOut
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 5: CHANGELOG prepend entry and marker"
if (Test-Path -LiteralPath $changelogPath) {
    $changelog = [System.IO.File]::ReadAllText($changelogPath)
    $marker = "<!-- patch 0.8.3-virtualize applied -->"
    if ($changelog.Contains($marker)) {
        Log "  marker already present; skip"
    } else {
        $date = Get-Date -Format 'yyyy-MM-dd'
        $entry = "## [$version] - $date`r`n`r`n### Changed`r`n- Library card list virtualized: ItemsControl+WrapPanel replaced with ItemsRepeater+UniformGridLayout (232x272 cells). Only visible cards materialized in visual tree.`r`n- UpdateRubberSelection now traverses visual tree (GetVisualDescendants) instead of iterating WrapPanel.Children.`r`n`r`n### Known behavior`r`n- Rubber-band selection highlights visible cards only (Finder/Explorer style). Off-screen cards are not selected until scrolled into view.`r`n`r`n$marker`r`n`r`n"
        $bytes = [System.IO.File]::ReadAllBytes($changelogPath)
        $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
        $enc = [System.Text.UTF8Encoding]::new($hasBom)
        [System.IO.File]::WriteAllText($changelogPath, ($entry + $changelog), $enc)
        Log "  prepend entry + marker"
    }
} else {
    Log "  CHANGELOG.md not found; skip"
}

Log ""
Log "=== patch 0.8.3-virtualize DONE ==="
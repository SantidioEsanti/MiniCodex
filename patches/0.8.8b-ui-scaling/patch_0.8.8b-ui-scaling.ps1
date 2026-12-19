# patch_0.8.8b-ui-scaling.ps1 - Fix: responsive top bar layout (Grid), fix CS1998 warning

$version = '0.8.8b-ui-scaling'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.8.8b-ui-scaling STARTING ==="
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

$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\LibraryViewModel.cs'
$xamlPath = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.axaml'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log ("projectRoot=" + $projectRoot + " version=" + $version)
Log ("backupDir=" + $backupDir)

Log "STEP 1: backup"
Copy-Item -LiteralPath $vmPath -Destination (Join-Path $backupDir 'LibraryViewModel.cs') -Force
Copy-Item -LiteralPath $xamlPath -Destination (Join-Path $backupDir 'LibraryView.axaml') -Force
if (Test-Path -LiteralPath $changelogPath) {
    Copy-Item -LiteralPath $changelogPath -Destination (Join-Path $backupDir 'CHANGELOG.md') -Force
}
Log "  backups created"

Log "STEP 2: fix CS1998 warning in LibraryViewModel.ScanAsync"
$asyncOld = @'
    public async Task ScanAsync(IEnumerable<string> folders, CancellationToken ct = default)
    {
'@
$asyncNew = @'
    public Task ScanAsync(IEnumerable<string> folders, CancellationToken ct = default)
    {
'@
Replace-Exact $vmPath $asyncOld $asyncNew "ScanAsync signature"

$returnOld = @'
        _pendingScanFolders = folderList;
        ShowScanWarning = true;
        Log.Info("[LibraryViewModel] Showing scan warning dialog");
        return;
    }
'@
$returnNew = @'
        _pendingScanFolders = folderList;
        ShowScanWarning = true;
        Log.Info("[LibraryViewModel] Showing scan warning dialog");
        return Task.CompletedTask;
    }
'@
Replace-Exact $vmPath $returnOld $returnNew "ScanAsync return"

Log "STEP 3: replace StackPanel with responsive Grid in LibraryView top bar"
$xamlOld = @'
                <StackPanel Orientation="Horizontal" Spacing="8">
                    <TextBox x:Name="SearchBox" Text="{Binding SearchQuery}"
                             Watermark="{Binding SearchPlaceholder}" Width="300" VerticalAlignment="Center"/>
                    <Button Content="{Binding ScanButtonText}" Click="OnScanClick"/>
                    <Button Content="{Binding DuplicatesButtonText}" Command="{Binding ToggleDuplicatesCommand}"/>
                    <Button Content="{Binding SaveFilterButtonText}" Command="{Binding SaveCurrentFilterAsCollectionCommand}"/>
                    <TextBlock Text="{Binding StatusText}" VerticalAlignment="Center"
                               Foreground="{DynamicResource SystemControlForegroundBaseMediumBrush}"/>
                    <ProgressBar IsIndeterminate="True" IsVisible="{Binding IsBusy}"
                                 Width="120" VerticalAlignment="Center"/>
                </StackPanel>
'@
$xamlNew = @'
                <Grid ColumnDefinitions="*,Auto,Auto,Auto,Auto,Auto" ColumnSpacing="8">
                    <TextBox Grid.Column="0" x:Name="SearchBox" Text="{Binding SearchQuery}"
                             Watermark="{Binding SearchPlaceholder}" MinWidth="150" HorizontalAlignment="Stretch" VerticalAlignment="Center"/>
                    <Button Grid.Column="1" Content="{Binding ScanButtonText}" Click="OnScanClick"/>
                    <Button Grid.Column="2" Content="{Binding DuplicatesButtonText}" Command="{Binding ToggleDuplicatesCommand}"/>
                    <Button Grid.Column="3" Content="{Binding SaveFilterButtonText}" Command="{Binding SaveCurrentFilterAsCollectionCommand}"/>
                    <TextBlock Grid.Column="4" Text="{Binding StatusText}" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" MaxWidth="250"
                               Foreground="{DynamicResource SystemControlForegroundBaseMediumBrush}"/>
                    <ProgressBar Grid.Column="5" IsIndeterminate="True" IsVisible="{Binding IsBusy}"
                                 Width="120" VerticalAlignment="Center"/>
                </Grid>
'@
Replace-Exact $xamlPath $xamlOld $xamlNew "TopBar Grid layout"

Log "STEP 4: build gatekeeper (App.csproj R22)"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1 | Out-String
Log $buildOut
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 5: CHANGELOG prepend entry and marker"
if (Test-Path -LiteralPath $changelogPath) {
    $changelog = [System.IO.File]::ReadAllText($changelogPath)
    $marker = "<!-- patch 0.8.8b-ui-scaling applied -->"
    if (-not $changelog.Contains($marker)) {
        $date = Get-Date -Format 'yyyy-MM-dd'
        $entry = "## [$version] - $date`r`n`r`n### Fixed`r`n- Top bar responsiveness: replaced StackPanel with Grid (Search Box stretches, buttons auto). Fixes status/counter being pushed off-screen on window resize.`r`n- CS1998 compiler warning in LibraryViewModel.ScanAsync (removed redundant async modifier).`r`n`r`n$marker`r`n`r`n"
        $bytes = [System.IO.File]::ReadAllBytes($changelogPath)
        $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
        $enc = [System.Text.UTF8Encoding]::new($hasBom)
        [System.IO.File]::WriteAllText($changelogPath, ($entry + $changelog), $enc)
    }
}

Log ""
Log "=== patch 0.8.8b DONE ==="
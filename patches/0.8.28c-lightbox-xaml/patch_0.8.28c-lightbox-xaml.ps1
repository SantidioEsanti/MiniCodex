# patch_0.8.28c-lightbox-xaml.ps1 - Iteration 3.2: arrows + glassmorphism panel in Lightbox
$version = '0.8.28c-lightbox-xaml'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot "patches\$version"
$backupDir = Join-Path $patchDir 'backup'
$logPath = Join-Path $patchDir "patch_$version.log"
$ErrorActionPreference = 'Stop'
Write-Host "=== MiniCodex patch $version STARTING ==="

New-Item -ItemType Directory -Force -Path $patchDir | Out-Null

function Log {
    param([string]$msg)
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Assert {
    param([string]$name, [bool]$cond)
    if ($cond) { Log "  $name : OK" }
    else { Log "  $name : FAIL"; throw "Assert failed: $name" }
}

function Replace-Exact {
    param([string]$path, [string]$old, [string]$new, [int]$expected = 1)
    $content = [System.IO.File]::ReadAllText($path)
    $cnt = [regex]::Matches($content, [regex]::Escape($old)).Count
    if ($cnt -ne $expected) { throw "Replace-Exact '${path}': expected $expected occurrence(s), found $cnt" }
    $content = $content.Replace($old, $new)
    [System.IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding($false)))
    Log ("  replaced in {0} ({1} occurrence(s))" -f (Split-Path -Leaf $path), $cnt)
}

Set-Location -LiteralPath $projectRoot

$xamlPath = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.axaml'
$appCsproj = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log "projectRoot = $projectRoot"
Log "xamlPath    = $xamlPath"

# STEP 1: backup
Log "STEP 1: backup"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
Copy-Item -LiteralPath $xamlPath -Destination (Join-Path $backupDir 'LibraryView.axaml') -Force
Log "  backed up 1 file"

$xamlContent = [System.IO.File]::ReadAllText($xamlPath)
$nl = "`r`n"
if (-not $xamlContent.Contains("`r`n") -and $xamlContent.Contains("`n")) { $nl = "`n" }
$nlDesc = 'CRLF'; if ($nl -eq "`n") { $nlDesc = 'LF' }
Log "  nl=$nlDesc"

# STEP 2: pre-flight
Log "STEP 2: pre-flight checks"

$oldImage = '<Image Source="{Binding LightboxImage}" Stretch="Uniform" Margin="40" HorizontalAlignment="Center" VerticalAlignment="Center"/>'
$g1 = [regex]::Matches($xamlContent, [regex]::Escape($oldImage)).Count
Log "  gate1: old Image anchor = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($xamlContent, [regex]::Escape('NextImageCommand')).Count
Log "  gate2: NextImageCommand count = $g2 (must be 0)"; Assert "gate2" ($g2 -eq 0)

$g3 = [regex]::Matches($xamlContent, [regex]::Escape('NextGroupCommand')).Count
Log "  gate3: NextGroupCommand count = $g3 (must be 0)"; Assert "gate3" ($g3 -eq 0)

$g4 = [regex]::Matches($xamlContent, [regex]::Escape('LightboxFileNameText')).Count
Log "  gate4: LightboxFileNameText count = $g4 (must be 0)"; Assert "gate4" ($g4 -eq 0)

# STEP 3: apply
Log "STEP 3: replace Image with arrows + panel"

$newBlockLines = @(
    '                <Image Source="{Binding LightboxImage}" Stretch="Uniform" Margin="80,60,80,120" HorizontalAlignment="Center" VerticalAlignment="Center"/>',
    '',
    '                <Button Command="{Binding PrevImageCommand}"',
    '                        IsVisible="{Binding LightboxHasMultipleItems}"',
    '                        HorizontalAlignment="Left" VerticalAlignment="Center" Margin="20,0,0,0"',
    '                        Width="48" Height="48" Padding="0" CornerRadius="24"',
    '                        Background="#80202020" BorderBrush="#40FFFFFF" BorderThickness="1"',
    '                        Content="&#x2039;" Foreground="White" FontSize="28"',
    '                        HorizontalContentAlignment="Center" VerticalContentAlignment="Center"',
    '                        ToolTip.Tip="Left">',
    '                    <Button.Styles>',
    '                        <Style Selector="Button:pointerover /template/ ContentPresenter">',
    '                            <Setter Property="Background" Value="#B0303030" />',
    '                        </Style>',
    '                    </Button.Styles>',
    '                </Button>',
    '',
    '                <Button Command="{Binding NextImageCommand}"',
    '                        IsVisible="{Binding LightboxHasMultipleItems}"',
    '                        HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,20,0"',
    '                        Width="48" Height="48" Padding="0" CornerRadius="24"',
    '                        Background="#80202020" BorderBrush="#40FFFFFF" BorderThickness="1"',
    '                        Content="&#x203A;" Foreground="White" FontSize="28"',
    '                        HorizontalContentAlignment="Center" VerticalContentAlignment="Center"',
    '                        ToolTip.Tip="Right">',
    '                    <Button.Styles>',
    '                        <Style Selector="Button:pointerover /template/ ContentPresenter">',
    '                            <Setter Property="Background" Value="#B0303030" />',
    '                        </Style>',
    '                    </Button.Styles>',
    '                </Button>',
    '',
    '                <Button Command="{Binding PrevGroupCommand}"',
    '                        IsVisible="{Binding LightboxHasMultipleGroups}"',
    '                        HorizontalAlignment="Left" VerticalAlignment="Top" Margin="20,20,0,0"',
    '                        Width="40" Height="40" Padding="0" CornerRadius="20"',
    '                        Background="#80202020" BorderBrush="#40FFFFFF" BorderThickness="1"',
    '                        Content="&#x2191;" Foreground="White" FontSize="20"',
    '                        HorizontalContentAlignment="Center" VerticalContentAlignment="Center"',
    '                        ToolTip.Tip="Previous group">',
    '                    <Button.Styles>',
    '                        <Style Selector="Button:pointerover /template/ ContentPresenter">',
    '                            <Setter Property="Background" Value="#B0303030" />',
    '                        </Style>',
    '                    </Button.Styles>',
    '                </Button>',
    '',
    '                <Button Command="{Binding NextGroupCommand}"',
    '                        IsVisible="{Binding LightboxHasMultipleGroups}"',
    '                        HorizontalAlignment="Left" VerticalAlignment="Bottom" Margin="20,0,0,100"',
    '                        Width="40" Height="40" Padding="0" CornerRadius="20"',
    '                        Background="#80202020" BorderBrush="#40FFFFFF" BorderThickness="1"',
    '                        Content="&#x2193;" Foreground="White" FontSize="20"',
    '                        HorizontalContentAlignment="Center" VerticalContentAlignment="Center"',
    '                        ToolTip.Tip="Next group">',
    '                    <Button.Styles>',
    '                        <Style Selector="Button:pointerover /template/ ContentPresenter">',
    '                            <Setter Property="Background" Value="#B0303030" />',
    '                        </Style>',
    '                    </Button.Styles>',
    '                </Button>',
    '',
    '                <Border HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,0,0,20"',
    '                        Background="#80202020" BorderBrush="#40FFFFFF" BorderThickness="1"',
    '                        CornerRadius="12" Padding="20,10">',
    '                    <StackPanel Spacing="2">',
    '                        <StackPanel Orientation="Horizontal" Spacing="12" HorizontalAlignment="Center">',
    '                            <TextBlock Text="{Binding LightboxGroupText}" Foreground="#CCFFFFFF" FontSize="11" FontWeight="SemiBold"/>',
    '                            <TextBlock Text="{Binding LightboxCounterText}" Foreground="#CCFFFFFF" FontSize="11"/>',
    '                        </StackPanel>',
    '                        <TextBlock Text="{Binding LightboxFileNameText}" Foreground="White" FontSize="13" FontWeight="SemiBold" HorizontalAlignment="Center" TextTrimming="CharacterEllipsis" MaxWidth="600"/>',
    '                        <TextBlock Text="{Binding LightboxFileSizeText}" Foreground="#AAFFFFFF" FontSize="11" HorizontalAlignment="Center"/>',
    '                    </StackPanel>',
    '                </Border>'
)
$newBlock = $newBlockLines -join $nl
Replace-Exact $xamlPath $oldImage $newBlock 1

# STEP 4: build gatekeeper
Log "STEP 4: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

# STEP 5: CHANGELOG
Log "STEP 5: prepend CHANGELOG"
if (Test-Path -LiteralPath $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    $clNl = "`r`n"
    if (-not $cl.Contains("`r`n") -and $cl.Contains("`n")) { $clNl = "`n" }
    $marker = '<!-- patch ' + $version + ' applied -->'
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG already contains marker, skip"
    } else {
        $entryLines = @(
            $marker,
            '## 0.8.28c-lightbox-xaml - 2026-12-12',
            '',
            '- Lightbox (Iteration 3.2): arrows + glassmorphism info panel',
            '  - Left/Right arrows: PrevImageCommand / NextImageCommand (visible if >1 item)',
            '  - Up/Down arrows: PrevGroupCommand / NextGroupCommand (visible if >1 group)',
            '  - Bottom panel: group name + counter + filename + size (semi-transparent)',
            '- LibraryView.axaml: Image margin adjusted to 80,60,80,120 to fit panel',
            ''
        )
        $entry = $entryLines -join $clNl
        $newCl = $entry + $clNl + $cl
        [System.IO.File]::WriteAllText($changelogPath, $newCl, (New-Object System.Text.UTF8Encoding($false)))
        Log "  prepended CHANGELOG"
    }
} else {
    Log "  CHANGELOG.md not found, skip"
}

Log "=== patch $version DONE ==="
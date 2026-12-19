# patch_0.8.28c-lightbox-xaml.1.ps1 - fix: navigation glyphs shifted down (baseline in ContentPresenter)
$version = '0.8.28c-lightbox-xaml.1'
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

# STEP 2: build blocks (as arrays, joined with $nl)
$btnPrevImgOldLines = @(
    '<Button Command="{Binding PrevImageCommand}"',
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
    '                </Button>'
)
$btnPrevImgNewLines = @(
    '<Button Command="{Binding PrevImageCommand}"',
    '                        IsVisible="{Binding LightboxHasMultipleItems}"',
    '                        HorizontalAlignment="Left" VerticalAlignment="Center" Margin="20,0,0,0"',
    '                        Width="48" Height="48" Padding="0" CornerRadius="24"',
    '                        Background="#80202020" BorderBrush="#40FFFFFF" BorderThickness="1"',
    '                        HorizontalContentAlignment="Center" VerticalContentAlignment="Center"',
    '                        ToolTip.Tip="Left">',
    '                    <Button.Styles>',
    '                        <Style Selector="Button:pointerover /template/ ContentPresenter">',
    '                            <Setter Property="Background" Value="#B0303030" />',
    '                        </Style>',
    '                    </Button.Styles>',
    '                    <TextBlock Text="&#x2039;" Foreground="White" FontSize="28" VerticalAlignment="Center" HorizontalAlignment="Center" Margin="0,-3,0,0"/>',
    '                </Button>'
)

$btnNextImgOldLines = @(
    '<Button Command="{Binding NextImageCommand}"',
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
    '                </Button>'
)
$btnNextImgNewLines = @(
    '<Button Command="{Binding NextImageCommand}"',
    '                        IsVisible="{Binding LightboxHasMultipleItems}"',
    '                        HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,20,0"',
    '                        Width="48" Height="48" Padding="0" CornerRadius="24"',
    '                        Background="#80202020" BorderBrush="#40FFFFFF" BorderThickness="1"',
    '                        HorizontalContentAlignment="Center" VerticalContentAlignment="Center"',
    '                        ToolTip.Tip="Right">',
    '                    <Button.Styles>',
    '                        <Style Selector="Button:pointerover /template/ ContentPresenter">',
    '                            <Setter Property="Background" Value="#B0303030" />',
    '                        </Style>',
    '                    </Button.Styles>',
    '                    <TextBlock Text="&#x203A;" Foreground="White" FontSize="28" VerticalAlignment="Center" HorizontalAlignment="Center" Margin="0,-3,0,0"/>',
    '                </Button>'
)

$btnPrevGrpOldLines = @(
    '<Button Command="{Binding PrevGroupCommand}"',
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
    '                </Button>'
)
$btnPrevGrpNewLines = @(
    '<Button Command="{Binding PrevGroupCommand}"',
    '                        IsVisible="{Binding LightboxHasMultipleGroups}"',
    '                        HorizontalAlignment="Left" VerticalAlignment="Top" Margin="20,20,0,0"',
    '                        Width="40" Height="40" Padding="0" CornerRadius="20"',
    '                        Background="#80202020" BorderBrush="#40FFFFFF" BorderThickness="1"',
    '                        HorizontalContentAlignment="Center" VerticalContentAlignment="Center"',
    '                        ToolTip.Tip="Previous group">',
    '                    <Button.Styles>',
    '                        <Style Selector="Button:pointerover /template/ ContentPresenter">',
    '                            <Setter Property="Background" Value="#B0303030" />',
    '                        </Style>',
    '                    </Button.Styles>',
    '                    <TextBlock Text="&#x2191;" Foreground="White" FontSize="20" VerticalAlignment="Center" HorizontalAlignment="Center" Margin="0,-2,0,0"/>',
    '                </Button>'
)

$btnNextGrpOldLines = @(
    '<Button Command="{Binding NextGroupCommand}"',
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
    '                </Button>'
)
$btnNextGrpNewLines = @(
    '<Button Command="{Binding NextGroupCommand}"',
    '                        IsVisible="{Binding LightboxHasMultipleGroups}"',
    '                        HorizontalAlignment="Left" VerticalAlignment="Bottom" Margin="20,0,0,100"',
    '                        Width="40" Height="40" Padding="0" CornerRadius="20"',
    '                        Background="#80202020" BorderBrush="#40FFFFFF" BorderThickness="1"',
    '                        HorizontalContentAlignment="Center" VerticalContentAlignment="Center"',
    '                        ToolTip.Tip="Next group">',
    '                    <Button.Styles>',
    '                        <Style Selector="Button:pointerover /template/ ContentPresenter">',
    '                            <Setter Property="Background" Value="#B0303030" />',
    '                        </Style>',
    '                    </Button.Styles>',
    '                    <TextBlock Text="&#x2193;" Foreground="White" FontSize="20" VerticalAlignment="Center" HorizontalAlignment="Center" Margin="0,-2,0,0"/>',
    '                </Button>'
)

$btnPrevImgOld = $btnPrevImgOldLines -join $nl
$btnPrevImgNew = $btnPrevImgNewLines -join $nl
$btnNextImgOld = $btnNextImgOldLines -join $nl
$btnNextImgNew = $btnNextImgNewLines -join $nl
$btnPrevGrpOld = $btnPrevGrpOldLines -join $nl
$btnPrevGrpNew = $btnPrevGrpNewLines -join $nl
$btnNextGrpOld = $btnNextGrpOldLines -join $nl
$btnNextGrpNew = $btnNextGrpNewLines -join $nl

# STEP 3: pre-flight
Log "STEP 3: pre-flight checks"

$g1 = [regex]::Matches($xamlContent, [regex]::Escape($btnPrevImgOld)).Count
Log "  gate1: PrevImage block count = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($xamlContent, [regex]::Escape($btnNextImgOld)).Count
Log "  gate2: NextImage block count = $g2 (must be 1)"; Assert "gate2" ($g2 -eq 1)

$g3 = [regex]::Matches($xamlContent, [regex]::Escape($btnPrevGrpOld)).Count
Log "  gate3: PrevGroup block count = $g3 (must be 1)"; Assert "gate3" ($g3 -eq 1)

$g4 = [regex]::Matches($xamlContent, [regex]::Escape($btnNextGrpOld)).Count
Log "  gate4: NextGroup block count = $g4 (must be 1)"; Assert "gate4" ($g4 -eq 1)

$g5 = [regex]::Matches($xamlContent, [regex]::Escape('<TextBlock Text="&#x2039;" Foreground="White"')).Count
Log "  gate5: TextBlock chevron-left count = $g5 (must be 0)"; Assert "gate5" ($g5 -eq 0)

$g6 = [regex]::Matches($xamlContent, [regex]::Escape('<TextBlock Text="&#x2191;" Foreground="White"')).Count
Log "  gate6: TextBlock arrow-up count = $g6 (must be 0)"; Assert "gate6" ($g6 -eq 0)

# STEP 4: apply
Log "STEP 4: replace 4 button blocks"

Replace-Exact $xamlPath $btnPrevImgOld $btnPrevImgNew 1
Replace-Exact $xamlPath $btnNextImgOld $btnNextImgNew 1
Replace-Exact $xamlPath $btnPrevGrpOld $btnPrevGrpNew 1
Replace-Exact $xamlPath $btnNextGrpOld $btnNextGrpNew 1

# STEP 5: build gatekeeper
Log "STEP 5: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

# STEP 6: CHANGELOG
Log "STEP 6: prepend CHANGELOG"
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
            '## 0.8.28c-lightbox-xaml.1 - 2026-12-12',
            '',
            '- Fix: navigation glyphs in Lightbox shifted down (ContentPresenter baseline)',
            '  - Wrapped each Content string into explicit TextBlock',
            '  - VerticalAlignment=Center + Margin="0,-3,0,0" (chevrons) / "0,-2,0,0" (arrows)',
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
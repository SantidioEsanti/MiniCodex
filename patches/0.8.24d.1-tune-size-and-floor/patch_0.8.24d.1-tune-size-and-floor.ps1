# patch_0.8.24d.1-tune-size-and-floor.ps1 - Increase model scale + add cyclorama floor glow
$version     = '0.8.24d.1-tune-size-and-floor'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir    = Join-Path $projectRoot ('patches\' + $version)
$backupDir   = Join-Path $patchDir 'backup'
$logPath     = Join-Path $patchDir ('patch_' + $version + '.log')

$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $projectRoot

Write-Host "=== MiniCodex patch $version STARTING ==="

if (-not (Test-Path -LiteralPath $patchDir))  { New-Item -ItemType Directory -Path $patchDir  | Out-Null }
if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Path $backupDir | Out-Null }

function Write-LogLine {
    param([string]$Text)
    $stamp = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    $line  = "[$stamp] $Text"
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}
function Assert-True {
    param([string]$Label, [bool]$Condition)
    if (-not $Condition) { Write-LogLine ("ASSERT FAILED: " + $Label); throw $Label }
}
function Get-Nl {
    param([string]$Content)
    if ($Content.Contains("`r`n")) { return "`r`n" }
    return "`n"
}
function Replace-Block {
    param([string]$Content, [string]$OldLines, [string]$NewLines, [string]$Label)
    $nl  = Get-Nl $Content
    $old = $OldLines.Replace("`r`n", "`n").Replace("`n", $nl)
    $new = $NewLines.Replace("`r`n", "`n").Replace("`n", $nl)
    $cnt = [regex]::Matches($Content, [regex]::Escape($old)).Count
    Assert-True ("{0} anchor count = {1} (must be 1)" -f $Label, $cnt) ($cnt -eq 1)
    return $Content.Replace($old, $new)
}
function Read-TextFile { param([string]$Path) return [System.IO.File]::ReadAllText($Path) }
function Write-TextFile {
    param([string]$Path, [string]$Content)
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $Content, $utf8)
}

# STEP 1: pre-flight
Write-LogLine 'STEP 1: pre-flight'
$skiaPath = Join-Path $projectRoot 'src\MiniCodex.Render\Rendering\SkiaPreviewRenderer.cs'
$genPath  = Join-Path $projectRoot 'src\MiniCodex.Core\Services\PreviewGenerator.cs'
$tilePath = Join-Path $projectRoot 'src\MiniCodex.App\Views\ModelCardTile.axaml'
$chgPath  = Join-Path $projectRoot 'CHANGELOG.md'

$skia = Read-TextFile $skiaPath
$gen  = Read-TextFile $genPath
$tile = Read-TextFile $tilePath

Assert-True 'skia scale 0.82f present' ($skia.Contains('var scale = fit * zoom * 0.82f;'))
Assert-True 'skia center 0.43f present' ($skia.Contains('var modelCenterY = renderH * 0.43f;'))
Assert-True 'gen 0.4.5a17 present' ($gen.Contains('"0.4.5a17"'))
Assert-True 'tile old shadow block present' ($tile.Contains('<Border VerticalAlignment="Bottom" Height="50" IsHitTestVisible="False">'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $skiaPath -Destination (Join-Path $backupDir 'SkiaPreviewRenderer.cs.bak') -Force
Copy-Item -LiteralPath $genPath  -Destination (Join-Path $backupDir 'PreviewGenerator.cs.bak')    -Force
Copy-Item -LiteralPath $tilePath -Destination (Join-Path $backupDir 'ModelCardTile.axaml.bak')    -Force
Copy-Item -LiteralPath $chgPath  -Destination (Join-Path $backupDir 'CHANGELOG.md.bak')            -Force
Write-LogLine '  backed up'

# STEP 3: SkiaPreviewRenderer.cs -- scale up + lift
Write-LogLine 'STEP 3: SkiaPreviewRenderer.cs -- scale 0.82 -> 0.90'
$skiaOld = @'
        var scale = fit * zoom * 0.82f;
        var modelCenterY = renderH * 0.43f;
'@
$skiaNew = @'
        var scale = fit * zoom * 0.90f;
        var modelCenterY = renderH * 0.42f;
'@
$skia2 = Replace-Block -Content $skia -OldLines $skiaOld -NewLines $skiaNew -Label 'Skia.scale'
Write-TextFile $skiaPath $skia2
Write-LogLine '  skia updated'

# STEP 4: PreviewGenerator.cs -- bump version
Write-LogLine 'STEP 4: PreviewGenerator.cs -- bump 0.4.5a17 -> 0.4.5a18'
$genOld = @'
    private const string RendererVersion = "0.4.5a17";
'@
$genNew = @'
    private const string RendererVersion = "0.4.5a18";
'@
$gen2 = Replace-Block -Content $gen -OldLines $genOld -NewLines $genNew -Label 'Gen.version'
Write-TextFile $genPath $gen2
Write-LogLine '  preview gen updated'

# STEP 5: ModelCardTile.axaml -- cyclorama floor glow
Write-LogLine 'STEP 5: ModelCardTile.axaml -- cyclorama floor'
$tileOld = @'
                            <!-- Floor shadow: model appears to stand on a surface -->
                            <Border VerticalAlignment="Bottom" Height="50" IsHitTestVisible="False">
                                <Border.Background>
                                    <LinearGradientBrush StartPoint="0%,0%" EndPoint="0%,100%">
                                        <GradientStop Color="#00000000" Offset="0" />
                                        <GradientStop Color="#55000000" Offset="1" />
                                    </LinearGradientBrush>
                                </Border.Background>
                            </Border>
'@
$tileNew = @'
                            <!-- Cyclorama floor: transparent top -> dark mid -> light bottom glow -->
                            <Border VerticalAlignment="Bottom" Height="100" IsHitTestVisible="False">
                                <Border.Background>
                                    <LinearGradientBrush StartPoint="0%,0%" EndPoint="0%,100%">
                                        <GradientStop Color="#00000000" Offset="0" />
                                        <GradientStop Color="#55000000" Offset="0.65" />
                                        <GradientStop Color="#33FFFFFF" Offset="1" />
                                    </LinearGradientBrush>
                                </Border.Background>
                            </Border>
'@
$tile2 = Replace-Block -Content $tile -OldLines $tileOld -NewLines $tileNew -Label 'Tile.floor'
Write-TextFile $tilePath $tile2
Write-LogLine '  tile updated'

# STEP 6: build
Write-LogLine 'STEP 6: build'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
Write-LogLine '  build OK'

# STEP 7: CHANGELOG
Write-LogLine 'STEP 7: CHANGELOG'
$today = (Get-Date).ToString('yyyy-MM-dd')
$chgEntry = @'


## 0.8.24d.1-tune-size-and-floor - __DATE__

### Changed
- SkiaPreviewRenderer: model scale 0.82 -> 0.90, vertical center 0.43 -> 0.42. Less empty space around the model, more presence.
- ModelCardTile.axaml: Layer B floor changed to a cyclorama-style 3-stop LinearGradientBrush (transparent top, dark #55000000 middle, light #33FFFFFF bottom). Creates the illusion of a curved studio floor with a soft light reflection from below.
- PreviewGenerator.RendererVersion: 0.4.5a17 -> 0.4.5a18 (forces regeneration).

### Notes
- Tune floor glow via the 3rd GradientStop (#33FFFFFF -> #55FFFFFF for brighter floor, #00000000 to disable).
- Tune floor height via Height=100 (80 for shorter, 120 for taller).

<!-- patch 0.8.24d.1-tune-size-and-floor applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

Write-LogLine 'STEP 8: summary'
Write-LogLine '  files changed: SkiaPreviewRenderer.cs, PreviewGenerator.cs, ModelCardTile.axaml, CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="
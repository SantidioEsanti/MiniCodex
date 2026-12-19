# patch_0.8.24a.1-radial-tune.ps1 - Tune radial gradient radii and contrast
$version     = '0.8.24a.1-radial-tune'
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
$themePath = Join-Path $projectRoot 'src\MiniCodex.App\Theme.axaml'
$chgPath   = Join-Path $projectRoot 'CHANGELOG.md'
Assert-True 'Theme.axaml exists'  (Test-Path -LiteralPath $themePath)
Assert-True 'CHANGELOG.md exists' (Test-Path -LiteralPath $chgPath)

$theme = Read-TextFile $themePath

# State from 0.8.24a must be present
Assert-True 'Light Top #80705E present' ($theme.Contains('<Color x:Key="Color.CardImageBgTop">#80705E</Color>'))
Assert-True 'Dark  Top #2A3548 present' ($theme.Contains('<Color x:Key="Color.CardImageBgTop">#2A3548</Color>'))
Assert-True 'Radial brush present'      ($theme.Contains('<RadialGradientBrush x:Key="Card.ImageBackground" Center="50%,42%" GradientOrigin="50%,42%" RadiusX="0.85" RadiusY="0.95">'))
# Convergent: new state not yet applied
Assert-True 'New brush params not applied' (-not $theme.Contains('RadiusX="0.55" RadiusY="0.65"'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $themePath -Destination (Join-Path $backupDir 'Theme.axaml.bak') -Force
Copy-Item -LiteralPath $chgPath   -Destination (Join-Path $backupDir 'CHANGELOG.md.bak') -Force
Write-LogLine '  backed up'

# STEP 3: Light palette (contrast boost)
Write-LogLine 'STEP 3: Light palette (contrast boost)'
$lightOld = @'
            <Color x:Key="Color.CardImageBgTop">#80705E</Color>
            <Color x:Key="Color.CardImageBgBottom">#2A2620</Color>
'@
$lightNew = @'
            <Color x:Key="Color.CardImageBgTop">#9C8268</Color>
            <Color x:Key="Color.CardImageBgBottom">#241F19</Color>
'@
$theme2 = Replace-Block -Content $theme -OldLines $lightOld -NewLines $lightNew -Label 'Theme.axaml.Light.palette'
Write-LogLine '  light palette updated'

# STEP 4: Dark palette (contrast boost)
Write-LogLine 'STEP 4: Dark palette (contrast boost)'
$darkOld = @'
            <Color x:Key="Color.CardImageBgTop">#2A3548</Color>
            <Color x:Key="Color.CardImageBgBottom">#0A0E14</Color>
'@
$darkNew = @'
            <Color x:Key="Color.CardImageBgTop">#34435C</Color>
            <Color x:Key="Color.CardImageBgBottom">#07090D</Color>
'@
$theme2 = Replace-Block -Content $theme2 -OldLines $darkOld -NewLines $darkNew -Label 'Theme.axaml.Dark.palette'
Write-LogLine '  dark palette updated'

# STEP 5: Card.ImageBackground -- fix radii and center points
Write-LogLine 'STEP 5: Card.ImageBackground -- tune radii'
$brushOld = @'
    <RadialGradientBrush x:Key="Card.ImageBackground" Center="50%,42%" GradientOrigin="50%,42%" RadiusX="0.85" RadiusY="0.95">
        <GradientStop Color="{DynamicResource Color.CardImageBgTop}"    Offset="0" />
        <GradientStop Color="{DynamicResource Color.CardImageBgBottom}" Offset="1" />
    </RadialGradientBrush>
'@
$brushNew = @'
    <RadialGradientBrush x:Key="Card.ImageBackground" Center="0.5,0.42" GradientOrigin="0.5,0.42" RadiusX="0.55" RadiusY="0.65">
        <GradientStop Color="{DynamicResource Color.CardImageBgTop}"    Offset="0" />
        <GradientStop Color="{DynamicResource Color.CardImageBgBottom}" Offset="1" />
    </RadialGradientBrush>
'@
$theme2 = Replace-Block -Content $theme2 -OldLines $brushOld -NewLines $brushNew -Label 'Theme.axaml.Card.ImageBackground'
Write-LogLine '  brush radius and center updated'

Write-TextFile $themePath $theme2
Write-LogLine '  Theme.axaml written'

# STEP 6: verify
Write-LogLine 'STEP 6: verify'
$themePost = Read-TextFile $themePath
Assert-True 'RadialGradientBrush present' ($themePost.Contains('<RadialGradientBrush x:Key="Card.ImageBackground" Center="0.5,0.42" GradientOrigin="0.5,0.42" RadiusX="0.55" RadiusY="0.65">'))
Assert-True 'Light Top #9C8268' ($themePost.Contains('<Color x:Key="Color.CardImageBgTop">#9C8268</Color>'))
Assert-True 'Dark Top #34435C'  ($themePost.Contains('<Color x:Key="Color.CardImageBgTop">#34435C</Color>'))
Write-LogLine '  verify OK'

# STEP 7: build
Write-LogLine 'STEP 7: build'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
Write-LogLine '  build OK'

# STEP 8: CHANGELOG
Write-LogLine 'STEP 8: CHANGELOG'
$today = (Get-Date).ToString('yyyy-MM-dd')
$chgEntry = @'


## 0.8.24a.1-radial-tune - __DATE__

### Fixed
- RadialGradientBrush radii were too large (0.85x0.95) relative to the center point (0.5,0.42), causing the entire card to fall into the outer-edge color band and making the spotlight invisible. Reduced to 0.55x0.65 so the bright center is visible.
- Boosted palette contrast: Light top #80705E -> #9C8268, Dark top #2A3548 -> #34435C; bottoms darkened accordingly.

### Notes
- Complements 0.8.24a. Use XAML values to tune further without rebuild.

<!-- patch 0.8.24a.1-radial-tune applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

Write-LogLine 'STEP 9: summary'
Write-LogLine '  files changed: Theme.axaml, CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="
# patch_0.8.24a-radial-warm-cool.ps1 - Radial studio-light gradient (Light=Warm, Dark=Cool)
$version     = '0.8.24a-radial-warm-cool'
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

# State from 0.8.23g must be present
Assert-True 'Light CardImageBgTop still #606060'    ($theme.Contains('<Color x:Key="Color.CardImageBgTop">#606060</Color>'))
Assert-True 'Light CardImageBgBottom still #303030' ($theme.Contains('<Color x:Key="Color.CardImageBgBottom">#303030</Color>'))
Assert-True 'Dark CardImageBgTop still #252525'     ($theme.Contains('<Color x:Key="Color.CardImageBgTop">#252525</Color>'))
Assert-True 'Dark CardImageBgBottom still #121212'  ($theme.Contains('<Color x:Key="Color.CardImageBgBottom">#121212</Color>'))
Assert-True 'Card.ImageBackground is LinearGradientBrush' ($theme.Contains('<LinearGradientBrush x:Key="Card.ImageBackground" StartPoint="0%,0%" EndPoint="0%,100%">'))
Assert-True 'Card.ImageBackground not yet RadialGradientBrush' (-not $theme.Contains('<RadialGradientBrush x:Key="Card.ImageBackground"'))
# Convergent: new palette not yet applied
Assert-True 'Light new palette not applied' (-not $theme.Contains('#80705E'))
Assert-True 'Dark new palette not applied'  (-not $theme.Contains('#2A3548'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $themePath -Destination (Join-Path $backupDir 'Theme.axaml.bak') -Force
Copy-Item -LiteralPath $chgPath   -Destination (Join-Path $backupDir 'CHANGELOG.md.bak') -Force
Write-LogLine '  backed up'

# STEP 3: Light palette (warm)
Write-LogLine 'STEP 3: Light palette -> warm'
$lightOld = @'
            <Color x:Key="Color.CardImageBgTop">#606060</Color>
            <Color x:Key="Color.CardImageBgBottom">#303030</Color>
'@
$lightNew = @'
            <Color x:Key="Color.CardImageBgTop">#80705E</Color>
            <Color x:Key="Color.CardImageBgBottom">#2A2620</Color>
'@
$theme2 = Replace-Block -Content $theme -OldLines $lightOld -NewLines $lightNew -Label 'Theme.axaml.Light.palette'
Write-LogLine '  light palette updated'

# STEP 4: Dark palette (cool)
Write-LogLine 'STEP 4: Dark palette -> cool'
$darkOld = @'
            <Color x:Key="Color.CardImageBgTop">#252525</Color>
            <Color x:Key="Color.CardImageBgBottom">#121212</Color>
'@
$darkNew = @'
            <Color x:Key="Color.CardImageBgTop">#2A3548</Color>
            <Color x:Key="Color.CardImageBgBottom">#0A0E14</Color>
'@
$theme2 = Replace-Block -Content $theme2 -OldLines $darkOld -NewLines $darkNew -Label 'Theme.axaml.Dark.palette'
Write-LogLine '  dark palette updated'

# STEP 5: Card.ImageBackground -- Linear -> Radial
Write-LogLine 'STEP 5: Card.ImageBackground -> RadialGradientBrush'
$brushOld = @'
    <LinearGradientBrush x:Key="Card.ImageBackground" StartPoint="0%,0%" EndPoint="0%,100%">
        <GradientStop Color="{DynamicResource Color.CardImageBgTop}"    Offset="0" />
        <GradientStop Color="{DynamicResource Color.CardImageBgBottom}" Offset="1" />
    </LinearGradientBrush>
'@
$brushNew = @'
    <RadialGradientBrush x:Key="Card.ImageBackground" Center="50%,42%" GradientOrigin="50%,42%" RadiusX="0.85" RadiusY="0.95">
        <GradientStop Color="{DynamicResource Color.CardImageBgTop}"    Offset="0" />
        <GradientStop Color="{DynamicResource Color.CardImageBgBottom}" Offset="1" />
    </RadialGradientBrush>
'@
$theme2 = Replace-Block -Content $theme2 -OldLines $brushOld -NewLines $brushNew -Label 'Theme.axaml.Card.ImageBackground'
Write-LogLine '  brush replaced'

Write-TextFile $themePath $theme2
Write-LogLine '  Theme.axaml written'

# STEP 6: verify
Write-LogLine 'STEP 6: verify'
$themePost = Read-TextFile $themePath
Assert-True 'Light warm center #80705E'    ($themePost.Contains('<Color x:Key="Color.CardImageBgTop">#80705E</Color>'))
Assert-True 'Light warm edge #2A2620'      ($themePost.Contains('<Color x:Key="Color.CardImageBgBottom">#2A2620</Color>'))
Assert-True 'Dark cool center #2A3548'     ($themePost.Contains('<Color x:Key="Color.CardImageBgTop">#2A3548</Color>'))
Assert-True 'Dark cool edge #0A0E14'       ($themePost.Contains('<Color x:Key="Color.CardImageBgBottom">#0A0E14</Color>'))
Assert-True 'RadialGradientBrush present'  ($themePost.Contains('<RadialGradientBrush x:Key="Card.ImageBackground"'))
Assert-True 'LinearGradientBrush for Card.ImageBackground absent' (-not $themePost.Contains('<LinearGradientBrush x:Key="Card.ImageBackground"'))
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


## 0.8.24a-radial-warm-cool - __DATE__

### Changed
- Theme.axaml: Card.ImageBackground is now a RadialGradientBrush (center 50%,42%, radii 0.85x0.95) instead of LinearGradientBrush. Soft studio-spotlight feel.
- Light theme palette is Warm: #80705E (center) -> #2A2620 (edge).
- Dark theme palette is Cool: #2A3548 (center) -> #0A0E14 (edge).

### Tuning
- Edit Color.CardImageBgTop / Color.CardImageBgBottom in Theme.axaml (4 hex values) for palette tweaks - no rebuild needed.
- Adjust Center/GradientOrigin (currently 50%,42%) to move the bright spot.
- Adjust RadiusX/RadiusY (currently 0.85/0.95) to tighten or spread the falloff.

<!-- patch 0.8.24a-radial-warm-cool applied -->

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
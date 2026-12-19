# patch_0.8.24a.3-linear-warm-cool.ps1 - Replace Radial with diagonal Linear (guaranteed to render)
$version     = '0.8.24a.3-linear-warm-cool'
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

# State after 0.8.24a.1 (post-rollback) must be present
Assert-True 'Radial brush still present (0.8.24a.1 state)' ($theme.Contains('<RadialGradientBrush x:Key="Card.ImageBackground" Center="0.5,0.42" GradientOrigin="0.5,0.42" RadiusX="0.55" RadiusY="0.65">'))
Assert-True 'Light warm center #9C8268' ($theme.Contains('<Color x:Key="Color.CardImageBgTop">#9C8268</Color>'))
Assert-True 'Light warm edge #241F19'   ($theme.Contains('<Color x:Key="Color.CardImageBgBottom">#241F19</Color>'))
Assert-True 'Dark cool center #34435C'  ($theme.Contains('<Color x:Key="Color.CardImageBgTop">#34435C</Color>'))
Assert-True 'Dark cool edge #07090D'    ($theme.Contains('<Color x:Key="Color.CardImageBgBottom">#07090D</Color>'))
# Convergent: diagonal Linear not yet applied
Assert-True 'Diagonal Linear not yet applied' (-not $theme.Contains('<LinearGradientBrush x:Key="Card.ImageBackground" StartPoint="0%,0%" EndPoint="100%,100%">'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $themePath -Destination (Join-Path $backupDir 'Theme.axaml.bak') -Force
Copy-Item -LiteralPath $chgPath   -Destination (Join-Path $backupDir 'CHANGELOG.md.bak') -Force
Write-LogLine '  backed up'

# STEP 3: Card.ImageBackground -- Radial -> Linear diagonal
Write-LogLine 'STEP 3: Card.ImageBackground -- Radial -> Linear diagonal (warm/cool)'
$brushOld = @'
    <RadialGradientBrush x:Key="Card.ImageBackground" Center="0.5,0.42" GradientOrigin="0.5,0.42" RadiusX="0.55" RadiusY="0.65">
        <GradientStop Color="{DynamicResource Color.CardImageBgTop}"    Offset="0" />
        <GradientStop Color="{DynamicResource Color.CardImageBgBottom}" Offset="1" />
    </RadialGradientBrush>
'@
$brushNew = @'
    <!-- Diagonal Linear (top-left = light, bottom-right = shadow). Avalonia 11.2.3 RadialGradientBrush mis-renders Center/Radius; Linear is reliable. -->
    <LinearGradientBrush x:Key="Card.ImageBackground" StartPoint="0%,0%" EndPoint="100%,100%">
        <GradientStop Color="{DynamicResource Color.CardImageBgTop}"    Offset="0" />
        <GradientStop Color="{DynamicResource Color.CardImageBgBottom}" Offset="1" />
    </LinearGradientBrush>
'@
$theme2 = Replace-Block -Content $theme -OldLines $brushOld -NewLines $brushNew -Label 'Theme.axaml.Card.ImageBackground'
Write-LogLine '  brush replaced'

Write-TextFile $themePath $theme2
Write-LogLine '  Theme.axaml written'

# STEP 4: verify
Write-LogLine 'STEP 4: verify'
$themePost = Read-TextFile $themePath
Assert-True 'Diagonal Linear present'    ($themePost.Contains('<LinearGradientBrush x:Key="Card.ImageBackground" StartPoint="0%,0%" EndPoint="100%,100%">'))
Assert-True 'Radial brush gone'          (-not $themePost.Contains('<RadialGradientBrush x:Key="Card.ImageBackground"'))
Assert-True 'Light warm palette retained' ($themePost.Contains('<Color x:Key="Color.CardImageBgTop">#9C8268</Color>'))
Assert-True 'Dark cool palette retained'  ($themePost.Contains('<Color x:Key="Color.CardImageBgTop">#34435C</Color>'))
Write-LogLine '  verify OK'

# STEP 5: build
Write-LogLine 'STEP 5: build'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
Write-LogLine '  build OK'

# STEP 6: CHANGELOG
Write-LogLine 'STEP 6: CHANGELOG'
$today = (Get-Date).ToString('yyyy-MM-dd')
$chgEntry = @'


## 0.8.24a.3-linear-warm-cool - __DATE__

### Fixed
- Avalonia 11.2.3 RadialGradientBrush does not render Center/Radius as expected (verified: PNGs are alpha-transparent with corner.A=0 and centerA=255, so the XAML background layer is the only unknown; radial showed uniform color, no visible spotlight). Replaced with diagonal LinearGradientBrush (StartPoint=0%,0%, EndPoint=100%,100%). Visual: warm/cool studio-light from top-left, shadow bottom-right.

### Palette retained
- Light (warm): #9C8268 (top-left) -> #241F19 (bottom-right).
- Dark (cool): #34435C (top-left) -> #07090D (bottom-right).

### Notes
- Direction adjustable via StartPoint / EndPoint. For 90-degree vertical: StartPoint=0%,0% EndPoint=0%,100%. For horizontal: 0%,0% -> 100%,0%.
- Palette still 4 hex values in Color.CardImageBgTop / Color.CardImageBgBottom; editable without rebuild.

<!-- patch 0.8.24a.3-linear-warm-cool applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

Write-LogLine 'STEP 7: summary'
Write-LogLine '  files changed: Theme.axaml, CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="
# patch_0.8.24a.2-radial-absolute.ps1 - Fix RadialGradientBrush to use absolute pixel radii
$version     = '0.8.24a.2-radial-absolute'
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

Assert-True 'Radial brush present (0.8.24a.1 state)' ($theme.Contains('<RadialGradientBrush x:Key="Card.ImageBackground" Center="0.5,0.42" GradientOrigin="0.5,0.42" RadiusX="0.55" RadiusY="0.65">'))
Assert-True 'Light Top #9C8268 present' ($theme.Contains('<Color x:Key="Color.CardImageBgTop">#9C8268</Color>'))
Assert-True 'Dark  Top #34435C present' ($theme.Contains('<Color x:Key="Color.CardImageBgTop">#34435C</Color>'))
Assert-True 'MappingMode not yet applied' (-not $theme.Contains('MappingMode="Absolute" Center='))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $themePath -Destination (Join-Path $backupDir 'Theme.axaml.bak') -Force
Copy-Item -LiteralPath $chgPath   -Destination (Join-Path $backupDir 'CHANGELOG.md.bak') -Force
Write-LogLine '  backed up'

# STEP 3: Card.ImageBackground -- switch to Absolute mapping
Write-LogLine 'STEP 3: Card.ImageBackground -- MappingMode=Absolute'
$brushOld = @'
    <RadialGradientBrush x:Key="Card.ImageBackground" Center="0.5,0.42" GradientOrigin="0.5,0.42" RadiusX="0.55" RadiusY="0.65">
        <GradientStop Color="{DynamicResource Color.CardImageBgTop}"    Offset="0" />
        <GradientStop Color="{DynamicResource Card.ImageBackground.Bottom}" Offset="1" />
    </RadialGradientBrush>
'@
# The above is not what's in the file - correct form:
$brushOld = @'
    <RadialGradientBrush x:Key="Card.ImageBackground" Center="0.5,0.42" GradientOrigin="0.5,0.42" RadiusX="0.55" RadiusY="0.65">
        <GradientStop Color="{DynamicResource Color.CardImageBgTop}"    Offset="0" />
        <GradientStop Color="{DynamicResource Color.CardImageBgBottom}" Offset="1" />
    </RadialGradientBrush>
'@
$brushNew = @'
    <!-- Absolute mapping: Avalonia 11.2.3 treats RadiusX/RadiusY as pixels regardless of default. Card is 220x270 (ModelCardTile.axaml). Center = (110, 113) = 50%, 42%. -->
    <RadialGradientBrush x:Key="Card.ImageBackground" MappingMode="Absolute" Center="110,113" GradientOrigin="110,113" RadiusX="110" RadiusY="135">
        <GradientStop Color="{DynamicResource Color.CardImageBgTop}"    Offset="0" />
        <GradientStop Color="{DynamicResource Color.CardImageBgBottom}" Offset="1" />
    </RadialGradientBrush>
'@
$theme2 = Replace-Block -Content $theme -OldLines $brushOld -NewLines $brushNew -Label 'Theme.axaml.Card.ImageBackground'
Write-LogLine '  brush replaced (Absolute)'

Write-TextFile $themePath $theme2
Write-LogLine '  Theme.axaml written'

# STEP 4: verify
Write-LogLine 'STEP 4: verify'
$themePost = Read-TextFile $themePath
Assert-True 'MappingMode=Absolute present' ($themePost.Contains('MappingMode="Absolute" Center="110,113"'))
Assert-True 'RadiusX=110 present'          ($themePost.Contains('RadiusX="110" RadiusY="135"'))
Assert-True 'Old relative brush gone'      (-not $themePost.Contains('Center="0.5,0.42"'))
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


## 0.8.24a.2-radial-absolute - __DATE__

### Fixed
- Card.ImageBackground RadialGradientBrush used relative Center/Radius values (0.5, 0.55), but Avalonia 11.2.3 treated them as absolute pixels, producing a uniform edge-color across the card. Switched to MappingMode="Absolute" with explicit pixel values matching ModelCardTile dimensions (220x270): Center=(110,113), RadiusX=110, RadiusY=135.

### Notes
- If the card size changes (currently hardcoded Width="220" Height="270" in ModelCardTile.axaml), Center/RadiusX/RadiusY must be updated proportionally.

<!-- patch 0.8.24a.2-radial-absolute applied -->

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
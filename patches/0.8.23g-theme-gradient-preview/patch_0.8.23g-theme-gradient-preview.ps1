# patch_0.8.23g-theme-gradient-preview.ps1 - Gradient background for card preview (both themes)
$version     = '0.8.23g-theme-gradient-preview'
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
Assert-True 'Card.ImageBackground still SolidColorBrush' ($theme.Contains('<SolidColorBrush x:Key="Card.ImageBackground" Color="{DynamicResource Color.CardImageBackground}" />'))
Assert-True 'Gradient keys not present yet' (-not $theme.Contains('Color.CardImageBgTop'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $themePath -Destination (Join-Path $backupDir 'Theme.axaml.bak') -Force
Copy-Item -LiteralPath $chgPath   -Destination (Join-Path $backupDir 'CHANGELOG.md.bak') -Force
Write-LogLine '  backed up'

# STEP 3: Light -- insert CardImageBgTop/Bottom next to CardImageBackground
Write-LogLine 'STEP 3: Light block -- gradient colors'
$lightOld = @'
            <Color x:Key="Color.SurfaceMuted">#F5F5F5</Color>
            <Color x:Key="Color.CardImageBackground">#1E1E1E</Color>
'@
$lightNew = @'
            <Color x:Key="Color.SurfaceMuted">#F5F5F5</Color>
            <Color x:Key="Color.CardImageBackground">#1E1E1E</Color>
            <Color x:Key="Color.CardImageBgTop">#606060</Color>
            <Color x:Key="Color.CardImageBgBottom">#303030</Color>
'@
$theme2 = Replace-Block -Content $theme -OldLines $lightOld -NewLines $lightNew -Label 'Theme.axaml.Light.CardImageBg'
Write-LogLine '  light added'

# STEP 4: Dark -- same
Write-LogLine 'STEP 4: Dark block -- gradient colors'
$darkOld = @'
            <Color x:Key="Color.SurfaceMuted">#252525</Color>
            <Color x:Key="Color.CardImageBackground">#1E1E1E</Color>
'@
$darkNew = @'
            <Color x:Key="Color.SurfaceMuted">#252525</Color>
            <Color x:Key="Color.CardImageBackground">#1E1E1E</Color>
            <Color x:Key="Color.CardImageBgTop">#252525</Color>
            <Color x:Key="Color.CardImageBgBottom">#121212</Color>
'@
$theme2 = Replace-Block -Content $theme2 -OldLines $darkOld -NewLines $darkNew -Label 'Theme.axaml.Dark.CardImageBg'
Write-LogLine '  dark added'

# STEP 5: Card.ImageBackground -- SolidColorBrush -> LinearGradientBrush
Write-LogLine 'STEP 5: Card.ImageBackground -> LinearGradientBrush'
$brushOld = @'
    <SolidColorBrush x:Key="Card.ImageBackground" Color="{DynamicResource Color.CardImageBackground}" />
'@
$brushNew = @'
    <LinearGradientBrush x:Key="Card.ImageBackground" StartPoint="0%,0%" EndPoint="0%,100%">
        <GradientStop Color="{DynamicResource Color.CardImageBgTop}"    Offset="0" />
        <GradientStop Color="{DynamicResource Color.CardImageBgBottom}" Offset="1" />
    </LinearGradientBrush>
'@
$theme2 = Replace-Block -Content $theme2 -OldLines $brushOld -NewLines $brushNew -Label 'Theme.axaml.Card.ImageBackground'
Write-LogLine '  brush replaced'

Write-TextFile $themePath $theme2
Write-LogLine '  Theme.axaml written'

# STEP 6: verify
Write-LogLine 'STEP 6: verify'
$themePost = Read-TextFile $themePath
Assert-True 'Light CardImageBgTop = #606060'  ($themePost.Contains('<Color x:Key="Color.CardImageBgTop">#606060</Color>'))
Assert-True 'Dark  CardImageBgTop = #252525'  ($themePost.Contains('<Color x:Key="Color.CardImageBgTop">#252525</Color>'))
Assert-True 'CardImageBgBottom count = 2'    (([regex]::Matches($themePost, [regex]::Escape('<Color x:Key="Color.CardImageBgBottom">')).Count) -eq 2)
Assert-True 'LinearGradientBrush present'    ($themePost.Contains('<LinearGradientBrush x:Key="Card.ImageBackground"'))
Assert-True 'old SolidColorBrush removed'    (-not $themePost.Contains('<SolidColorBrush x:Key="Card.ImageBackground"'))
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


## 0.8.23g-theme-gradient-preview - __DATE__

### Changed
- Theme.axaml: Card.ImageBackground is now a LinearGradientBrush (vertical, 0%->100%). Adds studio-light feel and softens the solid dark preview that felt jarring in Light theme.
- Light theme: #606060 -> #303030. Dark theme: #252525 -> #121212. Colors are resource-driven (Color.CardImageBgTop / Color.CardImageBgBottom), editable without rebuild.
- Pairs with 0.8.23f-transparent-previews: gradient is only visible when PNG alpha is present.

### Tuning
- To adjust, edit Color.CardImageBgTop / Color.CardImageBgBottom in Theme.axaml. For a radial spotlight look, replace LinearGradientBrush with RadialGradientBrush (MappingMode=RelativeToBoundingBox, Center/GradientOrigin=50%,45%).

<!-- patch 0.8.23g-theme-gradient-preview applied -->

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
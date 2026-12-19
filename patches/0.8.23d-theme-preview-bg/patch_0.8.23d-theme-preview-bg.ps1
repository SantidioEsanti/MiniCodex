# patch_0.8.23d-theme-preview-bg.ps1 - Dark preview background (#1E1E1E) for both themes
$version     = '0.8.23d-theme-preview-bg'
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
    if (-not $Condition) {
        Write-LogLine ("ASSERT FAILED: " + $Label)
        throw $Label
    }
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

# ---------- STEP 1: pre-flight ----------
Write-LogLine 'STEP 1: pre-flight'
$themePath = Join-Path $projectRoot 'src\MiniCodex.App\Theme.axaml'
$chgPath   = Join-Path $projectRoot 'CHANGELOG.md'
Assert-True 'Theme.axaml exists'  (Test-Path -LiteralPath $themePath)
Assert-True 'CHANGELOG.md exists' (Test-Path -LiteralPath $chgPath)

$theme = Read-TextFile $themePath
$h = (Get-FileHash -LiteralPath $themePath -Algorithm SHA256).Hash.Substring(0,16)
Write-LogLine ("  Theme.axaml SHA16 = " + $h)
Assert-True 'Theme.axaml expected sha 8256B5B5AA3C22B4' ($h -eq '8256B5B5AA3C22B4')

# Convergent check: not already applied
Assert-True 'Color.CardImageBackground not present' (-not $theme.Contains('"Color.CardImageBackground"'))
Assert-True 'Card.ImageBackground uses SurfaceMuted' ($theme.Contains('<SolidColorBrush x:Key="Card.ImageBackground" Color="{DynamicResource Color.SurfaceMuted}" />'))
Assert-True 'Light SurfaceMuted anchor present'  ($theme.Contains('<Color x:Key="Color.SurfaceMuted">#F5F5F5</Color>'))
Assert-True 'Dark SurfaceMuted anchor present'   ($theme.Contains('<Color x:Key="Color.SurfaceMuted">#252525</Color>'))
Write-LogLine '  pre-flight OK'

# ---------- STEP 2: backup ----------
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $themePath -Destination (Join-Path $backupDir 'Theme.axaml.bak') -Force
Copy-Item -LiteralPath $chgPath   -Destination (Join-Path $backupDir 'CHANGELOG.md.bak') -Force
Write-LogLine '  backed up Theme.axaml, CHANGELOG.md'

# ---------- STEP 3: Theme.axaml -- Light block color ----------
Write-LogLine 'STEP 3: Theme.axaml -- Light block'
$lightOld = @'
            <Color x:Key="Color.SurfaceMuted">#F5F5F5</Color>
'@
$lightNew = @'
            <Color x:Key="Color.SurfaceMuted">#F5F5F5</Color>
            <Color x:Key="Color.CardImageBackground">#1E1E1E</Color>
'@
$theme2 = Replace-Block -Content $theme -OldLines $lightOld -NewLines $lightNew -Label 'Theme.axaml.Light.SurfaceMuted'
Write-LogLine '  light block inserted'

# ---------- STEP 4: Theme.axaml -- Dark block color ----------
Write-LogLine 'STEP 4: Theme.axaml -- Dark block'
$darkOld = @'
            <Color x:Key="Color.SurfaceMuted">#252525</Color>
'@
$darkNew = @'
            <Color x:Key="Color.SurfaceMuted">#252525</Color>
            <Color x:Key="Color.CardImageBackground">#1E1E1E</Color>
'@
$theme2 = Replace-Block -Content $theme2 -OldLines $darkOld -NewLines $darkNew -Label 'Theme.axaml.Dark.SurfaceMuted'
Write-LogLine '  dark block inserted'

# ---------- STEP 5: Theme.axaml -- Card.ImageBackground brush ----------
Write-LogLine 'STEP 5: Theme.axaml -- Card.ImageBackground brush'
$brushOld = @'
    <SolidColorBrush x:Key="Card.ImageBackground" Color="{DynamicResource Color.SurfaceMuted}" />
'@
$brushNew = @'
    <SolidColorBrush x:Key="Card.ImageBackground" Color="{DynamicResource Color.CardImageBackground}" />
'@
$theme2 = Replace-Block -Content $theme2 -OldLines $brushOld -NewLines $brushNew -Label 'Theme.axaml.Card.ImageBackground'
Write-LogLine '  brush re-pointed'

Write-TextFile $themePath $theme2
Write-LogLine '  Theme.axaml written'

# ---------- STEP 6: verify ----------
Write-LogLine 'STEP 6: verify'
$themePost = Read-TextFile $themePath
$count = [regex]::Matches($themePost, [regex]::Escape('<Color x:Key="Color.CardImageBackground">#1E1E1E</Color>')).Count
Write-LogLine ("  Color.CardImageBackground occurrences = " + $count + " (expect 2)")
Assert-True 'exactly 2 Color.CardImageBackground entries' ($count -eq 2)
Assert-True 'brush points to CardImageBackground' ($themePost.Contains('<SolidColorBrush x:Key="Card.ImageBackground" Color="{DynamicResource Color.CardImageBackground}" />'))
Assert-True 'old brush ref gone' (-not $themePost.Contains('<SolidColorBrush x:Key="Card.ImageBackground" Color="{DynamicResource Color.SurfaceMuted}" />'))
Write-LogLine '  verify OK'

# ---------- STEP 7: build gatekeeper (R22 + R33) ----------
Write-LogLine 'STEP 7: build'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
Assert-True 'App.csproj exists' (Test-Path -LiteralPath $appCsproj)
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
if ([regex]::Matches($buildOut, 'warning\s+NU1900').Count -gt 0) {
    Write-LogLine '  WARN: NU1900 still present'
} else {
    Write-LogLine '  build OK (no NU1900)'
}

# ---------- STEP 8: CHANGELOG ----------
Write-LogLine 'STEP 8: CHANGELOG'
$today = (Get-Date).ToString('yyyy-MM-dd')
$chgEntry = @'


## 0.8.23d-theme-preview-bg - __DATE__

### Changed
- Theme.axaml: added Color.CardImageBackground (#1E1E1E) to both Light and Dark ThemeDictionaries; Card.ImageBackground brush now points to it instead of Color.SurfaceMuted.
- Rationale: white STL models were blending into the light SurfaceMuted background. Note: PNG previews are still rendered with an opaque #E0E0E0 background by RenderStyle (MiniCodex.Core); the XAML change becomes visible once the renderer emits transparent/tinted PNGs.

<!-- patch 0.8.23d-theme-preview-bg applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

# ---------- STEP 9: summary ----------
Write-LogLine 'STEP 9: summary'
Write-LogLine '  files changed:'
Write-LogLine '    src/MiniCodex.App/Theme.axaml'
Write-LogLine '    CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="
# patch_0.8.15a-theme-scaffold-neutral.ps1 - Add Theme.axaml with neutral tokens (no visual change)
Write-Host "=== MiniCodex patch 0.8.15a-theme-scaffold-neutral STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.15a-theme-scaffold-neutral'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$appAxaml      = Join-Path $projectRoot 'src\MiniCodex.App\App.axaml'
$themeAxaml    = Join-Path $projectRoot 'src\MiniCodex.App\Theme.axaml'

New-Item -ItemType Directory -Path $patchDir  -Force | Out-Null
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
if (Test-Path $logPath) { Remove-Item -LiteralPath $logPath -Force }

function Log {
    param([string]$Message)
    $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Message"
    Write-Host $line
    [System.IO.File]::AppendAllText($logPath, "$line`r`n", (New-Object System.Text.UTF8Encoding($false)))
}

function Assert {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) {
        Log "ASSERT FAILED: $Message"
        throw $Message
    }
}

function Replace-Exact {
    param([string]$Content, [string]$Old, [string]$New, [int]$ExpectedCount = 1)
    $cnt = [regex]::Matches($content, [regex]::Escape($Old)).Count
    if ($cnt -ne $ExpectedCount) {
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"
Log "appAxaml    = $appAxaml"
Log "themeAxaml  = $themeAxaml"

# STEP 1: Backup (R5, R6) - only App.axaml (Theme.axaml is new)
Log "STEP 1: backup App.axaml"
$bkPath = Join-Path $backupDir "App.axaml.bak_$version"
Copy-Item -LiteralPath $appAxaml -Destination $bkPath -Force
Log "  backed up -> $bkPath"

# STEP 2: Pre-flight (R21, A1, A9)
Log "STEP 2: pre-flight checks"

$themeExists = Test-Path -LiteralPath $themeAxaml
Log "  gate1: Theme.axaml exists = $themeExists (must be False)"
Assert (-not $themeExists) "Theme.axaml already exists - patch may already be applied"

$appContent = [System.IO.File]::ReadAllText($appAxaml)
$sha = (Get-FileHash -LiteralPath $appAxaml -Algorithm SHA256).Hash
Log "  App.axaml SHA256 prefix: $($sha.Substring(0,16)) (PACK expected: 9402ABEDCEE9E8F6)"
if ($sha.Substring(0,16) -ne '9402ABEDCEE9E8F6') {
    Log "  WARN: SHA256 differs from PACK; proceeding on anchor-gate only"
}

$anchorOld = '        <ResourceDictionary>' + "`r`n" + '            <ResourceDictionary.ThemeDictionaries>'
$cnt = [regex]::Matches($appContent, [regex]::Escape($anchorOld)).Count
Log "  gate2: ResourceDictionary anchor count = $cnt (must be 1)"
Assert ($cnt -eq 1) "ResourceDictionary anchor count=$cnt - already merged or changed"

$cntMerged = [regex]::Matches($appContent, [regex]::Escape('ResourceDictionary.MergedDictionaries')).Count
Log "  gate3: MergedDictionaries token count = $cntMerged (must be 0)"
Assert ($cntMerged -eq 0) "MergedDictionaries already present - patch may already be applied"

# STEP 3: write Theme.axaml (new file)
Log "STEP 3: write Theme.axaml"
$themeContent = @'
<ResourceDictionary xmlns="https://github.com/avaloniaui"
                    xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml">

    <!-- ============================================================
         THEME.axaml - neutral design tokens (scaffold)
         Added 2026-12-07 (patch 0.8.15a).
         Does NOT change existing palette; only infrastructure.
         ============================================================ -->

    <ResourceDictionary.ThemeDictionaries>

        <!-- ====================== LIGHT ====================== -->
        <ResourceDictionary x:Key="Light">
            <Color x:Key="Color.Background">#FFFFFF</Color>
            <Color x:Key="Color.Surface">#FFFFFF</Color>
            <Color x:Key="Color.SurfaceElevated">#FFFFFF</Color>
            <Color x:Key="Color.SurfaceMuted">#F5F5F5</Color>
            <Color x:Key="Color.Border">#E2E8F0</Color>
            <Color x:Key="Color.BorderStrong">#CBD5E1</Color>
            <Color x:Key="Color.TextPrimary">#000000</Color>
            <Color x:Key="Color.TextSecondary">#5A5A5A</Color>
            <Color x:Key="Color.TextMuted">#8A8A8A</Color>
            <Color x:Key="Color.TextOnPrimary">#FFFFFF</Color>
            <Color x:Key="Color.OverlayBackdrop">#B3000000</Color>

            <BoxShadows x:Key="Shadow.Card">0 8 20 0 #2E000000</BoxShadows>
            <BoxShadows x:Key="Shadow.CardHover">0 4 16 0 #30000000</BoxShadows>
            <BoxShadows x:Key="Shadow.Overlay">0 8 32 0 #40000000</BoxShadows>
        </ResourceDictionary>

        <!-- ====================== DARK ====================== -->
        <ResourceDictionary x:Key="Dark">
            <Color x:Key="Color.Background">#1A1A1A</Color>
            <Color x:Key="Color.Surface">#383838</Color>
            <Color x:Key="Color.SurfaceElevated">#2A2A2A</Color>
            <Color x:Key="Color.SurfaceMuted">#252525</Color>
            <Color x:Key="Color.Border">#3A3A3A</Color>
            <Color x:Key="Color.BorderStrong">#4A4A4A</Color>
            <Color x:Key="Color.TextPrimary">#FFFFFF</Color>
            <Color x:Key="Color.TextSecondary">#A0A0A0</Color>
            <Color x:Key="Color.TextMuted">#707070</Color>
            <Color x:Key="Color.TextOnPrimary">#0A0A0A</Color>
            <Color x:Key="Color.OverlayBackdrop">#CC000000</Color>

            <BoxShadows x:Key="Shadow.Card">0 8 24 0 #CC000000</BoxShadows>
            <BoxShadows x:Key="Shadow.CardHover">0 4 16 0 #80000000</BoxShadows>
            <BoxShadows x:Key="Shadow.Overlay">0 8 32 0 #A0000000</BoxShadows>
        </ResourceDictionary>

    </ResourceDictionary.ThemeDictionaries>

    <!-- ============================================================
         BRUSH WRAPPERS (theme-aware)
         ============================================================ -->
    <SolidColorBrush x:Key="Brush.Background"        Color="{DynamicResource Color.Background}" />
    <SolidColorBrush x:Key="Brush.Surface"           Color="{DynamicResource Color.Surface}" />
    <SolidColorBrush x:Key="Brush.SurfaceElevated"   Color="{DynamicResource Color.SurfaceElevated}" />
    <SolidColorBrush x:Key="Brush.SurfaceMuted"      Color="{DynamicResource Color.SurfaceMuted}" />
    <SolidColorBrush x:Key="Brush.Border"            Color="{DynamicResource Color.Border}" />
    <SolidColorBrush x:Key="Brush.BorderStrong"      Color="{DynamicResource Color.BorderStrong}" />
    <SolidColorBrush x:Key="Brush.TextPrimary"       Color="{DynamicResource Color.TextPrimary}" />
    <SolidColorBrush x:Key="Brush.TextSecondary"     Color="{DynamicResource Color.TextSecondary}" />
    <SolidColorBrush x:Key="Brush.TextMuted"         Color="{DynamicResource Color.TextMuted}" />
    <SolidColorBrush x:Key="Brush.TextOnPrimary"     Color="{DynamicResource Color.TextOnPrimary}" />
    <SolidColorBrush x:Key="Brush.OverlayBackdrop"   Color="{DynamicResource Color.OverlayBackdrop}" />

    <!-- ============================================================
         BORDER (thin / strong) - for "lean" no-shadow style
         To disable thin border: set Border.Thickness.Thin value to 0.
         ============================================================ -->
    <Thickness x:Key="Border.Thickness.None">0</Thickness>
    <Thickness x:Key="Border.Thickness.Thin">1</Thickness>
    <SolidColorBrush x:Key="Border.ThinBrush"        Color="{DynamicResource Color.Border}" />
    <SolidColorBrush x:Key="Border.ThinBrushStrong"  Color="{DynamicResource Color.BorderStrong}" />

    <!-- ============================================================
         RADII
         ============================================================ -->
    <CornerRadius x:Key="Radius.None">0</CornerRadius>
    <CornerRadius x:Key="Radius.Sm">4</CornerRadius>
    <CornerRadius x:Key="Radius.Md">8</CornerRadius>
    <CornerRadius x:Key="Radius.Lg">12</CornerRadius>
    <CornerRadius x:Key="Radius.Pill">999</CornerRadius>

    <!-- ============================================================
         SPACING
         ============================================================ -->
    <Thickness x:Key="Spacing.Xs">2</Thickness>
    <Thickness x:Key="Spacing.Sm">4</Thickness>
    <Thickness x:Key="Spacing.Md">8</Thickness>
    <Thickness x:Key="Spacing.Lg">12</Thickness>
    <Thickness x:Key="Spacing.Xl">16</Thickness>

    <!-- Convenience padding tokens -->
    <Thickness x:Key="Padding.Card">12</Thickness>
    <Thickness x:Key="Padding.CardInfo">8,6,8,8</Thickness>
    <Thickness x:Key="Padding.Overlay">20</Thickness>
    <Thickness x:Key="Padding.ThinBorder">1</Thickness>

    <!-- ============================================================
         TYPOGRAPHY
         ============================================================ -->
    <FontFamily x:Key="Font.Default">Inter, Segoe UI</FontFamily>
    <x:Double x:Key="FontSize.Xs">11</x:Double>
    <x:Double x:Key="FontSize.Sm">12</x:Double>
    <x:Double x:Key="FontSize.Md">13</x:Double>
    <x:Double x:Key="FontSize.Lg">15</x:Double>
    <x:Double x:Key="FontSize.Xl">18</x:Double>

    <!-- ============================================================
         SEMANTIC ALIASES (for new views: cards, overlay)
         ============================================================ -->
    <!-- Card -->
    <SolidColorBrush x:Key="Card.ImageBackground" Color="{DynamicResource Color.SurfaceMuted}" />
    <SolidColorBrush x:Key="Card.InfoBackground"  Color="{DynamicResource Color.Surface}" />
    <SolidColorBrush x:Key="Card.InfoForeground"  Color="{DynamicResource Color.TextPrimary}" />
    <SolidColorBrush x:Key="Card.TitleForeground" Color="{DynamicResource Color.TextPrimary}" />
    <SolidColorBrush x:Key="Card.MetaForeground"  Color="{DynamicResource Color.TextSecondary}" />
    <CornerRadius x:Key="Card.CornerRadius" Value="8" />

    <!-- Overlay -->
    <SolidColorBrush x:Key="Overlay.Backdrop"     Color="{DynamicResource Color.OverlayBackdrop}" />
    <SolidColorBrush x:Key="Overlay.Surface"      Color="{DynamicResource Color.SurfaceElevated}" />
    <CornerRadius x:Key="Overlay.CornerRadius" Value="12" />

</ResourceDictionary>
'@

[System.IO.File]::WriteAllText($themeAxaml, $themeContent, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $themeAxaml"

# STEP 4: merge into App.axaml
Log "STEP 4: merge Theme.axaml into App.axaml"
$anchorNew = '        <ResourceDictionary>' + "`r`n" +
             '            <ResourceDictionary.MergedDictionaries>' + "`r`n" +
             '                <ResourceInclude Source="avares://MiniCodex.App/Theme.axaml" />' + "`r`n" +
             '            </ResourceDictionary.MergedDictionaries>' + "`r`n" +
             '            <ResourceDictionary.ThemeDictionaries>'

$appContent = Replace-Exact -Content $appContent -Old $anchorOld -New $anchorNew -ExpectedCount 1
Log "  inserted [MergedDictionaries]"

[System.IO.File]::WriteAllText($appAxaml, $appContent, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $appAxaml"

# STEP 5: build gatekeeper (R19, R22, Debug)
Log "STEP 5: build gatekeeper (App.csproj, Debug)"
Push-Location $projectRoot
try {
    $buildOut = & dotnet build 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1
    $buildExit = $LASTEXITCODE
    foreach ($ln in $buildOut) {
        Write-Host $ln
        [System.IO.File]::AppendAllText($logPath, "$ln`r`n", (New-Object System.Text.UTF8Encoding($false)))
    }
} finally {
    Pop-Location
}
Assert ($buildExit -eq 0) "dotnet build failed (exit=$buildExit)"
Log "  build OK"

# STEP 6: CHANGELOG (R10)
Log "STEP 6: CHANGELOG prepend entry + marker"
$marker = '<!-- patch 0.8.15a-theme-scaffold-neutral applied -->'
$entry = @'
## 0.8.15a - Theme.axaml scaffold (neutral tokens, no visual change)

- New file: src/MiniCodex.App/Theme.axaml.
- Neutral tokens: Color.* (Background/Surface/Border/Text), Brush.*, Shadow.*, Border.*, Radius.*, Spacing.*, FontSize.*, Card.*, Overlay.*.
- Light and Dark palettes defined.
- Merged into App.axaml via ResourceDictionary.MergedDictionaries (existing palette untouched).
- Zero visual change: no view migrated yet. Ready for 0.8.15b/c/d.
- Blur for Overlay deferred to after 0.5.0 (ExperimentalAcrylicBorder).

'@
if (Test-Path $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    if ($cl.Contains($marker)) {
        Log "  marker already present - skipping CHANGELOG"
    } else {
        $cl2 = $entry + $marker + "`r`n`r`n" + $cl
        [System.IO.File]::WriteAllText($changelogPath, $cl2, (New-Object System.Text.UTF8Encoding($false)))
        Log "  prepended entry + marker"
    }
} else {
    Log "  WARN: CHANGELOG.md not found - skipping"
}

Log ""
Log "=== patch $version DONE ==="
Write-Host ""
Write-Host "Smoke (run manually, R24 absolute path):"
Write-Host "  dotnet run --project 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'"
Write-Host ""
Write-Host "Expected: app starts; appearance IDENTICAL to pre-patch."
Write-Host "If any color changed -> revert (backup available in patches\$version\backup)."
# patch_0.8.28f-lightbox-zoom.2.ps1 - fix: zoom-to-center via Viewbox + Stretch=None
$version = '0.8.28f-lightbox-zoom.2'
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

# STEP 2: build anchor blocks using generated spaces
Log "STEP 2: build anchor blocks"
$sp32 = ' ' * 32
$sp36 = ' ' * 36
$sp40 = ' ' * 40
$sp44 = ' ' * 44
$sp45 = ' ' * 45

$oldLines = @(
    ($sp32 + '<Border ClipToBounds="True" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" Margin="80,60,80,120">'),
    ($sp36 + '<Border HorizontalAlignment="Center" VerticalAlignment="Center"'),
    ($sp44 + 'RenderTransformOrigin="0.5,0.5"'),
    ($sp44 + 'PointerWheelChanged="OnLightboxPointerWheel"'),
    ($sp44 + 'DoubleTapped="OnLightboxDoubleTapped">'),
    ($sp40 + '<Border.RenderTransform>'),
    ($sp44 + '<ScaleTransform ScaleX="{Binding ZoomLevel}" ScaleY="{Binding ZoomLevel}"/>'),
    ($sp40 + '</Border.RenderTransform>'),
    ($sp40 + '<Image Source="{Binding LightboxImage}" Stretch="Uniform"/>'),
    ($sp36 + '</Border>'),
    ($sp32 + '</Border>')
)
$oldBlock = $oldLines -join $nl

$newLines = @(
    ($sp32 + '<Border ClipToBounds="True" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" Margin="80,60,80,120"'),
    ($sp40 + 'PointerWheelChanged="OnLightboxPointerWheel"'),
    ($sp40 + 'DoubleTapped="OnLightboxDoubleTapped">'),
    ($sp36 + '<Viewbox Stretch="Uniform" HorizontalAlignment="Center" VerticalAlignment="Center"'),
    ($sp45 + 'RenderTransformOrigin="0.5,0.5">'),
    ($sp40 + '<Viewbox.RenderTransform>'),
    ($sp44 + '<ScaleTransform ScaleX="{Binding ZoomLevel}" ScaleY="{Binding ZoomLevel}"/>'),
    ($sp40 + '</Viewbox.RenderTransform>'),
    ($sp40 + '<Image Source="{Binding LightboxImage}" Stretch="None"/>'),
    ($sp36 + '</Viewbox>'),
    ($sp32 + '</Border>')
)
$newBlock = $newLines -join $nl

# STEP 3: pre-flight
Log "STEP 3: pre-flight checks"

$g1 = [regex]::Matches($xamlContent, [regex]::Escape($oldBlock)).Count
Log "  gate1: old Border-wrapper block count = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($xamlContent, [regex]::Escape('<Viewbox Stretch="Uniform"')).Count
Log "  gate2: '<Viewbox Stretch="Uniform"' count = $g2 (must be 0)"; Assert "gate2" ($g2 -eq 0)

$g3 = [regex]::Matches($xamlContent, [regex]::Escape('<Image Source="{Binding LightboxImage}" Stretch="None"')).Count
Log "  gate3: Image Stretch=None count = $g3 (must be 0)"; Assert "gate3" ($g3 -eq 0)

# STEP 4: apply
Log "STEP 4: apply Viewbox replacement"
Replace-Exact $xamlPath $oldBlock $newBlock 1

# Post-write diagnostics
$post = [System.IO.File]::ReadAllText($xamlPath)
Log ("  post: Viewbox count = {0} (must be 1)" -f ([regex]::Matches($post, [regex]::Escape('<Viewbox ')).Count))
Log ("  post: Image Stretch=None count = {0} (must be 1)" -f ([regex]::Matches($post, [regex]::Escape('<Image Source="{Binding LightboxImage}" Stretch="None"')).Count))
Log ("  post: Border.RenderTransform count = {0} (must be 0)" -f ([regex]::Matches($post, [regex]::Escape('<Border.RenderTransform>')).Count))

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
            '## 0.8.28f-lightbox-zoom.2 - 2026-12-19',
            '',
            '- Fix: zoom-to-center (round 2) - RenderTransformOrigin did not apply on nested Border/Image',
            '  - Replaced inner Border + Image(Stretch=Uniform) with Viewbox(Stretch=Uniform) + Image(Stretch=None)',
            '  - Viewbox bounds = fitted bitmap; RenderTransformOrigin=0.5,0.5 scales from true center',
            '  - Moved PointerWheelChanged/DoubleTapped to outer Border (works over whole slot)',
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
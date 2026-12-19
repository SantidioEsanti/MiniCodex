# patch_0.8.28f-lightbox-zoom.1.ps1 - fix: zoom-to-center via centered wrapper Border
$version = '0.8.28f-lightbox-zoom.1'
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

# STEP 2: build old block (from patch 0.8.28f)
$oldLines = @(
    '<Border ClipToBounds="True" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" Margin="80,60,80,120">',
    '                                    <Image Source="{Binding LightboxImage}" Stretch="Uniform"',
    '                                           HorizontalAlignment="Center" VerticalAlignment="Center"',
    '                                           RenderTransformOrigin="0.5,0.5"',
    '                                           PointerWheelChanged="OnLightboxPointerWheel"',
    '                                           DoubleTapped="OnLightboxDoubleTapped">',
    '                                        <Image.RenderTransform>',
    '                                            <ScaleTransform ScaleX="{Binding ZoomLevel}" ScaleY="{Binding ZoomLevel}"/>',
    '                                        </Image.RenderTransform>',
    '                                    </Image>',
    '                                </Border>'
)
$oldBlock = $oldLines -join $nl

# STEP 3: pre-flight
Log "STEP 2: pre-flight checks"

$g1 = [regex]::Matches($xamlContent, [regex]::Escape($oldBlock)).Count
Log "  gate1: old Image-block anchor = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($xamlContent, [regex]::Escape('<Border HorizontalAlignment="Center" VerticalAlignment="Center"')).Count
Log "  gate2: centered wrapper Border count = $g2 (must be 0)"; Assert "gate2" ($g2 -eq 0)

# STEP 4: replace
Log "STEP 3: replace with centered wrapper Border"

$newLines = @(
    '<Border ClipToBounds="True" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" Margin="80,60,80,120">',
    '                                    <Border HorizontalAlignment="Center" VerticalAlignment="Center"',
    '                                            RenderTransformOrigin="0.5,0.5"',
    '                                            PointerWheelChanged="OnLightboxPointerWheel"',
    '                                            DoubleTapped="OnLightboxDoubleTapped">',
    '                                        <Border.RenderTransform>',
    '                                            <ScaleTransform ScaleX="{Binding ZoomLevel}" ScaleY="{Binding ZoomLevel}"/>',
    '                                        </Border.RenderTransform>',
    '                                        <Image Source="{Binding LightboxImage}" Stretch="Uniform"/>',
    '                                    </Border>',
    '                                </Border>'
)
$newBlock = $newLines -join $nl
Replace-Exact $xamlPath $oldBlock $newBlock 1

# STEP 5: build gatekeeper
Log "STEP 4: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

# STEP 6: CHANGELOG
Log "STEP 5: prepend CHANGELOG"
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
            '## 0.8.28f-lightbox-zoom.1 - 2026-12-19',
            '',
            '- Fix: zoom went from top-left instead of center',
            '  - RenderTransformOrigin on Image ignored (Image bounds = full slot, not visible bitmap)',
            '  - Wrapped Image in centered Border; RenderTransformOrigin + ScaleTransform on wrapper',
            '  - Wrapper bounds = bitmap bounds -> zoom-to-center works',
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
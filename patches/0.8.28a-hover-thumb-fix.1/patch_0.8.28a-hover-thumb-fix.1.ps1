# patch_0.8.28a-hover-thumb-fix.1.ps1 - fix line-ending normalization in anchor block
$version = '0.8.28a-hover-thumb-fix.1'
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

$thumbPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\CardAssetThumbnail.cs'
$appCsproj = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log "projectRoot = $projectRoot"
Log "thumbPath   = $thumbPath"

# STEP 1: backup
Log "STEP 1: backup"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
Copy-Item -LiteralPath $thumbPath -Destination (Join-Path $backupDir 'CardAssetThumbnail.cs') -Force
Log "  backed up 1 file"

$thumbContent = [System.IO.File]::ReadAllText($thumbPath)
$nl = "`r`n"
if (-not $thumbContent.Contains("`r`n") -and $thumbContent.Contains("`n")) { $nl = "`n" }
$nlDesc = 'CRLF'; if ($nl -eq "`n") { $nlDesc = 'LF' }
Log "  nl=$nlDesc"

# STEP 2: pre-flight
Log "STEP 2: pre-flight checks"

$g1 = [regex]::Matches($thumbContent, [regex]::Escape('if (bmp != null) Thumbnail = bmp;')).Count
Log "  gate1: 'if (bmp != null) Thumbnail = bmp;' count = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($thumbContent, [regex]::Escape('Dispatcher.UIThread.InvokeAsync')).Count
Log "  gate2: 'Dispatcher.UIThread.InvokeAsync' count = $g2 (must be 0)"; Assert "gate2" ($g2 -eq 0)

$g3 = [regex]::Matches($thumbContent, [regex]::Escape('[CardAssetThumbnail] LoadThumbnailAsync failed')).Count
Log "  gate3: log-anchor count = $g3 (must be 0)"; Assert "gate3" ($g3 -eq 0)

# STEP 3: apply (build anchor from lines, no here-string)
Log "STEP 3: apply fix"

$oldLines = @(
    '        if (bmp != null) Thumbnail = bmp;',
    '    }',
    '    catch { }'
)
$oldBlock = $oldLines -join $nl

$newLines = @(
    '        if (bmp != null)',
    '        {',
    '            await Avalonia.Threading.Dispatcher.UIThread.InvokeAsync(() => Thumbnail = bmp);',
    '        }',
    '    }',
    '    catch (Exception ex)',
    '    {',
    '        MiniCodex.Core.Logging.Log.Exception("[CardAssetThumbnail] LoadThumbnailAsync failed", ex);',
    '    }'
)
$newBlock = $newLines -join $nl

Replace-Exact $thumbPath $oldBlock $newBlock 1

# STEP 4: build gatekeeper
Log "STEP 4: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

# STEP 5: CHANGELOG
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
            '## 0.8.28a-hover-thumb-fix.1 - 2026-12-12',
            '',
            '- Fix: hover thumbnails rendered empty (Bitmap created off UI thread)',
            '  - CardAssetThumbnail.LoadThumbnailAsync: wrap Thumbnail= in Dispatcher.UIThread.InvokeAsync',
            '  - catch{ } replaced with Log.Exception (diagnostics for future)',
            '- .1: line-ending normalization fixed (build anchor from lines, not here-string)',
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
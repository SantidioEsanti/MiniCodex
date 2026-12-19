# patch_0.8.29b-en-plural-forms.ps1 - EN singular/plural for polygons/files counters
$version = '0.8.29b-en-plural-forms'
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

$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardViewModel.cs'
$appCsproj = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log "projectRoot = $projectRoot"
Log "vmPath      = $vmPath"

# STEP 1: backup
Log "STEP 1: backup"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
Copy-Item -LiteralPath $vmPath -Destination (Join-Path $backupDir 'ModelCardViewModel.cs') -Force
Log "  backed up 1 file"

$vmContent = [System.IO.File]::ReadAllText($vmPath)
$nl = "`r`n"
if (-not $vmContent.Contains("`r`n") -and $vmContent.Contains("`n")) { $nl = "`n" }
$nlDesc = 'CRLF'; if ($nl -eq "`n") { $nlDesc = 'LF' }
Log "  nl=$nlDesc"

# STEP 2: pre-flight
Log "STEP 2: pre-flight checks"

$g1 = [regex]::Matches($vmContent, [regex]::Escape('    private string FormatPolygons(long n, System.Globalization.CultureInfo culture)')).Count
Log "  gate1: FormatPolygons(long) decl = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($vmContent, [regex]::Escape('    private string FormatFiles(int n, System.Globalization.CultureInfo culture)')).Count
Log "  gate2: FormatFiles(int) decl = $g2 (must be 1)"; Assert "gate2" ($g2 -eq 1)

$polyFallbackLines = @(
    '        return string.Format(culture, Loc("Library.Hover.PolygonsFormat", "{0:N0} tris"), n);',
    '    }'
)
$polyFallback = $polyFallbackLines -join $nl
$g3 = [regex]::Matches($vmContent, [regex]::Escape($polyFallback)).Count
Log "  gate3: FormatPolygons fallback anchor = $g3 (must be 1)"; Assert "gate3" ($g3 -eq 1)

$fileFallbackLines = @(
    '        return string.Format(culture, Loc("Library.Hover.FilesFormat", "{0} files"), n);',
    '    }'
)
$fileFallback = $fileFallbackLines -join $nl
$g4 = [regex]::Matches($vmContent, [regex]::Escape($fileFallback)).Count
Log "  gate4: FormatFiles fallback anchor = $g4 (must be 1)"; Assert "gate4" ($g4 -eq 1)

$g5 = [regex]::Matches($vmContent, [regex]::Escape('n == 1 ? "polygon" : "polygons"')).Count
Log "  gate5: EN polygon branch = $g5 (must be 0)"; Assert "gate5" ($g5 -eq 0)

$g6 = [regex]::Matches($vmContent, [regex]::Escape('n == 1 ? "file" : "files"')).Count
Log "  gate6: EN file branch = $g6 (must be 0)"; Assert "gate6" ($g6 -eq 0)

# STEP 3: FormatPolygons - insert EN branch
Log "STEP 3: FormatPolygons - add EN branch"
$polyNewLines = @(
    '        if (culture.TwoLetterISOLanguageName == "en")',
    '        {',
    '            string word = n == 1 ? "polygon" : "polygons";',
    '            return string.Format(culture, "{0:N0} {1}", n, word);',
    '        }',
    '        return string.Format(culture, Loc("Library.Hover.PolygonsFormat", "{0:N0} tris"), n);',
    '    }'
)
$polyNew = $polyNewLines -join $nl
Replace-Exact $vmPath $polyFallback $polyNew 1

# STEP 4: FormatFiles - insert EN branch
Log "STEP 4: FormatFiles - add EN branch"
$fileNewLines = @(
    '        if (culture.TwoLetterISOLanguageName == "en")',
    '        {',
    '            string word = n == 1 ? "file" : "files";',
    '            return string.Format(culture, "{0} {1}", n, word);',
    '        }',
    '        return string.Format(culture, Loc("Library.Hover.FilesFormat", "{0} files"), n);',
    '    }'
)
$fileNew = $fileNewLines -join $nl
Replace-Exact $vmPath $fileFallback $fileNew 1

# Post-write sanity
$post = [System.IO.File]::ReadAllText($vmPath)
Log ("  post: EN polygon branch count = {0} (must be 1)" -f ([regex]::Matches($post, [regex]::Escape('n == 1 ? "polygon" : "polygons"')).Count))
Log ("  post: EN file branch count = {0} (must be 1)" -f ([regex]::Matches($post, [regex]::Escape('n == 1 ? "file" : "files"')).Count))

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
            '## 0.8.29b-en-plural-forms - 2026-12-19',
            '',
            '- Backlog: EN singular/plural for polygons/files counters',
            '  - 1 polygon / N polygons',
            '  - 1 file / N files',
            '- ModelCardViewModel: added EN branches in FormatPolygons and FormatFiles',
            '  - Other languages still fall back to lang keys (Loc)',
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
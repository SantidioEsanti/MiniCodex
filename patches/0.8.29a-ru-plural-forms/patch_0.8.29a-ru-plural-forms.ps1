# patch_0.8.29a-ru-plural-forms.ps1 - RU plural forms for polygons/files counters
$version = '0.8.29a-ru-plural-forms'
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

function Convert-UnicodeEscapes {
    param([string]$text)
    return [regex]::Replace($text, '\\u([0-9A-Fa-f]{4})', {
        param($m)
        return [string][char][Convert]::ToInt32($m.Groups[1].Value, 16)
    })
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

$oldBlockLines = @(
    '        PolygonsText  = string.Format(culture, Loc("Library.Hover.PolygonsFormat", "{0:N0} tris"), _polygonCount);',
    '        FileCountText = string.Format(culture, Loc("Library.Hover.FilesFormat", "{0} files"), _fileCount);'
)
$oldBlock = $oldBlockLines -join $nl
$g1 = [regex]::Matches($vmContent, [regex]::Escape($oldBlock)).Count
Log "  gate1: old 2-line block count = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($vmContent, [regex]::Escape('FormatPolygons')).Count
Log "  gate2: FormatPolygons count = $g2 (must be 0)"; Assert "gate2" ($g2 -eq 0)

$g3 = [regex]::Matches($vmContent, [regex]::Escape('FormatFiles')).Count
Log "  gate3: FormatFiles count = $g3 (must be 0)"; Assert "gate3" ($g3 -eq 0)

$g4 = [regex]::Matches($vmContent, [regex]::Escape('PluralRu')).Count
Log "  gate4: PluralRu count = $g4 (must be 0)"; Assert "gate4" ($g4 -eq 0)

$anchorLines = @(
    '        HasMultipleFiles = _fileCount > 1;',
    '        Raise(nameof(HasMultipleFiles));',
    '    }'
)
$anchor = $anchorLines -join $nl
$g5 = [regex]::Matches($vmContent, [regex]::Escape($anchor)).Count
Log "  gate5: method-end anchor count = $g5 (must be 1)"; Assert "gate5" ($g5 -eq 1)

# STEP 3: replace 2 lines
Log "STEP 3: replace 2 lines with FormatPolygons/FormatFiles calls"
$newBlockLines = @(
    '        PolygonsText  = FormatPolygons(_polygonCount, culture);',
    '        FileCountText = FormatFiles(_fileCount, culture);'
)
$newBlock = $newBlockLines -join $nl
Replace-Exact $vmPath $oldBlock $newBlock 1

# STEP 4: insert helpers after RecomputeDisplayTexts
Log "STEP 4: insert PluralRu + FormatPolygons + FormatFiles helpers"

$ruPolyOne   = Convert-UnicodeEscapes '\u043F\u043E\u043B\u0438\u0433\u043E\u043D'
$ruPolyFew   = Convert-UnicodeEscapes '\u043F\u043E\u043B\u0438\u0433\u043E\u043D\u0430'
$ruPolyMany  = Convert-UnicodeEscapes '\u043F\u043E\u043B\u0438\u0433\u043E\u043D\u043E\u0432'
$ruFileOne   = Convert-UnicodeEscapes '\u0444\u0430\u0439\u043B'
$ruFileFew   = Convert-UnicodeEscapes '\u0444\u0430\u0439\u043B\u0430'
$ruFileMany  = Convert-UnicodeEscapes '\u0444\u0430\u0439\u043B\u043E\u0432'

$helperLines = @(
    '        HasMultipleFiles = _fileCount > 1;',
    '        Raise(nameof(HasMultipleFiles));',
    '    }',
    '',
    '    private static string PluralRu(int n, string one, string few, string many)',
    '    {',
    '        int m10 = n % 10;',
    '        int m100 = n % 100;',
    '        if (m10 == 1 && m100 != 11) return one;',
    '        if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return few;',
    '        return many;',
    '    }',
    '',
    '    private string FormatPolygons(int n, System.Globalization.CultureInfo culture)',
    '    {',
    '        if (culture.TwoLetterISOLanguageName == "ru")',
    '        {',
    ('            string word = PluralRu(n, "' + $ruPolyOne + '", "' + $ruPolyFew + '", "' + $ruPolyMany + '");'),
    '            return string.Format(culture, "{0:N0} {1}", n, word);',
    '        }',
    '        return string.Format(culture, Loc("Library.Hover.PolygonsFormat", "{0:N0} tris"), n);',
    '    }',
    '',
    '    private string FormatFiles(int n, System.Globalization.CultureInfo culture)',
    '    {',
    '        if (culture.TwoLetterISOLanguageName == "ru")',
    '        {',
    ('            string word = PluralRu(n, "' + $ruFileOne + '", "' + $ruFileFew + '", "' + $ruFileMany + '");'),
    '            return string.Format(culture, "{0} {1}", n, word);',
    '        }',
    '        return string.Format(culture, Loc("Library.Hover.FilesFormat", "{0} files"), n);',
    '    }'
)
$helperBlock = $helperLines -join $nl
Replace-Exact $vmPath $anchor $helperBlock 1

# Post-write sanity
$post = [System.IO.File]::ReadAllText($vmPath)
Log ("  post: PluralRu count = {0} (must be 2: def + 2 calls)" -f ([regex]::Matches($post, [regex]::Escape('PluralRu')).Count))
Log ("  post: FormatPolygons count = {0} (must be 2)" -f ([regex]::Matches($post, [regex]::Escape('FormatPolygons')).Count))
Log ("  post: FormatFiles count = {0} (must be 2)" -f ([regex]::Matches($post, [regex]::Escape('FormatFiles')).Count))
Log ("  post: Cyrillic present = {0}" -f ($post.Contains($ruFileOne)))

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
            '## 0.8.29a-ru-plural-forms - 2026-12-19',
            '',
            '- Backlog: RU plural forms for polygons/files counters',
            '  - 1 polygon -> 1 polygon (RU: 1 poligon, 2-4 poligona, 5+ poligonov)',
            '  - Same for files (1 fayl / 2-4 fayla / 5+ faylov)',
            '- ModelCardViewModel: added PluralRu + FormatPolygons + FormatFiles helpers',
            '  - EN unchanged (uses lang keys PolygonsFormat/FilesFormat)',
            '  - RU computed in C# (avoids 6 extra lang keys, R16 atomic)',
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
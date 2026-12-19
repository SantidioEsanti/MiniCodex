# patch_0.8.29a-ru-plural-forms.1.ps1 - fix CS1503: _polygonCount is long, not int
$version = '0.8.29a-ru-plural-forms.1'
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

$g1 = [regex]::Matches($vmContent, [regex]::Escape('    private static string PluralRu(int n, string one, string few, string many)')).Count
Log "  gate1: PluralRu(int) decl count = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($vmContent, [regex]::Escape('    private string FormatPolygons(int n, System.Globalization.CultureInfo culture)')).Count
Log "  gate2: FormatPolygons(int) decl count = $g2 (must be 1)"; Assert "gate2" ($g2 -eq 1)

$g3 = [regex]::Matches($vmContent, [regex]::Escape('        int m10 = n % 10;')).Count
Log "  gate3: 'int m10 = n % 10;' count = $g3 (must be 1)"; Assert "gate3" ($g3 -eq 1)

$g4 = [regex]::Matches($vmContent, [regex]::Escape('        int m100 = n % 100;')).Count
Log "  gate4: 'int m100 = n % 100;' count = $g4 (must be 1)"; Assert "gate4" ($g4 -eq 1)

$g5 = [regex]::Matches($vmContent, [regex]::Escape('    private static string PluralRu(long n')).Count
Log "  gate5: PluralRu(long) count = $g5 (must be 0)"; Assert "gate5" ($g5 -eq 0)

$g6 = [regex]::Matches($vmContent, [regex]::Escape('    private string FormatPolygons(long n')).Count
Log "  gate6: FormatPolygons(long) count = $g6 (must be 0)"; Assert "gate6" ($g6 -eq 0)

# STEP 3: PluralRu int -> long (whole block, 4 lines)
Log "STEP 3: PluralRu int -> long"
$pluralOldLines = @(
    '    private static string PluralRu(int n, string one, string few, string many)',
    '    {',
    '        int m10 = n % 10;',
    '        int m100 = n % 100;'
)
$pluralOld = $pluralOldLines -join $nl
$pluralNewLines = @(
    '    private static string PluralRu(long n, string one, string few, string many)',
    '    {',
    '        long m10 = n % 10;',
    '        long m100 = n % 100;'
)
$pluralNew = $pluralNewLines -join $nl
Replace-Exact $vmPath $pluralOld $pluralNew 1

# STEP 4: FormatPolygons int -> long
Log "STEP 4: FormatPolygons int -> long"
Replace-Exact $vmPath '    private string FormatPolygons(int n, System.Globalization.CultureInfo culture)' '    private string FormatPolygons(long n, System.Globalization.CultureInfo culture)' 1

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
            '## 0.8.29a-ru-plural-forms.1 - 2026-12-19',
            '',
            '- Fix CS1503: _polygonCount is long, not int',
            '  - PluralRu(int n, ...) -> PluralRu(long n, ...)',
            '  - int m10/m100 -> long m10/m100',
            '  - FormatPolygons(int n, ...) -> FormatPolygons(long n, ...)',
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
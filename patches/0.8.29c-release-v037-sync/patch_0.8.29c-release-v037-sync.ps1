# patch_0.8.29c-release-v037-sync.ps1 - Release sync to 0.3.7
$version = '0.8.29c-release-v037-sync'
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

$csprojPath = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$handoffPath = Join-Path $projectRoot 'docs\HANDOFF.md'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$appCsproj = $csprojPath

Log "projectRoot = $projectRoot"
Log "csproj      = $csprojPath"
Log "handoff     = $handoffPath"
Log "changelog   = $changelogPath"

# STEP 1: backup
Log "STEP 1: backup 3 files"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
Copy-Item -LiteralPath $csprojPath -Destination (Join-Path $backupDir 'MiniCodex.App.csproj') -Force
Copy-Item -LiteralPath $handoffPath -Destination (Join-Path $backupDir 'HANDOFF.md') -Force
Copy-Item -LiteralPath $changelogPath -Destination (Join-Path $backupDir 'CHANGELOG.md') -Force
Log "  backed up 3 files"

$csprojContent = [System.IO.File]::ReadAllText($csprojPath)
$handoffContent = [System.IO.File]::ReadAllText($handoffPath)
$changelogContent = [System.IO.File]::ReadAllText($changelogPath)

$nl = "`r`n"
if (-not $changelogContent.Contains("`r`n") -and $changelogContent.Contains("`n")) { $nl = "`n" }
$nlDesc = 'CRLF'; if ($nl -eq "`n") { $nlDesc = 'LF' }
Log "  nl=$nlDesc"

# STEP 2: pre-flight (convergent-set)
Log "STEP 2: pre-flight checks"

$g1 = [regex]::Matches($csprojContent, [regex]::Escape('<Version>0.3.6</Version>')).Count
Log "  gate1: csproj Version=0.3.6 count = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($csprojContent, [regex]::Escape('<Version>0.3.7</Version>')).Count
Log "  gate2: csproj Version=0.3.7 count = $g2 (must be 0)"; Assert "gate2" ($g2 -eq 0)

$g3 = [regex]::Matches($csprojContent, [regex]::Escape('<AssemblyVersion>0.3.6.0</AssemblyVersion>')).Count
Log "  gate3: csproj AssemblyVersion=0.3.6.0 = $g3 (must be 1)"; Assert "gate3" ($g3 -eq 1)

$g4 = [regex]::Matches($csprojContent, [regex]::Escape('<FileVersion>0.3.6.0</FileVersion>')).Count
Log "  gate4: csproj FileVersion=0.3.6.0 = $g4 (must be 1)"; Assert "gate4" ($g4 -eq 1)

$g5 = [regex]::Matches($csprojContent, [regex]::Escape('<InformationalVersion>0.3.6</InformationalVersion>')).Count
Log "  gate5: csproj InformationalVersion=0.3.6 = $g5 (must be 1)"; Assert "gate5" ($g5 -eq 1)

$g6 = [regex]::Matches($handoffContent, [regex]::Escape('# HANDOFF - MiniCodex v0.3.6')).Count
Log "  gate6: HANDOFF header v0.3.6 = $g6 (must be 1)"; Assert "gate6" ($g6 -eq 1)

$g7 = [regex]::Matches($handoffContent, [regex]::Escape('# HANDOFF - MiniCodex v0.3.7')).Count
Log "  gate7: HANDOFF header v0.3.7 = $g7 (must be 0)"; Assert "gate7" ($g7 -eq 0)

$g8 = [regex]::Matches($handoffContent, [regex]::Escape('Date: 2026-12-11')).Count
Log "  gate8: HANDOFF Date 2026-12-11 = $g8 (must be 1)"; Assert "gate8" ($g8 -eq 1)

$g9 = [regex]::Matches($handoffContent, [regex]::Escape('Project version: 0.3.6 (released on GitHub)')).Count
Log "  gate9: HANDOFF Project version 0.3.6 = $g9 (must be 1)"; Assert "gate9" ($g9 -eq 1)

$g10 = [regex]::Matches($changelogContent, [regex]::Escape('## 0.3.7-release-sync')).Count
Log "  gate10: CHANGELOG 0.3.7-release-sync count = $g10 (must be 0)"; Assert "gate10" ($g10 -eq 0)

$g11 = [regex]::Matches($changelogContent, [regex]::Escape('<!-- patch 0.8.29b-en-plural-forms applied -->')).Count
Log "  gate11: CHANGELOG 0.8.29b marker = $g11 (must be 1)"; Assert "gate11" ($g11 -eq 1)

# STEP 3: csproj 4 replacements
Log "STEP 3: csproj version 0.3.6 -> 0.3.7"
Replace-Exact $csprojPath '<Version>0.3.6</Version>' '<Version>0.3.7</Version>' 1
Replace-Exact $csprojPath '<AssemblyVersion>0.3.6.0</AssemblyVersion>' '<AssemblyVersion>0.3.7.0</AssemblyVersion>' 1
Replace-Exact $csprojPath '<FileVersion>0.3.6.0</FileVersion>' '<FileVersion>0.3.7.0</FileVersion>' 1
Replace-Exact $csprojPath '<InformationalVersion>0.3.6</InformationalVersion>' '<InformationalVersion>0.3.7</InformationalVersion>' 1

# STEP 4: HANDOFF 3 replacements
Log "STEP 4: HANDOFF updates"
Replace-Exact $handoffPath '# HANDOFF - MiniCodex v0.3.6' '# HANDOFF - MiniCodex v0.3.7' 1
Replace-Exact $handoffPath 'Date: 2026-12-11' 'Date: 2026-12-19' 1
Replace-Exact $handoffPath 'Project version: 0.3.6 (released on GitHub)' 'Project version: 0.3.7 (released on GitHub)' 1

# STEP 5: CHANGELOG insert block at top (before 0.8.29b marker)
Log "STEP 5: CHANGELOG insert 0.3.7-release-sync block at top"

$ruExamples = Convert-UnicodeEscapes '1 \u0444\u0430\u0439\u043B / 2 \u0444\u0430\u0439\u043B\u0430 / 5 \u0444\u0430\u0439\u043B\u043E\u0432'

$blockLines = @(
    '## 0.3.7-release-sync',
    '',
    '### Changed',
    '- Release version 0.3.7 (Settings UX + Lightbox Navigation). Portable-only release (win-x64).',
    '- Settings UX (Iteration 2): colored status badges (Not found/Auto/Manual), path placeholder, short path with tooltip, primary Re-detect + Clear all.',
    '- Lightbox (Iteration 3): Reference/Photo groups, arrow navigation, glassmorphism info panel, keyboard (arrows + Esc), auto-hide (3s + 250ms fade), wheel zoom to center (0.5x-5x) + double-click reset.',
    '',
    '### Fixed',
    '- Hover thumbnails: empty on card hover (Bitmap created off UI thread).',
    ('- RU plural-forms: ' + $ruExamples + '.'),
    '- EN plural-forms: 1 file / N files.',
    '',
    '<!-- patch 0.8.29c-release-v037-sync applied -->',
    '',
    ''
)
$block = $blockLines -join $nl

$anchor = '<!-- patch 0.8.29b-en-plural-forms applied -->'
$cnt = [regex]::Matches($changelogContent, [regex]::Escape($anchor)).Count
if ($cnt -ne 1) { throw "CHANGELOG anchor count = $cnt (expected 1)" }
$newChangelog = $block + $changelogContent
[System.IO.File]::WriteAllText($changelogPath, $newChangelog, (New-Object System.Text.UTF8Encoding($false)))
Log "  inserted 0.3.7-release-sync block at top"

# Post-write sanity
$postCl = [System.IO.File]::ReadAllText($changelogPath)
Log ("  post: 0.3.7-release-sync count = {0} (must be 1)" -f ([regex]::Matches($postCl, [regex]::Escape('## 0.3.7-release-sync')).Count))
Log ("  post: 0.8.29b marker still present = {0}" -f ($postCl.Contains('<!-- patch 0.8.29b-en-plural-forms applied -->')))

# STEP 6: build gatekeeper
Log "STEP 6: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

# STEP 7: verify built binary version
Log "STEP 7: verify built binary version"
$dllPath = Join-Path $projectRoot 'src\MiniCodex.App\bin\Debug\net8.0\MiniCodex.dll'
if (Test-Path -LiteralPath $dllPath) {
    $vi = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($dllPath)
    Log "  FileVersion          = $($vi.FileVersion)"
    Log "  ProductVersion       = $($vi.ProductVersion)"
    $fvOk = ($vi.FileVersion -eq '0.3.7.0')
    $pvOk = ($vi.ProductVersion -like '0.3.7*')
    Log "  file version check: $fvOk"
    Log "  product version check: $pvOk"
    if (-not $fvOk -or -not $pvOk) { throw "binary version verification failed" }
    Log "  binary version verified"
} else {
    Log "  WARN: dll not found at $dllPath"
}

Log "=== patch $version DONE ==="
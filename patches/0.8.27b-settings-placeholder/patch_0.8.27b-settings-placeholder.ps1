# patch_0.8.27b-settings-placeholder.ps1 - Iteration 2.2: path placeholder instead of em-dash
$version = '0.8.27b-settings-placeholder'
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
    if ($cnt -ne $expected) { throw "Replace-Exact '$path': expected $expected occurrence(s), found $cnt" }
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

$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\IntegrationAppRowViewModel.cs'
$xamlPath = Join-Path $projectRoot 'src\MiniCodex.App\Views\SettingsView.axaml'
$enPath = Join-Path $projectRoot 'lang\en.json'
$ruPath = Join-Path $projectRoot 'lang\ru.json'
$appCsproj = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

$emDash = [string][char]0x2014
$wmAnchor = 'Watermark="' + $emDash + '"'
$wmNew = 'Watermark="{Binding PathPlaceholder}"'

$enText = 'Set path manually'
$ruText = Convert-UnicodeEscapes '\u0417\u0430\u0434\u0430\u0442\u044C \u043F\u0443\u0442\u044C \u0432\u0440\u0443\u0447\u043D\u0443\u044E'

Log "projectRoot = $projectRoot"
Log "vmPath      = $vmPath"
Log "xamlPath    = $xamlPath"
Log "enPath      = $enPath"
Log "ruPath      = $ruPath"
Log "enText      = $enText"
Log "ruText      = $ruText"

# STEP 1: backup
Log "STEP 1: backup"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
Copy-Item -LiteralPath $vmPath -Destination (Join-Path $backupDir 'IntegrationAppRowViewModel.cs') -Force
Copy-Item -LiteralPath $xamlPath -Destination (Join-Path $backupDir 'SettingsView.axaml') -Force
Copy-Item -LiteralPath $enPath -Destination (Join-Path $backupDir 'en.json') -Force
Copy-Item -LiteralPath $ruPath -Destination (Join-Path $backupDir 'ru.json') -Force
Log "  backed up 4 files"

$vmContent = [System.IO.File]::ReadAllText($vmPath)
$vmNl = "`r`n"
if (-not $vmContent.Contains("`r`n") -and $vmContent.Contains("`n")) { $vmNl = "`n" }
$vmNlDesc = 'CRLF'; if ($vmNl -eq "`n") { $vmNlDesc = 'LF' }
Log "  vmNl=$vmNlDesc"

$xamlContent = [System.IO.File]::ReadAllText($xamlPath)
$xamlNl = "`r`n"
if (-not $xamlContent.Contains("`r`n") -and $xamlContent.Contains("`n")) { $xamlNl = "`n" }
$xamlNlDesc = 'CRLF'; if ($xamlNl -eq "`n") { $xamlNlDesc = 'LF' }
Log "  xamlNl=$xamlNlDesc"

$enContent = [System.IO.File]::ReadAllText($enPath)
$ruContent = [System.IO.File]::ReadAllText($ruPath)

# STEP 2: pre-flight
Log "STEP 2: pre-flight checks"

$vmClearOld = '    public string ClearText => Loc("Settings.Integrations.Clear", "Clear");'
$g1 = [regex]::Matches($vmContent, [regex]::Escape($vmClearOld)).Count
Log "  gate1: VM ClearText prop anchor = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($vmContent, [regex]::Escape('PathPlaceholder')).Count
Log "  gate2: VM PathPlaceholder count = $g2 (must be 0)"; Assert "gate2" ($g2 -eq 0)

$vmRefreshOld = '        Raise(nameof(ClearText));' + $vmNl + '    }'
$g3 = [regex]::Matches($vmContent, [regex]::Escape($vmRefreshOld)).Count
Log "  gate3: VM RefreshLocalized anchor = $g3 (must be 1)"; Assert "gate3" ($g3 -eq 1)

$g4 = [regex]::Matches($xamlContent, [regex]::Escape($wmAnchor)).Count
Log "  gate4: XAML Watermark anchor = $g4 (must be 2)"; Assert "gate4" ($g4 -eq 2)

$g5 = [regex]::Matches($xamlContent, [regex]::Escape('PathPlaceholder')).Count
Log "  gate5: XAML PathPlaceholder count = $g5 (must be 0)"; Assert "gate5" ($g5 -eq 0)

function Get-StatusMissingCount {
    param([string]$content)
    $nl = "`r`n"; if (-not $content.Contains("`r`n") -and $content.Contains("`n")) { $nl = "`n" }
    $lines = $content -split ([regex]::Escape($nl))
    $n = 0
    foreach ($l in $lines) { if ($l -match '^\s*"StatusMissing"\s*:') { $n++ } }
    return $n
}

$g6 = Get-StatusMissingCount $enContent
Log "  gate6: en.json StatusMissing lines = $g6 (must be 1)"; Assert "gate6" ($g6 -eq 1)

$g7 = [regex]::Matches($enContent, [regex]::Escape('PathPlaceholder')).Count
Log "  gate7: en.json PathPlaceholder count = $g7 (must be 0)"; Assert "gate7" ($g7 -eq 0)

$g8 = Get-StatusMissingCount $ruContent
Log "  gate8: ru.json StatusMissing lines = $g8 (must be 1)"; Assert "gate8" ($g8 -eq 1)

$g9 = [regex]::Matches($ruContent, [regex]::Escape('PathPlaceholder')).Count
Log "  gate9: ru.json PathPlaceholder count = $g9 (must be 0)"; Assert "gate9" ($g9 -eq 0)

# STEP 3: VM property
Log "STEP 3: VM property"
$vmClearNew = $vmClearOld + $vmNl + '    public string PathPlaceholder => Loc("Settings.Integrations.PathPlaceholder", "Set path manually");'
Replace-Exact $vmPath $vmClearOld $vmClearNew 1

# STEP 4: VM RefreshLocalized
Log "STEP 4: VM RefreshLocalized"
$vmRefreshNew = '        Raise(nameof(ClearText));' + $vmNl + '        Raise(nameof(PathPlaceholder));' + $vmNl + '    }'
Replace-Exact $vmPath $vmRefreshOld $vmRefreshNew 1

# STEP 5: XAML Watermark (2 occurrences)
Log "STEP 5: XAML Watermark"
Replace-Exact $xamlPath $wmAnchor $wmNew 2

# STEP 6: en.json insert
Log "STEP 6: en.json insert PathPlaceholder"
function Insert-AfterStatusMissing {
    param([string]$path, [string]$placeholder)
    $bytes = [System.IO.File]::ReadAllBytes($path)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $content = [System.IO.File]::ReadAllText($path)
    $nl = "`r`n"
    if (-not $content.Contains("`r`n") -and $content.Contains("`n")) { $nl = "`n" }
    $lines = $content -split ([regex]::Escape($nl))
    $idx = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\s*"StatusMissing"\s*:') { $idx = $i; break }
    }
    if ($idx -lt 0) { throw "StatusMissing line not found in $path" }
    $indent = [regex]::Match($lines[$idx], '^\s*').Value
    $oldBlock = $lines[$idx] + $nl
    $newLine = $indent + '"PathPlaceholder":  "' + $placeholder + '",'
    $newBlock = $lines[$idx] + $nl + $newLine + $nl
    $cnt = [regex]::Matches($content, [regex]::Escape($oldBlock)).Count
    if ($cnt -ne 1) { throw "Insert anchor in $path: expected 1 occurrence, found $cnt" }
    $content = $content.Replace($oldBlock, $newBlock)
    $enc = New-Object System.Text.UTF8Encoding($hasBom)
    [System.IO.File]::WriteAllText($path, $content, $enc)
    Log ("  inserted PathPlaceholder in {0} (BOM={1})" -f (Split-Path -Leaf $path), $hasBom)
}

Insert-AfterStatusMissing $enPath $enText

# STEP 7: ru.json insert
Log "STEP 7: ru.json insert PathPlaceholder"
Insert-AfterStatusMissing $ruPath $ruText

# STEP 8: build gatekeeper
Log "STEP 8: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

# STEP 9: CHANGELOG
Log "STEP 9: prepend CHANGELOG"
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
            '## 0.8.27b-settings-placeholder - 2026-12-12',
            '',
            '- Settings (Iteration 2.2): empty path fields show localized placeholder',
            '  - en: "Set path manually"',
            '  - ru: localized (via \uXXXX escapes in patch)',
            '- IntegrationAppRowViewModel: added PathPlaceholder (localized), raised in RefreshLocalized',
            '- SettingsView.axaml: Watermark replaced in both DataTemplates',
            '- lang/en.json, lang/ru.json: added Settings.Integrations.PathPlaceholder',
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
# patch_0.8.27d-settings-redetect-clearall.ps1 - Iteration 2.4: Re-detect primary + Clear all overrides
$version = '0.8.27d-settings-redetect-clearall'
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

$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\SettingsViewModel.cs'
$xamlPath = Join-Path $projectRoot 'src\MiniCodex.App\Views\SettingsView.axaml'
$enPath = Join-Path $projectRoot 'lang\en.json'
$ruPath = Join-Path $projectRoot 'lang\ru.json'
$appCsproj = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

$enText = 'Clear all'
$ruText = Convert-UnicodeEscapes '\u041E\u0447\u0438\u0441\u0442\u0438\u0442\u044C \u0432\u0441\u0451'

Log "projectRoot = $projectRoot"
Log "vmPath      = $vmPath"
Log "xamlPath    = $xamlPath"
Log "enText      = $enText"
Log "ruText      = $ruText"

# STEP 1: backup
Log "STEP 1: backup"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
Copy-Item -LiteralPath $vmPath -Destination (Join-Path $backupDir 'SettingsViewModel.cs') -Force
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

$g1 = [regex]::Matches($vmContent, [regex]::Escape('    public ICommand DetectCommand { get; }')).Count
Log "  gate1: VM DetectCommand anchor = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($vmContent, [regex]::Escape('ClearAllCommand')).Count
Log "  gate2: VM ClearAllCommand count = $g2 (must be 0)"; Assert "gate2" ($g2 -eq 0)

$g3 = [regex]::Matches($vmContent, [regex]::Escape('ClearAllAsync')).Count
Log "  gate3: VM ClearAllAsync count = $g3 (must be 0)"; Assert "gate3" ($g3 -eq 0)

$g4 = [regex]::Matches($vmContent, [regex]::Escape('ClearAllButtonText')).Count
Log "  gate4: VM ClearAllButtonText count = $g4 (must be 0)"; Assert "gate4" ($g4 -eq 0)

$g5 = [regex]::Matches($vmContent, [regex]::Escape('    public event BrowseHandler? BrowseRequested;')).Count
Log "  gate5: VM BrowseRequested anchor = $g5 (must be 1)"; Assert "gate5" ($g5 -eq 1)

$g6 = [regex]::Matches($xamlContent, [regex]::Escape('<Button Content="{Binding DetectButtonText}" Command="{Binding DetectCommand}"/>')).Count
Log "  gate6: XAML Detect button anchor = $g6 (must be 1)"; Assert "gate6" ($g6 -eq 1)

$g7 = [regex]::Matches($xamlContent, [regex]::Escape('ClearAllButtonText')).Count
Log "  gate7: XAML ClearAllButtonText count = $g7 (must be 0)"; Assert "gate7" ($g7 -eq 0)

function Get-ClearKeyCount {
    param([string]$content)
    $nl = "`r`n"; if (-not $content.Contains("`r`n") -and $content.Contains("`n")) { $nl = "`n" }
    $lines = $content -split ([regex]::Escape($nl))
    $n = 0
    foreach ($l in $lines) { if ($l -match '^\s*"Clear"\s*:') { $n++ } }
    return $n
}

$g8 = Get-ClearKeyCount $enContent
Log "  gate8: en.json Clear key lines = $g8 (must be 1)"; Assert "gate8" ($g8 -eq 1)

$g9 = [regex]::Matches($enContent, [regex]::Escape('"ClearAll"')).Count
Log "  gate9: en.json ClearAll count = $g9 (must be 0)"; Assert "gate9" ($g9 -eq 0)

$g10 = Get-ClearKeyCount $ruContent
Log "  gate10: ru.json Clear key lines = $g10 (must be 1)"; Assert "gate10" ($g10 -eq 1)

$g11 = [regex]::Matches($ruContent, [regex]::Escape('"ClearAll"')).Count
Log "  gate11: ru.json ClearAll count = $g11 (must be 0)"; Assert "gate11" ($g11 -eq 0)

# STEP 3: VM - add ClearAllButtonText property
Log "STEP 3: VM ClearAllButtonText"
$vmColOld = '    public string ColumnStatusText => App.Loc?.Get("Settings.Integrations.ColumnStatus") ?? "Status";' + $vmNl + $vmNl + '    public ICommand DetectCommand { get; }'
$vmColNew = '    public string ColumnStatusText => App.Loc?.Get("Settings.Integrations.ColumnStatus") ?? "Status";' + $vmNl + '    public string ClearAllButtonText => App.Loc?.Get("Settings.Integrations.ClearAll") ?? "Clear all";' + $vmNl + $vmNl + '    public ICommand DetectCommand { get; }' + $vmNl + '    public ICommand ClearAllCommand { get; }'
Replace-Exact $vmPath $vmColOld $vmColNew 1

# STEP 4: VM constructor
Log "STEP 4: VM constructor"
$vmCtorOld = '        DetectCommand = new RelayCommand(async () => await ReloadAsync());' + $vmNl + '    }'
$vmCtorNew = '        DetectCommand = new RelayCommand(async () => await ReloadAsync());' + $vmNl + '        ClearAllCommand = new RelayCommand(async () => await ClearAllAsync());' + $vmNl + '    }'
Replace-Exact $vmPath $vmCtorOld $vmCtorNew 1

# STEP 5: VM ClearAllAsync method
Log "STEP 5: VM ClearAllAsync"
$vmClearOld = '    private async Task OnClearAsync(IntegrationAppRowViewModel row)' + $vmNl + '    {' + $vmNl + '        if (AppServices.IntegrationService == null) return;' + $vmNl + '        await AppServices.IntegrationService.SetPathAsync(row.App.Id, null);' + $vmNl + '        await ReloadAsync();' + $vmNl + '    }'
$methodLines = @(
    '    private async Task ClearAllAsync()',
    '    {',
    '        if (AppServices.IntegrationService == null) return;',
    '        foreach (var row in SlicerRows) await AppServices.IntegrationService.SetPathAsync(row.App.Id, null);',
    '        foreach (var row in EditorRows) await AppServices.IntegrationService.SetPathAsync(row.App.Id, null);',
    '        await ReloadAsync();',
    '    }'
)
$method = $methodLines -join $vmNl
$vmClearNew = $vmClearOld + $vmNl + $vmNl + $method
Replace-Exact $vmPath $vmClearOld $vmClearNew 1

# STEP 6: VM RefreshLocalized
Log "STEP 6: VM RefreshLocalized"
$vmRefOld = '        Raise(nameof(DetectButtonText));' + $vmNl + '        Raise(nameof(SlicersHeader));'
$vmRefNew = '        Raise(nameof(DetectButtonText));' + $vmNl + '        Raise(nameof(ClearAllButtonText));' + $vmNl + '        Raise(nameof(SlicersHeader));'
Replace-Exact $vmPath $vmRefOld $vmRefNew 1

# STEP 7: XAML buttons
Log "STEP 7: XAML buttons"
$xamlOld = '<Button Content="{Binding DetectButtonText}" Command="{Binding DetectCommand}"/>'
$xamlNew = '<Button Content="{Binding DetectButtonText}" Command="{Binding DetectCommand}" Classes="accent"/>' + $xamlNl + '                <Button Content="{Binding ClearAllButtonText}" Command="{Binding ClearAllCommand}"/>'
Replace-Exact $xamlPath $xamlOld $xamlNew 1

# STEP 8: en.json
Log "STEP 8: en.json insert ClearAll"
function Insert-AfterClear {
    param([string]$path, [string]$value)
    $bytes = [System.IO.File]::ReadAllBytes($path)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $content = [System.IO.File]::ReadAllText($path)
    $nl = "`r`n"
    if (-not $content.Contains("`r`n") -and $content.Contains("`n")) { $nl = "`n" }
    $lines = $content -split ([regex]::Escape($nl))
    $idx = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\s*"Clear"\s*:') { $idx = $i; break }
    }
    if ($idx -lt 0) { throw "Clear key line not found in ${path}" }
    $line = $lines[$idx]
    $indent = [regex]::Match($line, '^\s*').Value
    $stripped = $line.TrimEnd()
    if ($stripped.EndsWith(',')) { $stripped = $stripped.Substring(0, $stripped.Length - 1) }
    $clearLine = $stripped + ','
    $newLine = $indent + '"ClearAll":  "' + $value + '"'
    $oldBlock = $line + $nl
    $newBlock = $clearLine + $nl + $newLine + $nl
    $cnt = [regex]::Matches($content, [regex]::Escape($oldBlock)).Count
    if ($cnt -ne 1) { throw "Insert anchor in ${path}: expected 1 occurrence, found $cnt" }
    $content = $content.Replace($oldBlock, $newBlock)
    $enc = New-Object System.Text.UTF8Encoding($hasBom)
    [System.IO.File]::WriteAllText($path, $content, $enc)
    Log ("  inserted ClearAll in {0} (BOM={1})" -f (Split-Path -Leaf $path), $hasBom)
}

Insert-AfterClear $enPath $enText

# STEP 9: ru.json
Log "STEP 9: ru.json insert ClearAll"
Insert-AfterClear $ruPath $ruText

# STEP 10: build gatekeeper
Log "STEP 10: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

# STEP 11: CHANGELOG
Log "STEP 11: prepend CHANGELOG"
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
            '## 0.8.27d-settings-redetect-clearall - 2026-12-12',
            '',
            '- Settings (Iteration 2.4): Re-detect is now primary (accent), added Clear all',
            '  - Re-detect button: Classes="accent" (Fluent primary style)',
            '  - Clear all button: resets all integration path overrides (Slicers + Editors)',
            '- SettingsViewModel: added ClearAllCommand + ClearAllAsync + ClearAllButtonText',
            '- SettingsView.axaml: accent class on Re-detect, new Clear all button',
            '- lang/en.json, lang/ru.json: added Settings.Integrations.ClearAll',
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
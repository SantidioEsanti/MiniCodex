# patch_0.8.27c-settings-shortpath.ps1 - Iteration 2.3: filename only, full path in tooltip
$version = '0.8.27c-settings-shortpath'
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

$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\IntegrationAppRowViewModel.cs'
$xamlPath = Join-Path $projectRoot 'src\MiniCodex.App\Views\SettingsView.axaml'
$appCsproj = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log "projectRoot = $projectRoot"
Log "vmPath      = $vmPath"
Log "xamlPath    = $xamlPath"

# STEP 1: backup
Log "STEP 1: backup"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
Copy-Item -LiteralPath $vmPath -Destination (Join-Path $backupDir 'IntegrationAppRowViewModel.cs') -Force
Copy-Item -LiteralPath $xamlPath -Destination (Join-Path $backupDir 'SettingsView.axaml') -Force
Log "  backed up 2 files"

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

# STEP 2: pre-flight
Log "STEP 2: pre-flight checks"

$vmPHOld = '    public string PathPlaceholder => Loc("Settings.Integrations.PathPlaceholder", "Set path manually");'
$g1 = [regex]::Matches($vmContent, [regex]::Escape($vmPHOld)).Count
Log "  gate1: VM PathPlaceholder prop anchor = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($vmContent, [regex]::Escape('PathDisplayName')).Count
Log "  gate2: VM PathDisplayName count = $g2 (must be 0)"; Assert "gate2" ($g2 -eq 0)

$vmRefreshOld = '        Raise(nameof(PathPlaceholder));' + $vmNl + '    }'
$g3 = [regex]::Matches($vmContent, [regex]::Escape($vmRefreshOld)).Count
Log "  gate3: VM RefreshLocalized PathPlaceholder anchor = $g3 (must be 1)"; Assert "gate3" ($g3 -eq 1)

$xamlOld = '<TextBox Grid.Column="1" Text="{Binding CurrentPath}" IsReadOnly="True" Watermark="{Binding PathPlaceholder}" Margin="4,0"/>'
$g4 = [regex]::Matches($xamlContent, [regex]::Escape($xamlOld)).Count
Log "  gate4: XAML old TextBox count = $g4 (must be 2)"; Assert "gate4" ($g4 -eq 2)

$g5 = [regex]::Matches($xamlContent, [regex]::Escape('PathDisplayName')).Count
Log "  gate5: XAML PathDisplayName count = $g5 (must be 0)"; Assert "gate5" ($g5 -eq 0)

# STEP 3: VM property
Log "STEP 3: VM PathDisplayName property"
$vmPHNew = $vmPHOld + $vmNl +
    '    public string PathDisplayName' + $vmNl +
    '    {' + $vmNl +
    '        get' + $vmNl +
    '        {' + $vmNl +
    '            var p = App.Path;' + $vmNl +
    '            if (string.IsNullOrEmpty(p)) return string.Empty;' + $vmNl +
    '            var name = System.IO.Path.GetFileName(p);' + $vmNl +
    '            return string.IsNullOrEmpty(name) ? p : name;' + $vmNl +
    '        }' + $vmNl +
    '    }'
Replace-Exact $vmPath $vmPHOld $vmPHNew 1

# STEP 4: VM RefreshLocalized
Log "STEP 4: VM RefreshLocalized"
$vmRefreshNew = '        Raise(nameof(PathPlaceholder));' + $vmNl + '        Raise(nameof(PathDisplayName));' + $vmNl + '    }'
Replace-Exact $vmPath $vmRefreshOld $vmRefreshNew 1

# STEP 5: XAML (2 occurrences)
Log "STEP 5: XAML TextBox bindings"
$xamlNew = '<TextBox Grid.Column="1" Text="{Binding PathDisplayName}" IsReadOnly="True" Watermark="{Binding PathPlaceholder}" Margin="4,0" ToolTip.Tip="{Binding CurrentPath}"/>'
Replace-Exact $xamlPath $xamlOld $xamlNew 2

# STEP 6: build gatekeeper
Log "STEP 6: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

# STEP 7: CHANGELOG
Log "STEP 7: prepend CHANGELOG"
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
            '## 0.8.27c-settings-shortpath - 2026-12-12',
            '',
            '- Settings (Iteration 2.3): show executable filename only in Path column',
            '  - Full path available via tooltip (ToolTip.Tip)',
            '  - Empty path still shows localized placeholder (from 0.8.27b)',
            '- IntegrationAppRowViewModel: added PathDisplayName (Path.GetFileName, "" when empty)',
            '- SettingsView.axaml: TextBox Text bound to PathDisplayName, ToolTip.Tip to CurrentPath',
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
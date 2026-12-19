# patch_0.8.27a-settings-badges.ps1 - Iteration 2.1: colored status badges in Settings integrations
$version = '0.8.27a-settings-badges'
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

# detect line endings
$vmContent = [System.IO.File]::ReadAllText($vmPath)
$vmNl = "`r`n"
if (-not $vmContent.Contains("`r`n") -and $vmContent.Contains("`n")) { $vmNl = "`n" }
$vmNlDesc = 'CRLF'
if ($vmNl -eq "`n") { $vmNlDesc = 'LF' }

$xamlContent = [System.IO.File]::ReadAllText($xamlPath)
$xamlNl = "`r`n"
if (-not $xamlContent.Contains("`r`n") -and $xamlContent.Contains("`n")) { $xamlNl = "`n" }
$xamlNlDesc = 'CRLF'
if ($xamlNl -eq "`n") { $xamlNlDesc = 'LF' }

Log "  vmNl=$vmNlDesc"
Log "  xamlNl=$xamlNlDesc"

# STEP 2: pre-flight checks (convergent-set, R31)
Log "STEP 2: pre-flight checks"

$usingOld = 'using System.Windows.Input;' + $vmNl + 'using MiniCodex.Core.Models;'
$usingCnt = [regex]::Matches($vmContent, [regex]::Escape($usingOld)).Count
Log "  gate1: VM using anchor count = $usingCnt (must be 1)"
Assert "gate1" ($usingCnt -eq 1)

$brushCnt = [regex]::Matches($vmContent, [regex]::Escape('StatusBrush')).Count
Log "  gate2: VM StatusBrush count = $brushCnt (must be 0)"
Assert "gate2" ($brushCnt -eq 0)

$mediaCnt = [regex]::Matches($vmContent, [regex]::Escape('using Avalonia.Media;')).Count
Log "  gate3: VM using Avalonia.Media count = $mediaCnt (must be 0)"
Assert "gate3" ($mediaCnt -eq 0)

$vmStatusOld = '    public string StatusText' + $vmNl + '    {'
$vmStatusCnt = [regex]::Matches($vmContent, [regex]::Escape($vmStatusOld)).Count
Log "  gate4: VM StatusText anchor count = $vmStatusCnt (must be 1)"
Assert "gate4" ($vmStatusCnt -eq 1)

$xamlOld = '<TextBlock Grid.Column="2" Text="{Binding StatusText}" VerticalAlignment="Center" FontSize="11"/>'
$xamlOldCnt = [regex]::Matches($xamlContent, [regex]::Escape($xamlOld)).Count
Log "  gate5: XAML old TextBlock count = $xamlOldCnt (must be 2)"
Assert "gate5" ($xamlOldCnt -eq 2)

$xamlBrushCnt = [regex]::Matches($xamlContent, [regex]::Escape('StatusBrush')).Count
Log "  gate6: XAML StatusBrush count = $xamlBrushCnt (must be 0)"
Assert "gate6" ($xamlBrushCnt -eq 0)

# STEP 3: apply VM changes
Log "STEP 3: apply VM changes"

$usingNew = 'using System.Windows.Input;' + $vmNl + 'using Avalonia.Media;' + $vmNl + 'using MiniCodex.Core.Models;'
Replace-Exact $vmPath $usingOld $usingNew 1

$vmBlockLines = @(
    '    private static readonly IBrush BrushAuto = new SolidColorBrush(Color.Parse("#30A46C"));',
    '    private static readonly IBrush BrushManual = new SolidColorBrush(Color.Parse("#5B5BD6"));',
    '    private static readonly IBrush BrushMissing = new SolidColorBrush(Color.Parse("#E5484D"));',
    '',
    '    public IBrush StatusBrush',
    '    {',
    '        get',
    '        {',
    '            if (App.IsUserOverride) return BrushManual;',
    '            if (App.IsDetected) return BrushAuto;',
    '            return BrushMissing;',
    '        }',
    '    }',
    '',
    '    public string StatusText',
    '    {'
)
$vmBlock = $vmBlockLines -join $vmNl
Replace-Exact $vmPath $vmStatusOld $vmBlock 1

# STEP 4: apply XAML changes
Log "STEP 4: apply XAML changes"
$newXamlLines = @(
    '<Border Grid.Column="2" Background="{Binding StatusBrush}" CornerRadius="4" Padding="6,2" VerticalAlignment="Center" HorizontalAlignment="Left">',
    '                                <TextBlock Text="{Binding StatusText}" FontSize="11" Foreground="White"/>',
    '                            </Border>'
)
$newXaml = $newXamlLines -join $xamlNl
Replace-Exact $xamlPath $xamlOld $newXaml 2

# STEP 5: build gatekeeper (R22, R33)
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
            '## 0.8.27a-settings-badges - 2026-12-12',
            '',
            '- Settings (Iteration 2.1): colored status badges for integrations',
            '  - Not found: red (#E5484D)',
            '  - Auto: green (#30A46C)',
            '  - Manual: indigo (#5B5BD6)',
            '- IntegrationAppRowViewModel: added StatusBrush (IBrush)',
            '- SettingsView.axaml: TextBlock status replaced by Border badge',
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
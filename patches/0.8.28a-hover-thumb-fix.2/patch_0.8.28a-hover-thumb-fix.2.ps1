# patch_0.8.28a-hover-thumb-fix.2.ps1 - full rewrite of CardAssetThumbnail.cs (R17: change approach)
$version = '0.8.28a-hover-thumb-fix.2'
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

# STEP 2: read state, detect BOM + nl
Log "STEP 2: read state"
$bytes = [System.IO.File]::ReadAllBytes($thumbPath)
$hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
Log "  BOM=$hasBom"

$current = [System.IO.File]::ReadAllText($thumbPath)
$nl = "`r`n"
if (-not $current.Contains("`r`n") -and $current.Contains("`n")) { $nl = "`n" }
$nlDesc = 'CRLF'; if ($nl -eq "`n") { $nlDesc = 'LF' }
Log "  nl=$nlDesc"

# Diagnostic: show chars around 'catch { }' for the log
$idx = $current.IndexOf('catch { }')
if ($idx -ge 0) {
    $from = [Math]::Max(0, $idx - 40)
    $to = [Math]::Min($current.Length - 1, $idx + 20)
    $snippet = $current.Substring($from, $to - $from + 1) -replace "`r", '\r' -replace "`n", '\n'
    Log "  snippet around catch: [$snippet]"
}

# STEP 3: pre-flight (convergent-set)
Log "STEP 3: pre-flight checks"

$g1 = [regex]::Matches($current, [regex]::Escape('using System.ComponentModel;')).Count
Log "  gate1: 'using System.ComponentModel;' count = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($current, [regex]::Escape('catch { }')).Count
Log "  gate2: 'catch { }' count = $g2 (must be 1)"; Assert "gate2" ($g2 -eq 1)

$g3 = [regex]::Matches($current, [regex]::Escape('Dispatcher.UIThread.InvokeAsync')).Count
Log "  gate3: 'Dispatcher.UIThread.InvokeAsync' count = $g3 (must be 0)"; Assert "gate3" ($g3 -eq 0)

$g4 = [regex]::Matches($current, [regex]::Escape('[CardAssetThumbnail] LoadThumbnailAsync failed')).Count
Log "  gate4: log-anchor count = $g4 (must be 0)"; Assert "gate4" ($g4 -eq 0)

$g5 = [regex]::Matches($current, [regex]::Escape('Bitmap.DecodeToWidth(stream, 128)')).Count
Log "  gate5: 'DecodeToWidth(stream, 128)' count = $g5 (must be 1)"; Assert "gate5" ($g5 -eq 1)

# STEP 4: full rewrite
Log "STEP 4: full rewrite CardAssetThumbnail.cs"

$newLines = @(
    'using System.ComponentModel;',
    'using System.Runtime.CompilerServices;',
    'using System.Windows.Input;',
    'using Avalonia.Media.Imaging;',
    'using MiniCodex.Core.Models;',
    '',
    'namespace MiniCodex.App.ViewModels;',
    '',
    'public class CardAssetThumbnail : INotifyPropertyChanged',
    '{',
    '    public event PropertyChangedEventHandler? PropertyChanged;',
    '    private void Raise([CallerMemberName] string? name = null) => PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));',
    '',
    '    public Asset Asset { get; }',
    '    public ICommand OpenCommand { get; }',
    '    private Bitmap? _thumbnail;',
    '    public Bitmap? Thumbnail { get => _thumbnail; private set { _thumbnail = value; Raise(); } }',
    '',
    '    public CardAssetThumbnail(Asset asset, Action<Asset> onOpen)',
    '    {',
    '        Asset = asset;',
    '        OpenCommand = new RelayCommand(() => onOpen(Asset));',
    '        _ = LoadThumbnailAsync();',
    '    }',
    '',
    '    private async Task LoadThumbnailAsync()',
    '    {',
    '        if (!System.IO.File.Exists(Asset.AbsolutePath)) return;',
    '        try',
    '        {',
    '            var bmp = await Task.Run(() =>',
    '            {',
    '                using var stream = System.IO.File.OpenRead(Asset.AbsolutePath);',
    '                return Bitmap.DecodeToWidth(stream, 128);',
    '            });',
    '            if (bmp != null)',
    '            {',
    '                await Avalonia.Threading.Dispatcher.UIThread.InvokeAsync(() => Thumbnail = bmp);',
    '            }',
    '        }',
    '        catch (Exception ex)',
    '        {',
    '            MiniCodex.Core.Logging.Log.Exception("[CardAssetThumbnail] LoadThumbnailAsync failed", ex);',
    '        }',
    '    }',
    '}',
    ''
)
$newContent = ($newLines -join $nl)
$enc = New-Object System.Text.UTF8Encoding($hasBom)
[System.IO.File]::WriteAllText($thumbPath, $newContent, $enc)
Log ("  wrote {0} bytes (BOM={1})" -f ([System.IO.File]::ReadAllBytes($thumbPath).Length), $hasBom)

# Post-write sanity
$post = [System.IO.File]::ReadAllText($thumbPath)
Log ("  post: Dispatcher.UIThread.InvokeAsync count = {0} (must be 1)" -f ([regex]::Matches($post, [regex]::Escape('Dispatcher.UIThread.InvokeAsync')).Count))
Log ("  post: catch (Exception ex) count = {0} (must be 1)" -f ([regex]::Matches($post, [regex]::Escape('catch (Exception ex)')).Count))
Log ("  post: 'catch { }' count = {0} (must be 0)" -f ([regex]::Matches($post, [regex]::Escape('catch { }')).Count))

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
            '## 0.8.28a-hover-thumb-fix.2 - 2026-12-12',
            '',
            '- Fix: hover thumbnails rendered empty (Bitmap created off UI thread)',
            '  - CardAssetThumbnail.LoadThumbnailAsync: wrap Thumbnail= in Dispatcher.UIThread.InvokeAsync',
            '  - catch{ } replaced with Log.Exception',
            '- .2: full-file rewrite (R17) - Replace-Exact anchor mismatch (indent 8 vs 4)',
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
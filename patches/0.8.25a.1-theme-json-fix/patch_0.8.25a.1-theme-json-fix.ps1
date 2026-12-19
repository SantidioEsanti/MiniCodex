# patch_0.8.25a.1-theme-json-fix.ps1 - Extract theme colors to external JSON file (fixed anchors)
$version     = '0.8.25a.1-theme-json-fix'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir    = Join-Path $projectRoot ('patches\' + $version)
$backupDir   = Join-Path $patchDir 'backup'
$logPath     = Join-Path $patchDir ('patch_' + $version + '.log')

$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $projectRoot

Write-Host "=== MiniCodex patch $version STARTING ==="

if (-not (Test-Path -LiteralPath $patchDir))  { New-Item -ItemType Directory -Path $patchDir  | Out-Null }
if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Path $backupDir | Out-Null }

function Write-LogLine {
    param([string]$Text)
    $stamp = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    $line  = "[$stamp] $Text"
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}
function Assert-True {
    param([string]$Label, [bool]$Condition)
    if (-not $Condition) { Write-LogLine ("ASSERT FAILED: " + $Label); throw $Label }
}
function Get-Nl {
    param([string]$Content)
    if ($Content.Contains("`r`n")) { return "`r`n" }
    return "`n"
}
function Replace-Block {
    param([string]$Content, [string]$OldLines, [string]$NewLines, [string]$Label)
    $nl  = Get-Nl $Content
    $old = $OldLines.Replace("`r`n", "`n").Replace("`n", $nl)
    $new = $NewLines.Replace("`r`n", "`n").Replace("`n", $nl)
    $cnt = [regex]::Matches($Content, [regex]::Escape($old)).Count
    Assert-True ("{0} anchor count = {1} (must be 1)" -f $Label, $cnt) ($cnt -eq 1)
    return $Content.Replace($old, $new)
}
function Read-TextFile { param([string]$Path) return [System.IO.File]::ReadAllText($Path) }
function Write-TextFile {
    param([string]$Path, [string]$Content)
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $Content, $utf8)
}

# STEP 1: pre-flight
Write-LogLine 'STEP 1: pre-flight'
$tsPath  = Join-Path $projectRoot 'src\MiniCodex.App\Services\ThemeService.cs'
$appPath = Join-Path $projectRoot 'src\MiniCodex.App\App.axaml.cs'
$chgPath = Join-Path $projectRoot 'CHANGELOG.md'
Assert-True 'ThemeService.cs exists' (Test-Path -LiteralPath $tsPath)
Assert-True 'App.axaml.cs exists'    (Test-Path -LiteralPath $appPath)
Assert-True 'CHANGELOG.md exists'    (Test-Path -LiteralPath $chgPath)

$ts  = Read-TextFile $tsPath
$app = Read-TextFile $appPath

Assert-True 'ThemeService base class present' ($ts.Contains('public class ThemeService'))
Assert-True 'App theme init present'          ($app.Contains('Theme = new ThemeService(this);'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $tsPath  -Destination (Join-Path $backupDir 'ThemeService.cs.bak') -Force
Copy-Item -LiteralPath $appPath -Destination (Join-Path $backupDir 'App.axaml.cs.bak')    -Force
Copy-Item -LiteralPath $chgPath -Destination (Join-Path $backupDir 'CHANGELOG.md.bak')    -Force
Write-LogLine '  backed up'

# STEP 3: ThemeService.cs -- full rewrite
Write-LogLine 'STEP 3: ThemeService.cs -- rewrite with JSON loader'
$tsOld = @'
using Avalonia;
using Avalonia.Styling;

namespace MiniCodex.App.Services;

public class ThemeService
{
    private readonly Application _app;

    public ThemeService(Application app) => _app = app;

    public void Apply(string theme)
    {
        _app.RequestedThemeVariant = theme?.ToLowerInvariant() switch
        {
            "light" => ThemeVariant.Light,
            "dark" => ThemeVariant.Dark,
            _ => ThemeVariant.Default,
        };
    }
}
'@
$tsNew = @'
using System;
using System.IO;
using System.Text.Json;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Media;
using Avalonia.Styling;
using MiniCodex.Core.Logging;

namespace MiniCodex.App.Services;

public class ThemeService
{
    private readonly Application _app;

    public ThemeService(Application app) => _app = app;

    public void Apply(string theme)
    {
        _app.RequestedThemeVariant = theme?.ToLowerInvariant() switch
        {
            "light" => ThemeVariant.Light,
            "dark" => ThemeVariant.Dark,
            _ => ThemeVariant.Default,
        };
    }

    public void EnsureDefaultThemeFile(string dataDir)
    {
        var path = Path.Combine(dataDir, "theme.json");
        if (File.Exists(path)) return;
        try
        {
            var json = @"{
  ""Light"": { ""CardImageBgTop"": ""#9C8268"", ""CardImageBgBottom"": ""#241F19"" },
  ""Dark"": { ""CardImageBgTop"": ""#34435C"", ""CardImageBgBottom"": ""#07090D"" }
}";
            File.WriteAllText(path, json);
            Log.Info("[ThemeService] Created default theme.json");
        }
        catch (Exception ex)
        {
            Log.Exception("[ThemeService] Failed to create theme.json", ex);
        }
    }

    public void LoadCustomColors(string dataDir)
    {
        var path = Path.Combine(dataDir, "theme.json");
        if (!File.Exists(path)) return;
        try
        {
            var json = File.ReadAllText(path);
            using var doc = JsonDocument.Parse(json);
            foreach (var themeProp in doc.RootElement.EnumerateObject())
            {
                var variant = themeProp.Name == "Light" ? ThemeVariant.Light : ThemeVariant.Dark;
                if (_app.Resources.ThemeDictionaries.TryGetValue(variant, out var dict) && dict is ResourceDictionary rd)
                {
                    foreach (var colorProp in themeProp.Value.EnumerateObject())
                    {
                        if (colorProp.Value.ValueKind == JsonValueKind.String && colorProp.Value.GetString() is string hex)
                        {
                            rd["Color." + colorProp.Name] = Color.Parse(hex);
                        }
                    }
                }
            }
            Log.Info("[ThemeService] Custom colors loaded from theme.json");
        }
        catch (Exception ex)
        {
            Log.Exception("[ThemeService] Failed to load theme.json", ex);
        }
    }
}
'@
$ts2 = Replace-Block -Content $ts -OldLines $tsOld -NewLines $tsNew -Label 'ThemeService.rewrite'
Write-TextFile $tsPath $ts2
Write-LogLine '  ThemeService.cs written'

# STEP 4: App.axaml.cs -- call loader
Write-LogLine 'STEP 4: App.axaml.cs -- call loader'
$appOld = @'
            Theme = new ThemeService(this);

            desktop.MainWindow = new MainWindow();
'@
$appNew = @'
            Theme = new ThemeService(this);
            Theme.EnsureDefaultThemeFile(Paths.DataDir);
            Theme.LoadCustomColors(Paths.DataDir);

            desktop.MainWindow = new MainWindow();
'@
$app2 = Replace-Block -Content $app -OldLines $appOld -NewLines $appNew -Label 'App.theme-init'
Write-TextFile $appPath $app2
Write-LogLine '  App.axaml.cs written'

# STEP 5: build
Write-LogLine 'STEP 5: build'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
Write-LogLine '  build OK'

# STEP 6: CHANGELOG
Write-LogLine 'STEP 6: CHANGELOG'
$today = (Get-Date).ToString('yyyy-MM-dd')
$chgEntry = @'


## 0.8.25a.1-theme-json-fix - __DATE__

### Added
- ThemeService: EnsureDefaultThemeFile creates data/theme.json on first run. LoadCustomColors reads it and overrides Avalonia ThemeDictionaries at startup.
- Fixed anchors from failed 0.8.25a attempt (using exact ThemeService.cs / App.axaml.cs shapes).

### Usage
- Edit data/theme.json (4 hex colors) and restart app to apply custom gradient without rebuilding.

<!-- patch 0.8.25a.1-theme-json-fix applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

Write-LogLine 'STEP 7: summary'
Write-LogLine '  files changed: ThemeService.cs, App.axaml.cs, CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="
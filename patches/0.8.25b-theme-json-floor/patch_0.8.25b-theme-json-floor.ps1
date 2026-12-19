# patch_0.8.25b-theme-json-floor.ps1 - Move floor gradient (colors + offsets) to theme.json
$version     = '0.8.25b-theme-json-floor'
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
$themePath = Join-Path $projectRoot 'src\MiniCodex.App\Theme.axaml'
$tilePath  = Join-Path $projectRoot 'src\MiniCodex.App\Views\ModelCardTile.axaml'
$tsPath    = Join-Path $projectRoot 'src\MiniCodex.App\Services\ThemeService.cs'
$chgPath   = Join-Path $projectRoot 'CHANGELOG.md'
Assert-True 'Theme.axaml exists'          (Test-Path -LiteralPath $themePath)
Assert-True 'ModelCardTile.axaml exists'  (Test-Path -LiteralPath $tilePath)
Assert-True 'ThemeService.cs exists'      (Test-Path -LiteralPath $tsPath)
Assert-True 'CHANGELOG.md exists'         (Test-Path -LiteralPath $chgPath)

$theme = Read-TextFile $themePath
$tile  = Read-TextFile $tilePath
$ts    = Read-TextFile $tsPath

Assert-True 'Light bg bottom present'  ($theme.Contains('<Color x:Key="Color.CardImageBgBottom">#241F19</Color>'))
Assert-True 'Dark bg bottom present'   ($theme.Contains('<Color x:Key="Color.CardImageBgBottom">#07090D</Color>'))
Assert-True 'FloorStop not yet added'  (-not $theme.Contains('Color.FloorStop1'))
Assert-True 'Tile inline floor brush present' ($tile.Contains('<GradientStop Color="#66000000" Offset="0.45" />'))
Assert-True 'Tile DynamicResource not yet used' (-not $tile.Contains('{DynamicResource Color.FloorStop1}'))
Assert-True 'EnsureDefaultThemeFile present' ($ts.Contains('public void EnsureDefaultThemeFile'))
Assert-True 'LoadCustomColors present'       ($ts.Contains('public void LoadCustomColors'))
Assert-True 'Only string handler present'    ($ts.Contains('if (colorProp.Value.ValueKind == JsonValueKind.String'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $themePath -Destination (Join-Path $backupDir 'Theme.axaml.bak')        -Force
Copy-Item -LiteralPath $tilePath  -Destination (Join-Path $backupDir 'ModelCardTile.axaml.bak') -Force
Copy-Item -LiteralPath $tsPath    -Destination (Join-Path $backupDir 'ThemeService.cs.bak')     -Force
Copy-Item -LiteralPath $chgPath   -Destination (Join-Path $backupDir 'CHANGELOG.md.bak')        -Force
Write-LogLine '  backed up 4 files'

# STEP 3: Theme.axaml -- Light block (insert 10 entries)
Write-LogLine 'STEP 3: Theme.axaml -- Light floor resources'
$lightOld = @'
            <Color x:Key="Color.CardImageBgTop">#9C8268</Color>
            <Color x:Key="Color.CardImageBgBottom">#241F19</Color>
'@
$lightNew = @'
            <Color x:Key="Color.CardImageBgTop">#9C8268</Color>
            <Color x:Key="Color.CardImageBgBottom">#241F19</Color>
            <Color x:Key="Color.FloorStop1">#00000000</Color>
            <Color x:Key="Color.FloorStop2">#00000000</Color>
            <Color x:Key="Color.FloorStop3">#66000000</Color>
            <Color x:Key="Color.FloorStop4">#22000000</Color>
            <Color x:Key="Color.FloorStop5">#00000000</Color>
            <x:Double x:Key="Floor.Offset1">0.00</x:Double>
            <x:Double x:Key="Floor.Offset2">0.20</x:Double>
            <x:Double x:Key="Floor.Offset3">0.45</x:Double>
            <x:Double x:Key="Floor.Offset4">0.85</x:Double>
            <x:Double x:Key="Floor.Offset5">1.00</x:Double>
'@
$theme2 = Replace-Block -Content $theme -OldLines $lightOld -NewLines $lightNew -Label 'Theme.Light.floor'
Write-LogLine '  light block updated'

# STEP 4: Theme.axaml -- Dark block (insert 10 entries)
Write-LogLine 'STEP 4: Theme.axaml -- Dark floor resources'
$darkOld = @'
            <Color x:Key="Color.CardImageBgTop">#34435C</Color>
            <Color x:Key="Color.CardImageBgBottom">#07090D</Color>
'@
$darkNew = @'
            <Color x:Key="Color.CardImageBgTop">#34435C</Color>
            <Color x:Key="Color.CardImageBgBottom">#07090D</Color>
            <Color x:Key="Color.FloorStop1">#00000000</Color>
            <Color x:Key="Color.FloorStop2">#00000000</Color>
            <Color x:Key="Color.FloorStop3">#66000000</Color>
            <Color x:Key="Color.FloorStop4">#22000000</Color>
            <Color x:Key="Color.FloorStop5">#00000000</Color>
            <x:Double x:Key="Floor.Offset1">0.00</x:Double>
            <x:Double x:Key="Floor.Offset2">0.20</x:Double>
            <x:Double x:Key="Floor.Offset3">0.45</x:Double>
            <x:Double x:Key="Floor.Offset4">0.85</x:Double>
            <x:Double x:Key="Floor.Offset5">1.00</x:Double>
'@
$theme2 = Replace-Block -Content $theme2 -OldLines $darkOld -NewLines $darkNew -Label 'Theme.Dark.floor'
Write-TextFile $themePath $theme2
Write-LogLine '  Theme.axaml written'

# STEP 5: ModelCardTile.axaml -- use DynamicResource for floor stops
Write-LogLine 'STEP 5: ModelCardTile.axaml -- dynamic floor brush'
$tileOld = @'
                            <!-- Cyclorama floor: dark horizon behind model, fading to transparent at bottom -->
                            <Border IsHitTestVisible="False" VerticalAlignment="Stretch">
                                <Border.Background>
                                    <LinearGradientBrush StartPoint="0%,0%" EndPoint="0%,100%">
                                        <GradientStop Color="#00000000" Offset="0.00" />
                                        <GradientStop Color="#00000000" Offset="0.20" />
                                        <GradientStop Color="#66000000" Offset="0.45" />
                                        <GradientStop Color="#22000000" Offset="0.85" />
                                        <GradientStop Color="#00000000" Offset="1.00" />
                                    </LinearGradientBrush>
                                </Border.Background>
                            </Border>
'@
$tileNew = @'
                            <!-- Cyclorama floor: colors and offsets driven by theme.json -->
                            <Border IsHitTestVisible="False" VerticalAlignment="Stretch">
                                <Border.Background>
                                    <LinearGradientBrush StartPoint="0%,0%" EndPoint="0%,100%">
                                        <GradientStop Color="{DynamicResource Color.FloorStop1}" Offset="{DynamicResource Floor.Offset1}" />
                                        <GradientStop Color="{DynamicResource Color.FloorStop2}" Offset="{DynamicResource Floor.Offset2}" />
                                        <GradientStop Color="{DynamicResource Color.FloorStop3}" Offset="{DynamicResource Floor.Offset3}" />
                                        <GradientStop Color="{DynamicResource Color.FloorStop4}" Offset="{DynamicResource Floor.Offset4}" />
                                        <GradientStop Color="{DynamicResource Color.FloorStop5}" Offset="{DynamicResource Floor.Offset5}" />
                                    </LinearGradientBrush>
                                </Border.Background>
                            </Border>
'@
$tile2 = Replace-Block -Content $tile -OldLines $tileOld -NewLines $tileNew -Label 'Tile.floor'
Write-TextFile $tilePath $tile2
Write-LogLine '  ModelCardTile.axaml written'

# STEP 6: ThemeService.cs -- replace EnsureDefaultThemeFile (with merge upgrade)
Write-LogLine 'STEP 6: ThemeService.cs -- EnsureDefaultThemeFile (merge)'
$ensureOld = @'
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
'@
$ensureNew = @'
    public void EnsureDefaultThemeFile(string dataDir)
    {
        var path = Path.Combine(dataDir, "theme.json");
        var defaultJson = @"{
  ""Light"": {
    ""CardImageBgTop"": ""#9C8268"",
    ""CardImageBgBottom"": ""#241F19"",
    ""FloorStop1"": ""#00000000"", ""FloorOffset1"": 0.00,
    ""FloorStop2"": ""#00000000"", ""FloorOffset2"": 0.20,
    ""FloorStop3"": ""#66000000"", ""FloorOffset3"": 0.45,
    ""FloorStop4"": ""#22000000"", ""FloorOffset4"": 0.85,
    ""FloorStop5"": ""#00000000"", ""FloorOffset5"": 1.00
  },
  ""Dark"": {
    ""CardImageBgTop"": ""#34435C"",
    ""CardImageBgBottom"": ""#07090D"",
    ""FloorStop1"": ""#00000000"", ""FloorOffset1"": 0.00,
    ""FloorStop2"": ""#00000000"", ""FloorOffset2"": 0.20,
    ""FloorStop3"": ""#66000000"", ""FloorOffset3"": 0.45,
    ""FloorStop4"": ""#22000000"", ""FloorOffset4"": 0.85,
    ""FloorStop5"": ""#00000000"", ""FloorOffset5"": 1.00
  }
}";
        try
        {
            if (!File.Exists(path))
            {
                File.WriteAllText(path, defaultJson);
                Log.Info("[ThemeService] Created default theme.json");
                return;
            }
            var existingText = File.ReadAllText(path);
            using var existingDoc = JsonDocument.Parse(existingText);
            using var defaultDoc = JsonDocument.Parse(defaultJson);
            var merged = new System.Collections.Generic.Dictionary<string, System.Collections.Generic.Dictionary<string, JsonElement>>();
            foreach (var theme in defaultDoc.RootElement.EnumerateObject())
            {
                var dict = new System.Collections.Generic.Dictionary<string, JsonElement>();
                foreach (var p in theme.Value.EnumerateObject()) dict[p.Name] = p.Value.Clone();
                merged[theme.Name] = dict;
            }
            foreach (var theme in existingDoc.RootElement.EnumerateObject())
            {
                if (!merged.TryGetValue(theme.Name, out var dict))
                {
                    dict = new System.Collections.Generic.Dictionary<string, JsonElement>();
                    merged[theme.Name] = dict;
                }
                foreach (var p in theme.Value.EnumerateObject()) dict[p.Name] = p.Value.Clone();
            }
            var sb = new System.Text.StringBuilder();
            sb.AppendLine("{");
            var themeList = new System.Collections.Generic.List<System.Collections.Generic.KeyValuePair<string, System.Collections.Generic.Dictionary<string, JsonElement>>>(merged);
            for (int ti = 0; ti < themeList.Count; ti++)
            {
                var themeKv = themeList[ti];
                sb.Append("  \"").Append(themeKv.Key).AppendLine("\": {");
                var kvList = new System.Collections.Generic.List<System.Collections.Generic.KeyValuePair<string, JsonElement>>(themeKv.Value);
                for (int i = 0; i < kvList.Count; i++)
                {
                    var kv = kvList[i];
                    sb.Append("    \"").Append(kv.Key).Append("\": ").Append(kv.Value.GetRawText());
                    if (i < kvList.Count - 1) sb.Append(',');
                    sb.AppendLine();
                }
                sb.Append("  }");
                if (ti < themeList.Count - 1) sb.Append(',');
                sb.AppendLine();
            }
            sb.AppendLine("}");
            var mergedText = sb.ToString();
            if (mergedText != existingText)
            {
                File.WriteAllText(path, mergedText);
                Log.Info("[ThemeService] Merged theme.json with defaults (added new keys)");
            }
        }
        catch (Exception ex)
        {
            Log.Exception("[ThemeService] Failed to ensure theme.json", ex);
        }
    }
'@
$ts2 = Replace-Block -Content $ts -OldLines $ensureOld -NewLines $ensureNew -Label 'ThemeService.EnsureDefaultThemeFile'
Write-LogLine '  EnsureDefaultThemeFile updated'

# STEP 7: ThemeService.cs -- replace LoadCustomColors (handle numbers)
Write-LogLine 'STEP 7: ThemeService.cs -- LoadCustomColors (handle numbers)'
$loadOld = @'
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
'@
$loadNew = @'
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
                    foreach (var prop in themeProp.Value.EnumerateObject())
                    {
                        if (prop.Value.ValueKind == JsonValueKind.String && prop.Value.GetString() is string hex)
                        {
                            rd["Color." + prop.Name] = Color.Parse(hex);
                        }
                        else if (prop.Value.ValueKind == JsonValueKind.Number)
                        {
                            var key = prop.Name;
                            if (key.StartsWith("FloorOffset"))
                            {
                                key = "Floor.Offset" + key.Substring("FloorOffset".Length);
                            }
                            rd[key] = prop.Value.GetDouble();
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
'@
$ts2 = Replace-Block -Content $ts2 -OldLines $loadOld -NewLines $loadNew -Label 'ThemeService.LoadCustomColors'
Write-TextFile $tsPath $ts2
Write-LogLine '  ThemeService.cs written'

# STEP 8: build
Write-LogLine 'STEP 8: build'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
Write-LogLine '  build OK'

# STEP 9: CHANGELOG
Write-LogLine 'STEP 9: CHANGELOG'
$today = (Get-Date).ToString('yyyy-MM-dd')
$chgEntry = @'


## 0.8.25b-theme-json-floor - __DATE__

### Added
- Floor gradient (Layer B cyclorama) is now fully driven by theme.json. 5 color stops x 5 offsets per theme.
- Theme.axaml: Color.FloorStop1..5 + Floor.Offset1..5 resources added to Light and Dark ThemeDictionaries.
- ModelCardTile.axaml: cyclorama floor Border now uses DynamicResource for all 5 stops (colors + offsets).
- ThemeService: EnsureDefaultThemeFile now merges missing keys into existing theme.json (old file auto-upgraded, custom values preserved).
- ThemeService.LoadCustomColors now handles numeric JSON values, mapping FloorOffsetN -> Floor.OffsetN resource.

### How to tune (no rebuild needed)
- FloorOffset3 (default 0.45): position of darkest point (horizon). 0.30 = higher, 0.60 = lower.
- Color.FloorStop3 (default #66000000): color+alpha at horizon. #AA000000 = stronger shadow, #33000000 = subtler.
- FloorOffset2 (0.20): where shadow starts fading in. FloorOffset4 (0.85): where shadow fades out.
- CardImageBgTop/Bottom: base background gradient.

### Example: darker floor with lower horizon
  "FloorOffset3": 0.60, "FloorStop3": "#AA000000"

### Example: no shadow floor
  "FloorStop3": "#00000000" (or set all stops to #00000000)

<!-- patch 0.8.25b-theme-json-floor applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

Write-LogLine 'STEP 10: summary'
Write-LogLine '  files changed: Theme.axaml, ModelCardTile.axaml, ThemeService.cs, CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="
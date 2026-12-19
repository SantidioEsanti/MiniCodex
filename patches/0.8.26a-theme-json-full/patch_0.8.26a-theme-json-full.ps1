# patch_0.8.26a-theme-json-full.ps1 - Full colors + shadow toggle in theme.json
$version     = '0.8.26a-theme-json-full'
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
$chgPath = Join-Path $projectRoot 'CHANGELOG.md'
Assert-True 'ThemeService.cs exists' (Test-Path -LiteralPath $tsPath)
$ts = Read-TextFile $tsPath

Assert-True 'EnsureDefaultThemeFile present' ($ts.Contains('public void EnsureDefaultThemeFile'))
Assert-True 'LoadCustomColors present'       ($ts.Contains('public void LoadCustomColors'))
Assert-True 'Full JSON not yet present'      (-not $ts.Contains('"SurfaceElevated"'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $tsPath  -Destination (Join-Path $backupDir 'ThemeService.cs.bak') -Force
Copy-Item -LiteralPath $chgPath -Destination (Join-Path $backupDir 'CHANGELOG.md.bak')    -Force
Write-LogLine '  backed up'

# STEP 3: ThemeService.cs -- replace EnsureDefaultThemeFile
Write-LogLine 'STEP 3: ThemeService.cs -- EnsureDefaultThemeFile'
$ensureOld = @'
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

$ensureNew = @'
    public void EnsureDefaultThemeFile(string dataDir)
    {
        var path = Path.Combine(dataDir, "theme.json");
        var defaultJson = @"{
  ""Light"": {
    ""Background"": ""#FFFFFF"", ""Surface"": ""#FFFFFF"", ""SurfaceElevated"": ""#FFFFFF"", ""SurfaceMuted"": ""#F5F5F5"",
    ""Border"": ""#E2E8F0"", ""BorderStrong"": ""#CBD5E1"",
    ""TextPrimary"": ""#000000"", ""TextSecondary"": ""#5A5A5A"", ""TextMuted"": ""#8A8A8A"", ""TextOnPrimary"": ""#FFFFFF"",
    ""OverlayBackdrop"": ""#B3000000"",
    ""CardImageBgTop"": ""#9C8268"", ""CardImageBgBottom"": ""#241F19"",
    ""FloorStop1"": ""#00000000"", ""FloorStop2"": ""#00000000"", ""FloorStop3"": ""#66000000"", ""FloorStop4"": ""#22000000"", ""FloorStop5"": ""#00000000"",
    ""FloorOffset1"": 0.00, ""FloorOffset2"": 0.20, ""FloorOffset3"": 0.45, ""FloorOffset4"": 0.85, ""FloorOffset5"": 1.00,
    ""ShadowEnabled"": true
  },
  ""Dark"": {
    ""Background"": ""#1A1A1A"", ""Surface"": ""#383838"", ""SurfaceElevated"": ""#2A2A2A"", ""SurfaceMuted"": ""#252525"",
    ""Border"": ""#3A3A3A"", ""BorderStrong"": ""#4A4A4A"",
    ""TextPrimary"": ""#FFFFFF"", ""TextSecondary"": ""#A0A0A0"", ""TextMuted"": ""#707070"", ""TextOnPrimary"": ""#0A0A0A"",
    ""OverlayBackdrop"": ""#CC000000"",
    ""CardImageBgTop"": ""#34435C"", ""CardImageBgBottom"": ""#07090D"",
    ""FloorStop1"": ""#00000000"", ""FloorStop2"": ""#00000000"", ""FloorStop3"": ""#66000000"", ""FloorStop4"": ""#22000000"", ""FloorStop5"": ""#00000000"",
    ""FloorOffset1"": 0.00, ""FloorOffset2"": 0.20, ""FloorOffset3"": 0.45, ""FloorOffset4"": 0.85, ""FloorOffset5"": 1.00,
    ""ShadowEnabled"": true
  }
}";
        try
        {
            if (!File.Exists(path)) { File.WriteAllText(path, defaultJson); return; }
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
                if (!merged.TryGetValue(theme.Name, out var dict)) { dict = new System.Collections.Generic.Dictionary<string, JsonElement>(); merged[theme.Name] = dict; }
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
            if (mergedText != existingText) { File.WriteAllText(path, mergedText); Log.Info("[ThemeService] Merged theme.json with defaults."); }
        }
        catch (Exception ex) { Log.Exception("[ThemeService] Failed to ensure theme.json", ex); }
    }
'@
$ts2 = Replace-Block -Content $ts -OldLines $ensureOld -NewLines $ensureNew -Label 'ThemeService.Ensure'
Write-LogLine '  EnsureDefaultThemeFile updated'

# STEP 4: ThemeService.cs -- replace LoadCustomColors
Write-LogLine 'STEP 4: ThemeService.cs -- LoadCustomColors'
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
                            if (key.StartsWith("FloorOffset")) key = "Floor.Offset" + key.Substring("FloorOffset".Length);
                            rd[key] = prop.Value.GetDouble();
                        }
                        else if (prop.Value.ValueKind == JsonValueKind.True || prop.Value.ValueKind == JsonValueKind.False)
                        {
                            if (prop.Name == "ShadowEnabled" && !prop.Value.GetBoolean())
                            {
                                rd["Shadow.Card"] = BoxShadows.Parse("0 0 0 0 #00000000");
                                rd["Shadow.CardHover"] = BoxShadows.Parse("0 0 0 0 #00000000");
                                rd["Shadow.Overlay"] = BoxShadows.Parse("0 0 0 0 #00000000");
                            }
                        }
                    }
                }
            }
            Log.Info("[ThemeService] Custom colors and settings loaded.");
        }
        catch (Exception ex)
        {
            Log.Exception("[ThemeService] Failed to load theme.json", ex);
        }
    }
'@
$ts2 = Replace-Block -Content $ts2 -OldLines $loadOld -NewLines $loadNew -Label 'ThemeService.Load'
Write-TextFile $tsPath $ts2
Write-LogLine '  ThemeService.cs written'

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


## 0.8.26a-theme-json-full - __DATE__

### Changed
- ThemeService: theme.json now contains all 19 Color keys per theme (Background, Surface, Text, Border, CardImage, Floor, etc.).
- Added ShadowEnabled boolean (Light and Dark) to turn off all BoxShadows when false.
- Merge logic ensures existing user theme.json is safely upgraded with new keys without overwriting custom values.

<!-- patch 0.8.26a-theme-json-full applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

Write-LogLine 'STEP 7: summary'
Write-LogLine '  files changed: ThemeService.cs, CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="
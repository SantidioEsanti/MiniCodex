using System;
using System.IO;
using System.Text.Json;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Styling;
using MiniCodex.Core.Logging;

namespace MiniCodex.App.Services;

public class ThemeService
{
    private readonly Application _app;

    public ThemeService(Application app) => _app = app;

    private Bitmap? _currentBackgroundImage;
    public Bitmap? CurrentBackgroundImage => _currentBackgroundImage;
    public event EventHandler? BackgroundImageChanged;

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
  },
  ""Background"": {
    ""Image"": ""backgrounds/bg.jpg"",
    ""BlurRadius"": 20,
    ""DimLight"": 0.4,
    ""DimDark"": 0.65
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
                if (themeProp.Name == "Background") continue;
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

            string? bgImageRelative = null;
            int bgBlurRadius = 20;
            if (doc.RootElement.TryGetProperty("Background", out var bgSection) && bgSection.ValueKind == JsonValueKind.Object)
            {
                if (bgSection.TryGetProperty("Image", out var imgProp) && imgProp.ValueKind == JsonValueKind.String)
                    bgImageRelative = imgProp.GetString();
                if (bgSection.TryGetProperty("BlurRadius", out var brProp) && brProp.ValueKind == JsonValueKind.Number)
                    bgBlurRadius = Math.Clamp((int)Math.Round(brProp.GetDouble()), 0, 100);
                if (bgSection.TryGetProperty("DimLight", out var dlProp) && dlProp.ValueKind == JsonValueKind.Number)
                {
                    var dim = Math.Clamp(dlProp.GetDouble(), 0.0, 1.0);
                    var alpha = (byte)Math.Round(dim * 255);
                    if (_app.Resources.ThemeDictionaries.TryGetValue(ThemeVariant.Light, out var lightDict) && lightDict is ResourceDictionary lrd)
                        lrd["BackgroundDimBrush"] = new SolidColorBrush(Color.FromArgb(alpha, 0, 0, 0));
                }
                if (bgSection.TryGetProperty("DimDark", out var ddProp) && ddProp.ValueKind == JsonValueKind.Number)
                {
                    var dim = Math.Clamp(ddProp.GetDouble(), 0.0, 1.0);
                    var alpha = (byte)Math.Round(dim * 255);
                    if (_app.Resources.ThemeDictionaries.TryGetValue(ThemeVariant.Dark, out var darkDict) && darkDict is ResourceDictionary drd)
                        drd["BackgroundDimBrush"] = new SolidColorBrush(Color.FromArgb(alpha, 0, 0, 0));
                }
            }

            Bitmap? newBitmap = null;
            if (!string.IsNullOrWhiteSpace(bgImageRelative))
            {
                try
                {
                    var absPath = Path.IsPathRooted(bgImageRelative)
                        ? bgImageRelative
                        : Path.Combine(dataDir, bgImageRelative);
                    if (File.Exists(absPath))
                        newBitmap = BackgroundImageProcessor.LoadOrCreateBlurred(absPath, bgBlurRadius);
                    else
                        Log.Warn("[ThemeService] BackgroundImage not found: " + absPath);
                }
                catch (Exception ex)
                {
                    Log.Exception("[ThemeService] Failed to load BackgroundImage", ex);
                }
            }

            if (!ReferenceEquals(_currentBackgroundImage, newBitmap))
            {
                _currentBackgroundImage = newBitmap;
                BackgroundImageChanged?.Invoke(this, EventArgs.Empty);
            }

            Log.Info("[ThemeService] Custom colors and settings loaded.");
        }
        catch (Exception ex)
        {
            Log.Exception("[ThemeService] Failed to load theme.json", ex);
        }
    }

    public void SaveBackgroundSettingsFile(string dataDir, string? imageRelative, int blurRadius, double dimLight, double dimDark)
    {
        var path = Path.Combine(dataDir, "theme.json");
        try
        {
            System.Text.Json.Nodes.JsonObject root;
            if (File.Exists(path))
            {
                var text = File.ReadAllText(path);
                var parsed = System.Text.Json.Nodes.JsonNode.Parse(text);
                if (parsed is not System.Text.Json.Nodes.JsonObject obj) return;
                root = obj;
            }
            else
            {
                root = new System.Text.Json.Nodes.JsonObject();
            }

            if (root["Background"] is not System.Text.Json.Nodes.JsonObject bg)
            {
                bg = new System.Text.Json.Nodes.JsonObject();
                root["Background"] = bg;
            }
            bg["Image"] = imageRelative ?? "";
            bg["BlurRadius"] = blurRadius;
            bg["DimLight"] = dimLight;
            bg["DimDark"] = dimDark;

            var opts = new JsonSerializerOptions { WriteIndented = true };
            File.WriteAllText(path, root.ToJsonString(opts));
            Log.Info("[ThemeService] Background settings saved.");
        }
        catch (Exception ex)
        {
            Log.Exception("[ThemeService] Failed to save Background settings", ex);
        }
    }
}
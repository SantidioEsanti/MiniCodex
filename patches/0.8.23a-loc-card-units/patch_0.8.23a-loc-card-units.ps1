# patch_0.8.23a-loc-card-units.ps1 - Localize card units + culture-aware numbers (ModelCardViewModel + ModelFileRowViewModel)
$version     = '0.8.23a-loc-card-units'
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
    if (-not $Condition) {
        Write-LogLine ("ASSERT FAILED: " + $Label)
        throw $Label
    }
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

function Convert-UnicodeEscapes {
    param([string]$s)
    return [regex]::Replace($s, '\\u([0-9A-Fa-f]{4})', [System.Text.RegularExpressions.MatchEvaluator]{ param($m) [string][char][int]("0x" + $m.Groups[1].Value) })
}

function Write-TextFile {
    param([string]$Path, [string]$Content)
    $raw = [System.IO.File]::ReadAllText($Path)
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $Content, $utf8)
}

function Read-TextFile {
    param([string]$Path)
    return [System.IO.File]::ReadAllText($Path)
}

function Assert-AsciiOnlyInLang {
    param([string]$Path, [string]$Label)
    $raw = [System.IO.File]::ReadAllText($Path)
    $cnt = [regex]::Matches($raw, '[\u0400-\u04FF]').Count
    Write-LogLine ("{0}: Cyrillic codepoints = {1}" -f $Label, $cnt)
}

# ---------- STEP 1: backup ----------
Write-LogLine 'STEP 1: backup'
$touchList = @(
    'src\MiniCodex.App\Services\LocalizationService.cs',
    'src\MiniCodex.App\ViewModels\ModelFileRowViewModel.cs',
    'src\MiniCodex.App\ViewModels\ModelCardViewModel.cs',
    'lang\en.json',
    'lang\ru.json',
    'CHANGELOG.md'
)
foreach ($rel in $touchList) {
    $src = Join-Path $projectRoot $rel
    if (-not (Test-Path -LiteralPath $src)) { throw "missing input: $src" }
    $leaf = Split-Path $rel -Leaf
    Copy-Item -LiteralPath $src -Destination (Join-Path $backupDir ($leaf + '.bak')) -Force
    Write-LogLine ("  backed up " + $rel)
}

# ---------- STEP 2: read state + pre-flight ----------
Write-LogLine 'STEP 2: pre-flight'
$lsPath   = Join-Path $projectRoot 'src\MiniCodex.App\Services\LocalizationService.cs'
$mfrvPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelFileRowViewModel.cs'
$mcvPath  = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardViewModel.cs'
$enPath   = Join-Path $projectRoot 'lang\en.json'
$ruPath   = Join-Path $projectRoot 'lang\ru.json'
$chgPath  = Join-Path $projectRoot 'CHANGELOG.md'

$ls   = Read-TextFile $lsPath
$mfrv = Read-TextFile $mfrvPath
$mcv  = Read-TextFile $mcvPath
$en   = Read-TextFile $enPath
$ru   = Read-TextFile $ruPath
$chg  = Read-TextFile $chgPath

$h = (Get-FileHash -LiteralPath $lsPath   -Algorithm SHA256).Hash.Substring(0,16)
Write-LogLine ("  LocalizationService.cs SHA16 = " + $h)
Assert-True 'LocalizationService.cs expected sha B516339E45B247F7' ($h -eq 'B516339E45B247F7')

$h = (Get-FileHash -LiteralPath $mfrvPath -Algorithm SHA256).Hash.Substring(0,16)
Write-LogLine ("  ModelFileRowViewModel.cs SHA16 = " + $h)
Assert-True 'ModelFileRowViewModel.cs expected sha 69C8E3699CAAB3B5' ($h -eq '69C8E3699CAAB3B5')

$h = (Get-FileHash -LiteralPath $mcvPath  -Algorithm SHA256).Hash.Substring(0,16)
Write-LogLine ("  ModelCardViewModel.cs SHA16 = " + $h)
Assert-True 'ModelCardViewModel.cs expected sha BE3B95CB9E6DB61D' ($h -eq 'BE3B95CB9E6DB61D')

Assert-True 'GetCulture not already present in LocalizationService' (-not $ls.Contains('GetCulture'))
Assert-True 'GetCulture not already present in ModelFileRowViewModel' (-not $mfrv.Contains('GetCulture'))
Assert-True 'GetCulture not already present in ModelCardViewModel' (-not $mcv.Contains('GetCulture'))

Assert-True 'en.json has no Card.Units yet' (-not $en.Contains('"Units":  {'))
Assert-True 'ru.json has no Card.Units yet' (-not $ru.Contains('"Units":  {'))

# Report current Library.Hover.PolygonsFormat / FilesFormat (convergent-set will fix)
foreach ($pair in @(@{p='en'; path=$enPath}, @{p='ru'; path=$ruPath})) {
    $lines = [System.IO.File]::ReadAllLines($pair.path)
    foreach ($key in @('PolygonsFormat','FilesFormat')) {
        $found = $false
        foreach ($l in $lines) {
            if ($l.Trim().StartsWith('"' + $key + '":')) {
                Write-LogLine ("  " + $pair.p + ".json " + $key + " = " + $l.Trim())
                $found = $true; break
            }
        }
        Assert-True ($pair.p + ".json has key " + $key) $found
    }
}

Assert-AsciiOnlyInLang $enPath 'en.json (pre)'

Write-LogLine '  pre-flight OK'

# ---------- STEP 3: LocalizationService.cs -- add GetCulture() ----------
Write-LogLine 'STEP 3: LocalizationService.cs + GetCulture()'
$lsOld = @'
    public string Get(string key)
    {
        if (_dict.TryGetValue(key, out var v)) return v;
        if (_fallback.TryGetValue(key, out var f)) return f;
        return key;
    }
'@
$lsNew = @'
    public string Get(string key)
    {
        if (_dict.TryGetValue(key, out var v)) return v;
        if (_fallback.TryGetValue(key, out var f)) return f;
        return key;
    }

    public System.Globalization.CultureInfo GetCulture()
    {
        return Current switch
        {
            "ru" => System.Globalization.CultureInfo.GetCultureInfo("ru-RU"),
            _    => System.Globalization.CultureInfo.GetCultureInfo("en-US"),
        };
    }
'@
$ls2 = Replace-Block -Content $ls -OldLines $lsOld -NewLines $lsNew -Label 'LocalizationService.Get'
Write-TextFile $lsPath $ls2
Write-LogLine '  LocalizationService.cs written'

# ---------- STEP 4: ModelFileRowViewModel.cs ----------
Write-LogLine 'STEP 4: ModelFileRowViewModel.cs'
$mfrvOldPoly = @'
    public string PolygonsText => File.PolygonCount?.ToString("N0") ?? "-";
'@
$mfrvNewPoly = @'
    public string PolygonsText => File.PolygonCount.HasValue
        ? File.PolygonCount.Value.ToString("N0", App.Loc?.GetCulture() ?? System.Globalization.CultureInfo.InvariantCulture)
        : "-";
'@
$mfrvOldSize = @'
    private static string FormatSize(long bytes)
    {
        string[] units = { "B", "KB", "MB", "GB" };
        double v = bytes; int u = 0;
        while (v >= 1024 && u < units.Length - 1) { v /= 1024; u++; }
        return $"{v:F1} {units[u]}";
    }
'@
$mfrvNewSize = @'
    private static string FormatSize(long bytes)
    {
        string[] unitKeys  = { "Card.Units.B", "Card.Units.KB", "Card.Units.MB", "Card.Units.GB" };
        string[] fallbacks = { "B", "KB", "MB", "GB" };
        double v = bytes; int u = 0;
        while (v >= 1024 && u < unitKeys.Length - 1) { v /= 1024; u++; }
        var unit = App.Loc?.Get(unitKeys[u]) ?? fallbacks[u];
        var culture = App.Loc?.GetCulture() ?? System.Globalization.CultureInfo.InvariantCulture;
        return v.ToString("F1", culture) + " " + unit;
    }
'@
$mfrv2 = Replace-Block -Content $mfrv -OldLines $mfrvOldPoly -NewLines $mfrvNewPoly -Label 'ModelFileRowViewModel.PolygonsText'
$mfrv2 = Replace-Block -Content $mfrv2 -OldLines $mfrvOldSize -NewLines $mfrvNewSize -Label 'ModelFileRowViewModel.FormatSize'
Write-TextFile $mfrvPath $mfrv2
Write-LogLine '  ModelFileRowViewModel.cs written'

# ---------- STEP 5: ModelCardViewModel.cs ----------
Write-LogLine 'STEP 5: ModelCardViewModel.cs'
$mcvOldBlock = @'
                    TotalSizeText = FormatSize(totalSize);
                    PolygonsText = string.Format(Loc("Library.Hover.PolygonsFormat", "{0:N0} tris"), totalPoly);
                    HasMultipleFiles = allFiles.Count > 1;
                    Raise(nameof(HasMultipleFiles));
                    FileCountText = string.Format(Loc("Library.Hover.FilesFormat", "{0} files"), allFiles.Count);
'@
$mcvNewBlock = @'
                    var culture = App.Loc?.GetCulture() ?? System.Globalization.CultureInfo.InvariantCulture;
                    TotalSizeText = FormatSize(totalSize);
                    PolygonsText = string.Format(culture, Loc("Library.Hover.PolygonsFormat", "{0:N0} tris"), totalPoly);
                    HasMultipleFiles = allFiles.Count > 1;
                    Raise(nameof(HasMultipleFiles));
                    FileCountText = string.Format(culture, Loc("Library.Hover.FilesFormat", "{0} files"), allFiles.Count);
'@
$mcvOldSize = @'
    private static string FormatSize(long bytes)
    {
        string[] units = { "B", "KB", "MB", "GB" };
        double v = bytes; int u = 0;
        while (v >= 1024 && u < units.Length - 1) { v /= 1024; u++; }
        return $"{v:F1} {units[u]}";
    }
'@
$mcvNewSize = @'
    private static string FormatSize(long bytes)
    {
        string[] unitKeys  = { "Card.Units.B", "Card.Units.KB", "Card.Units.MB", "Card.Units.GB" };
        string[] fallbacks = { "B", "KB", "MB", "GB" };
        double v = bytes; int u = 0;
        while (v >= 1024 && u < unitKeys.Length - 1) { v /= 1024; u++; }
        var unit = App.Loc?.Get(unitKeys[u]) ?? fallbacks[u];
        var culture = App.Loc?.GetCulture() ?? System.Globalization.CultureInfo.InvariantCulture;
        return v.ToString("F1", culture) + " " + unit;
    }
'@
$mcv2 = Replace-Block -Content $mcv -OldLines $mcvOldBlock -NewLines $mcvNewBlock -Label 'ModelCardViewModel.Polygons/Files block'
$mcv2 = Replace-Block -Content $mcv2 -OldLines $mcvOldSize -NewLines $mcvNewSize -Label 'ModelCardViewModel.FormatSize'
Write-TextFile $mcvPath $mcv2
Write-LogLine '  ModelCardViewModel.cs written'

# ---------- STEP 6: en.json + ru.json -- Card.Units + Library.Hover alignment ----------
Write-LogLine 'STEP 6: lang/en.json + lang/ru.json'

function Insert-CardUnits {
    param([string]$JsonPath, [string]$B, [string]$KB, [string]$MB, [string]$GB, [string]$Label)

    $raw = [System.IO.File]::ReadAllText($JsonPath)
    $nl  = Get-Nl $raw
    $lines = [System.IO.File]::ReadAllLines($JsonPath)

    # Find Card section
    $cardIdx = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i].Trim() -eq '"Card":  {') { $cardIdx = $i; break }
    }
    Assert-True ($Label + '.Card section present') ($cardIdx -ge 0)

    # Find Tabs sub-object within Card
    $tabsIdx = -1
    for ($i = $cardIdx + 1; $i -lt $lines.Count; $i++) {
        $t = $lines[$i].Trim()
        if ($t.StartsWith('"Actions":')) { break }
        if ($t -eq '"Tabs":  {') { $tabsIdx = $i; break }
    }
    Assert-True ($Label + '.Card.Tabs present') ($tabsIdx -ge 0)

    # Find Tabs close
    $tabsCloseIdx = -1
    for ($i = $tabsIdx + 1; $i -lt $lines.Count; $i++) {
        $t = $lines[$i].Trim()
        if ($t -eq '},') { $tabsCloseIdx = $i; break }
        if ($t.StartsWith('"Actions":')) { throw ($Label + ' no close for Tabs') }
    }
    Assert-True ($Label + '.Card.Tabs close') ($tabsCloseIdx -ge 0)

    # Derive indents from live file
    $tabsIndent     = $lines[$tabsIdx].Substring(0, $lines[$tabsIdx].IndexOf('"'))
    $unitChildInd   = $lines[$tabsIdx + 1].Substring(0, $lines[$tabsIdx + 1].IndexOf('"'))
    $unitCloseInd   = $lines[$tabsCloseIdx].Substring(0, $lines[$tabsCloseIdx].IndexOf('}'))

    $newBlock = @(
        ($tabsIndent   + '"Units":  {'),
        ($unitChildInd + '"B":  "'  + $B  + '",'),
        ($unitChildInd + '"KB":  "' + $KB + '",'),
        ($unitChildInd + '"MB":  "' + $MB + '",'),
        ($unitChildInd + '"GB":  "' + $GB + '"'),
        ($unitCloseInd + '},')
    )

    $out = New-Object System.Collections.Generic.List[string]
    for ($i = 0; $i -le $tabsCloseIdx; $i++) { $out.Add($lines[$i]) }
    foreach ($x in $newBlock) { $out.Add($x) }
    for ($i = $tabsCloseIdx + 1; $i -lt $lines.Count; $i++) { $out.Add($lines[$i]) }

    $text = ($out -join $nl)
    if ($raw.EndsWith("`n")) { $text = $text + $nl }
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($JsonPath, $text, $utf8)
    Write-LogLine ('  ' + $Label + ': Card.Units inserted')
}

function Fix-HoverKey {
    param([string]$JsonPath, [string]$Key, [string]$Desired, [string]$Label)
    $raw   = [System.IO.File]::ReadAllText($JsonPath)
    $nl    = Get-Nl $raw
    $lines = [System.IO.File]::ReadAllLines($JsonPath)
    $idx   = -1; $hits = 0
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i].Trim().StartsWith('"' + $Key + '":')) { $idx = $i; $hits++ }
    }
    Assert-True ($Label + '.' + $Key + ' count = 1') ($hits -eq 1)
    $line = $lines[$idx]
    if ($line.Contains('"' + $Desired + '"')) {
        Write-LogLine ('  ' + $Label + '.' + $Key + ' already = ' + $Desired)
        return
    }
    $indent = $line.Substring(0, $line.IndexOf('"'))
    $trail  = ''
    if ($line.TrimEnd().EndsWith(',')) { $trail = ',' }
    $lines[$idx] = $indent + '"' + $Key + '":  "' + $Desired + '"' + $trail
    $text = ($lines -join $nl)
    if ($raw.EndsWith("`n")) { $text = $text + $nl }
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($JsonPath, $text, $utf8)
    Write-LogLine ('  ' + $Label + '.' + $Key + ' set to ' + $Desired)
}

# en.json: Card.Units (ASCII values)
Insert-CardUnits -JsonPath $enPath -B 'B' -KB 'KB' -MB 'MB' -GB 'GB' -Label 'en'
Fix-HoverKey -JsonPath $enPath -Key 'PolygonsFormat' -Desired '{0:N0} polygons' -Label 'en'
Fix-HoverKey -JsonPath $enPath -Key 'FilesFormat'    -Desired '{0} files'       -Label 'en'

# ru.json: Card.Units (Cyrillic built from \uXXXX via Convert-UnicodeEscapes)
$ruB  = Convert-UnicodeEscapes '\u0411'
$ruKB = Convert-UnicodeEscapes '\u041A\u0411'
$ruMB = Convert-UnicodeEscapes '\u041C\u0411'
$ruGB = Convert-UnicodeEscapes '\u0413\u0411'
Insert-CardUnits -JsonPath $ruPath -B $ruB -KB $ruKB -MB $ruMB -GB $ruGB -Label 'ru'
# ru already correct; these Fix-HoverKey calls converge-noop if so
Fix-HoverKey -JsonPath $ruPath -Key 'PolygonsFormat' -Desired (Convert-UnicodeEscapes '{0:N0} \u043F\u043E\u043B\u0438\u0433\u043E\u043D\u043E\u0432') -Label 'ru'
Fix-HoverKey -JsonPath $ruPath -Key 'FilesFormat'    -Desired (Convert-UnicodeEscapes '{0} \u0444\u0430\u0439\u043B\u043E\u0432') -Label 'ru'

Assert-AsciiOnlyInLang $enPath 'en.json (post)'
Write-LogLine '  lang files written'

# Sanity: JSON still parses
try {
    $null = (Read-TextFile $enPath) | ConvertFrom-Json
    Write-LogLine '  en.json parses OK'
} catch { throw ('en.json invalid after edit: ' + $_.Exception.Message) }
try {
    $null = (Read-TextFile $ruPath) | ConvertFrom-Json
    Write-LogLine '  ru.json parses OK'
} catch { throw ('ru.json invalid after edit: ' + $_.Exception.Message) }

# ---------- STEP 7: build (R22 + R33) ----------
Write-LogLine 'STEP 7: build'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
Assert-True 'App.csproj exists' (Test-Path -LiteralPath $appCsproj)
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
Write-LogLine '  build OK'

# ---------- STEP 8: CHANGELOG ----------
Write-LogLine 'STEP 8: CHANGELOG'
$today = (Get-Date).ToString('yyyy-MM-dd')
$chgEntry = @'


## 0.8.23a-loc-card-units - __DATE__

### Changed
- ModelFileRowViewModel / ModelCardViewModel: FormatSize now uses localized keys Card.Units.B/KB/MB/GB and App.Loc.GetCulture() for decimal separator.
- PolygonsText / FileCountText now formatted with App.Loc.GetCulture() (comma for en-US, space for ru-RU).
- LocalizationService: added GetCulture() returning en-US or ru-RU based on Current.
- lang/en.json, lang/ru.json: added Card.Units block; Library.Hover.PolygonsFormat / FilesFormat normalized per locale.

<!-- patch 0.8.23a-loc-card-units applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
if (-not $chgRaw.EndsWith("`n")) { $entry = $nl + $entry.TrimStart("`n") }
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

# ---------- STEP 9: summary ----------
Write-LogLine 'STEP 9: summary'
Write-LogLine '  files changed:'
Write-LogLine '    src/MiniCodex.App/Services/LocalizationService.cs'
Write-LogLine '    src/MiniCodex.App/ViewModels/ModelFileRowViewModel.cs'
Write-LogLine '    src/MiniCodex.App/ViewModels/ModelCardViewModel.cs'
Write-LogLine '    lang/en.json'
Write-LogLine '    lang/ru.json'
Write-LogLine '    CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="
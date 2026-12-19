# patch_0.8.23c-findduplicates-key.ps1 - Add Library.FindDuplicates raw-key localization
$version     = '0.8.23c-findduplicates-key'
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

function Convert-UnicodeEscapes {
    param([string]$s)
    return [regex]::Replace($s, '\\u([0-9A-Fa-f]{4})', [System.Text.RegularExpressions.MatchEvaluator]{ param($m) [string][char][int]("0x" + $m.Groups[1].Value) })
}

function Read-TextFile { param([string]$Path) return [System.IO.File]::ReadAllText($Path) }
function Get-Nl {
    param([string]$Content)
    if ($Content.Contains("`r`n")) { return "`r`n" }
    return "`n"
}

function Count-JsonKey {
    param([string]$JsonPath, [string]$Key)
    $lines = [System.IO.File]::ReadAllLines($JsonPath)
    $count = 0
    foreach ($ln in $lines) {
        if ($ln.Trim().StartsWith('"' + $Key + '":')) { $count++ }
    }
    return $count
}

function Insert-JsonKey {
    param(
        [string]$JsonPath,
        [string]$AnchorKey,
        [string]$NewKey,
        [string]$NewValue,
        [string]$Label
    )
    $raw   = [System.IO.File]::ReadAllText($JsonPath)
    $nl    = Get-Nl $raw
    $lines = [System.IO.File]::ReadAllLines($JsonPath)

    $anchorIdx = -1; $hits = 0
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i].Trim().StartsWith('"' + $AnchorKey + '":')) { $anchorIdx = $i; $hits++ }
    }
    Assert-True ("{0}.{1} anchor count = {2} (must be 1)" -f $Label, $AnchorKey, $hits) ($hits -eq 1)

    $anchorLine = $lines[$anchorIdx]
    Assert-True ("{0}.{1} line ends with comma" -f $Label, $AnchorKey) ($anchorLine.TrimEnd().EndsWith(','))

    $q1 = $anchorLine.IndexOf('"')
    $q2 = $anchorLine.IndexOf('"', $q1 + 1)
    $q3 = $anchorLine.IndexOf('"', $q2 + 1)
    Assert-True ("{0}.{1} has key/value quotes" -f $Label, $AnchorKey) ($q1 -ge 0 -and $q2 -gt $q1 -and $q3 -gt $q2)

    $indent   = $anchorLine.Substring(0, $q1)
    $colonGap = $anchorLine.Substring($q2 + 1, $q3 - $q2 - 1)
    $prefix   = $indent + '"' + $NewKey + '"' + $colonGap + '"'
    $newLine  = $prefix + $NewValue + '",'

    $out = New-Object System.Collections.Generic.List[string]
    for ($i = 0; $i -le $anchorIdx; $i++) { $out.Add($lines[$i]) }
    $out.Add($newLine)
    for ($i = $anchorIdx + 1; $i -lt $lines.Count; $i++) { $out.Add($lines[$i]) }

    $text = ($out -join $nl)
    if ($raw.EndsWith("`n")) { $text = $text + $nl }
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($JsonPath, $text, $utf8)
    Write-LogLine ("  {0}: inserted after {1} -> {2}" -f $Label, $AnchorKey, $newLine.Trim())
}

# ---------- STEP 1: pre-flight ----------
Write-LogLine 'STEP 1: pre-flight'
$enPath  = Join-Path $projectRoot 'lang\en.json'
$ruPath  = Join-Path $projectRoot 'lang\ru.json'
$chgPath = Join-Path $projectRoot 'CHANGELOG.md'
Assert-True 'en.json exists' (Test-Path -LiteralPath $enPath)
Assert-True 'ru.json exists' (Test-Path -LiteralPath $ruPath)
Assert-True 'CHANGELOG.md exists' (Test-Path -LiteralPath $chgPath)

$enSha = (Get-FileHash -LiteralPath $enPath -Algorithm SHA256).Hash.Substring(0,16)
$ruSha = (Get-FileHash -LiteralPath $ruPath -Algorithm SHA256).Hash.Substring(0,16)
Write-LogLine ("  en.json SHA16 = " + $enSha)
Write-LogLine ("  ru.json SHA16 = " + $ruSha)

$enRawPre = Read-TextFile $enPath
$ruRawPre = Read-TextFile $ruPath
$enCyrPre = [regex]::Matches($enRawPre, '[\u0400-\u04FF]').Count
$ruCyrPre = [regex]::Matches($ruRawPre, '[\u0400-\u04FF]').Count
Write-LogLine ("  en.json Cyrillic codepoints (pre) = " + $enCyrPre)
Write-LogLine ("  ru.json Cyrillic codepoints (pre) = " + $ruCyrPre)

$enFdCount = Count-JsonKey $enPath 'FindDuplicates'
$ruFdCount = Count-JsonKey $ruPath 'FindDuplicates'
Write-LogLine ("  en.json FindDuplicates key lines = " + $enFdCount)
Write-LogLine ("  ru.json FindDuplicates key lines = " + $ruFdCount)
if ($enFdCount -eq 2 -and $ruFdCount -eq 2) {
    Write-LogLine '  both files already have 2 FindDuplicates keys -- no-op'
    Write-Host "=== MiniCodex patch $version DONE (no-op) ==="
    return
}
Assert-True 'en.json has exactly 1 FindDuplicates key (Group only)' ($enFdCount -eq 1)
Assert-True 'ru.json has exactly 1 FindDuplicates key (Group only)' ($ruFdCount -eq 1)

$enSc = Count-JsonKey $enPath 'ScanButton'
$ruSc = Count-JsonKey $ruPath 'ScanButton'
Write-LogLine ("  en.json ScanButton key lines = " + $enSc)
Write-LogLine ("  ru.json ScanButton key lines = " + $ruSc)
Assert-True 'en.json ScanButton anchor unique' ($enSc -eq 1)
Assert-True 'ru.json ScanButton anchor unique' ($ruSc -eq 1)

try {
    $null = $enRawPre | ConvertFrom-Json
    Write-LogLine '  en.json parses OK (pre)'
} catch { throw ('en.json invalid pre-patch: ' + $_.Exception.Message) }
try {
    $null = $ruRawPre | ConvertFrom-Json
    Write-LogLine '  ru.json parses OK (pre)'
} catch { throw ('ru.json invalid pre-patch: ' + $_.Exception.Message) }
Write-LogLine '  pre-flight OK'

# ---------- STEP 2: backup ----------
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $enPath  -Destination (Join-Path $backupDir 'en.json.bak')      -Force
Copy-Item -LiteralPath $ruPath  -Destination (Join-Path $backupDir 'ru.json.bak')      -Force
Copy-Item -LiteralPath $chgPath -Destination (Join-Path $backupDir 'CHANGELOG.md.bak') -Force
Write-LogLine '  backed up en.json, ru.json, CHANGELOG.md'

# ---------- STEP 3: en.json -- add Library.FindDuplicates ----------
Write-LogLine 'STEP 3: en.json -- add Library.FindDuplicates'
Insert-JsonKey -JsonPath $enPath -AnchorKey 'ScanButton' -NewKey 'FindDuplicates' -NewValue 'Find duplicates' -Label 'en'

# ---------- STEP 4: ru.json -- add Library.FindDuplicates (cyrillic via escapes) ----------
Write-LogLine 'STEP 4: ru.json -- add Library.FindDuplicates'
$ruValue = Convert-UnicodeEscapes '\u041D\u0430\u0439\u0442\u0438 \u0434\u0443\u0431\u043B\u0438\u043A\u0430\u0442\u044B'
Insert-JsonKey -JsonPath $ruPath -AnchorKey 'ScanButton' -NewKey 'FindDuplicates' -NewValue $ruValue -Label 'ru'

# ---------- STEP 5: verify ----------
Write-LogLine 'STEP 5: verify'
$enRaw = Read-TextFile $enPath
$ruRaw = Read-TextFile $ruPath

try {
    $null = $enRaw | ConvertFrom-Json
    Write-LogLine '  en.json parses OK (post)'
} catch { throw ('en.json invalid post-patch: ' + $_.Exception.Message) }
try {
    $null = $ruRaw | ConvertFrom-Json
    Write-LogLine '  ru.json parses OK (post)'
} catch { throw ('ru.json invalid post-patch: ' + $_.Exception.Message) }

$enCyrPost = [regex]::Matches($enRaw, '[\u0400-\u04FF]').Count
$ruCyrPost = [regex]::Matches($ruRaw, '[\u0400-\u04FF]').Count
Write-LogLine ("  en.json Cyrillic codepoints (post) = " + $enCyrPost)
Write-LogLine ("  ru.json Cyrillic codepoints (post) = " + $ruCyrPost)
Assert-True 'en.json Cyrillic unchanged' ($enCyrPost -eq $enCyrPre)

$enFdPost = Count-JsonKey $enPath 'FindDuplicates'
$ruFdPost = Count-JsonKey $ruPath 'FindDuplicates'
Write-LogLine ("  en.json FindDuplicates key lines (post) = " + $enFdPost + " (expect 2)")
Write-LogLine ("  ru.json FindDuplicates key lines (post) = " + $ruFdPost + " (expect 2)")
Assert-True 'en.json now has 2 FindDuplicates keys' ($enFdPost -eq 2)
Assert-True 'ru.json now has 2 FindDuplicates keys' ($ruFdPost -eq 2)

Assert-True 'en.json has "Find duplicates" literal' ($enRaw.Contains('"Find duplicates"'))
$ruSearch = '"' + $ruValue + '"'
Assert-True 'ru.json has cyrillic Find-duplicates literal' ($ruRaw.Contains($ruSearch))

# ---------- STEP 6: build (sanity) ----------
Write-LogLine 'STEP 6: build'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
Assert-True 'App.csproj exists' (Test-Path -LiteralPath $appCsproj)
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
Write-LogLine '  build OK'

# ---------- STEP 7: CHANGELOG ----------
Write-LogLine 'STEP 7: CHANGELOG'
$today = (Get-Date).ToString('yyyy-MM-dd')
$chgEntry = @'


## 0.8.23c-findduplicates-key - __DATE__

### Fixed
- Library view: "Find duplicates" button showed raw key `Library.FindDuplicates` because the key was absent from both lang files, and LocalizationService.Get returns the key itself (never null) when not found, so C# null-fallback never fired. Added `Library.FindDuplicates` key to en.json and ru.json.

<!-- patch 0.8.23c-findduplicates-key applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

# ---------- STEP 8: summary ----------
Write-LogLine 'STEP 8: summary'
Write-LogLine '  files changed:'
Write-LogLine '    lang/en.json'
Write-LogLine '    lang/ru.json'
Write-LogLine '    CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="
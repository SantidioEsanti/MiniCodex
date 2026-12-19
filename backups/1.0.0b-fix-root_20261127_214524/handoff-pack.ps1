#requires -Version 5.1
<#
.SYNOPSIS
  Generate a self-contained handoff pack for starting a new AI session.

.DESCRIPTION
  Replaces manual gathering of 20-40 source files (~150-200K tokens) with one pack
  (~10-15K tokens). AI reads the pack, then queries specific fragments on demand.

  Output:
    docs/context/HANDOFF_PACK.md      - human-readable (main file)
    docs/context/symbols.json         - machine-readable manifest
    docs/context/.last-pack-timestamp - for diff on next run

.PARAMETER ProjectRoot     Project root. Default: auto-detect (parent of tools/).
.PARAMETER OutputDir       Output directory relative to ProjectRoot. Default: docs\context
.PARAMETER RecentPatchLogs Number of recent patch logs to include. Default: 5
.PARAMETER PatchLogTail    Lines per patch log. Default: 20
.PARAMETER MaxSignaturesPerFile  Cap on MAP lines per file. Default: 25
.PARAMETER Force           Overwrite symbols.json even if pack generation fails.
.PARAMETER Quiet           Suppress progress output.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\handoff-pack.ps1"
#>
[CmdletBinding()]
param(
    [string]$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$OutputDir = 'docs\context',
    [int]$RecentPatchLogs = 5,
    [int]$PatchLogTail = 20,
    [int]$MaxSignaturesPerFile = 25,
    [switch]$Force,
    [switch]$Quiet
)

$ErrorActionPreference = 'Stop'
$utf8NoBom = [Text.UTF8Encoding]::new($false)

function Info([string]$m) { if (-not $Quiet) { Write-Host ("  " + $m) } }
function Step([string]$m) { if (-not $Quiet) { Write-Host ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $m) -ForegroundColor Cyan } }
function Ok([string]$m) { if (-not $Quiet) { Write-Host ("  OK   " + $m) -ForegroundColor Green } }

# ---------- helpers ----------

function Get-Sha256([string]$path) {
    return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
}

function Get-CSharpSymbols([string]$content, [int]$cap = 25) {
    $lines = $content -split "`r?`n"
    $ns = ''
    $syms = @()
    $classCount = 0
    $memberCount = 0

    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        $trim = $line.Trim()
        if (-not $trim) { continue }
        if ($trim.StartsWith('//')) { continue }
        if ($trim.StartsWith('*')) { continue }
        if ($trim.StartsWith('/*')) { continue }

        if ($trim -match '^namespace\s+([\w\.]+)') {
            if (-not $ns) { $ns = $Matches[1] }
            continue
        }

        $isClass = $trim -match '^(?:(?:public|internal|private|protected|static|abstract|sealed|partial|unsafe|readonly)\s+)*?(class|interface|record|struct|enum)\s+(\w+)'
        if ($isClass) {
            $classCount++
            if ($syms.Count -lt $cap) {
                $syms += ('    ' + $trim.TrimEnd('{',';').Trim())
            }
            continue
        }

        $isMember = $trim -match '^(?:public|internal|protected)\s'
        if ($isMember -and ($trim -match '(\(|=>|\{|;|\bget\b|\bset\b)' -or $trim -match '\b\w+\s+\w+\s*\{')) {
            $memberCount++
            if ($syms.Count -lt $cap) {
                $syms += ('    ' + $trim.TrimEnd('{',';').Trim())
            }
        }
    }

    return @{ namespace = $ns; symbols = $syms; classCount = $classCount; memberCount = $memberCount }
}

function Get-XamlSymbols([string]$content, [int]$cap = 20) {
    $syms = @()
    $xcm = [regex]::Match($content, 'x:Class\s*=\s*"([^"]+)"')
    if ($xcm.Success) {
        $syms += ('    x:Class="' + $xcm.Groups[1].Value + '"')
    }
    $nameMatches = [regex]::Matches($content, 'x:Name\s*=\s*"([^"]+)"')
    foreach ($m in $nameMatches) {
        if ($syms.Count -ge $cap) { break }
        $syms += ('    x:Name="' + $m.Groups[1].Value + '"')
    }
    return @{ namespace = ''; symbols = $syms; classCount = 0; memberCount = $syms.Count }
}

function Get-JsonSymbols([string]$content, [int]$cap = 30) {
    $syms = @()
    try {
        $obj = $content | ConvertFrom-Json
        if ($obj -is [PSCustomObject]) {
            foreach ($p in $obj.PSObject.Properties) {
                if ($syms.Count -ge $cap) { break }
                $type = if ($p.Value -is [PSCustomObject]) { 'object' } elseif ($p.Value -is [array]) { 'array' } else { 'value' }
                $syms += ('    ' + $p.Name + ' : ' + $type)
            }
        }
    } catch { }
    return @{ namespace = ''; symbols = $syms; classCount = 0; memberCount = $syms.Count }
}

function Get-FileKind([string]$ext) {
    switch -Regex ($ext) {
        '^\.cs$' { return 'csharp' }
        '^\.axaml$' { return 'xaml' }
        '^\.json$' { return 'json' }
        default { return 'other' }
    }
}

# ---------- setup ----------
$t0 = Get-Date
Step "STEP 1: Setup"
if (-not (Test-Path $ProjectRoot)) { throw "Project root not found: $ProjectRoot" }
$outPath = Join-Path $ProjectRoot $OutputDir
if (-not (Test-Path $outPath)) { New-Item -ItemType Directory -Force -Path $outPath | Out-Null }
$packPath = Join-Path $outPath 'HANDOFF_PACK.md'
$symbolsPath = Join-Path $outPath 'symbols.json'
$timestampPath = Join-Path $outPath '.last-pack-timestamp'
Ok ("out: " + $outPath)

# ---------- version ----------
Step "STEP 2: Version"
$version = 'unknown'
$csprojPath = Join-Path $ProjectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
if (Test-Path -LiteralPath $csprojPath) {
    $csproj = [IO.File]::ReadAllText($csprojPath, $utf8NoBom)
    $m = [regex]::Match($csproj, '<Version>\s*([^<]+?)\s*</Version>')
    if ($m.Success) { $version = $m.Groups[1].Value.Trim() }
}
Ok ("version: " + $version)

# ---------- collect files ----------
Step "STEP 3: Scan"
$srcDir = Join-Path $ProjectRoot 'src'
$langDir = Join-Path $ProjectRoot 'lang'
$files = @()
if (Test-Path $srcDir) {
    $files += Get-ChildItem -Path $srcDir -Recurse -File -Include '*.cs','*.axaml','*.json' -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -notmatch '\\(bin|obj)\\' }
}
if (Test-Path $langDir) {
    $files += Get-ChildItem -Path $langDir -Recurse -File -Include '*.json' -ErrorAction SilentlyContinue
}
Ok ("files: " + $files.Count)

# ---------- parse ----------
Step "STEP 4: Parse"
$fileData = [ordered]@{}
$totalLines = 0
$totalBytes = 0
foreach ($f in $files) {
    $rel = $f.FullName.Substring($ProjectRoot.Length).TrimStart('\','/') -replace '\\','/'
    $content = [IO.File]::ReadAllText($f.FullName, $utf8NoBom)
    $linesCount = ($content -split "`r?`n").Count
    $totalLines += $linesCount
    $totalBytes += $f.Length
    $kind = Get-FileKind $f.Extension
    $parsed = switch ($kind) {
        'csharp' { Get-CSharpSymbols $content $MaxSignaturesPerFile }
        'xaml'   { Get-XamlSymbols $content $MaxSignaturesPerFile }
        'json'   { Get-JsonSymbols $content $MaxSignaturesPerFile }
        default  { @{ namespace = ''; symbols = @(); classCount = 0; memberCount = 0 } }
    }
    $fileData[$rel] = [ordered]@{
        sha256      = (Get-Sha256 $f.FullName)
        lines       = $linesCount
        bytes       = $f.Length
        kind        = $kind
        namespace   = $parsed.namespace
        classCount  = $parsed.classCount
        memberCount = $parsed.memberCount
        symbols     = $parsed.symbols
    }
}
Ok ("parsed: {0} lines, {1:N0} KB total" -f $totalLines, ($totalBytes / 1024))

# ---------- diff ----------
Step "STEP 5: Diff vs previous pack"
$changed = @()
if (Test-Path -LiteralPath $symbolsPath) {
    try {
        $prev = [IO.File]::ReadAllText($symbolsPath, $utf8NoBom) | ConvertFrom-Json
        $prevFiles = @{}
        if ($prev.files) { foreach ($p in $prev.files.PSObject.Properties) { $prevFiles[$p.Name] = $p.Value } }
        foreach ($name in $prevFiles.Keys) {
            if (-not $fileData.Contains($name)) {
                $changed += [ordered]@{ path = $name; status = 'deleted' }
            } elseif ($fileData[$name].sha256 -ne $prevFiles[$name].sha256) {
                $changed += [ordered]@{ path = $name; status = 'modified'; old = $prevFiles[$name].sha256.Substring(0,12); new = $fileData[$name].sha256.Substring(0,12) }
            }
        }
        foreach ($name in $fileData.Keys) {
            if (-not $prevFiles.ContainsKey($name)) {
                $changed += [ordered]@{ path = $name; status = 'added' }
            }
        }
        Ok ("changed since last pack: " + $changed.Count)
    } catch {
        Ok "previous symbols.json unreadable - treating as first run"
    }
} else {
    Ok "first run - no previous symbols.json"
}

# ---------- recent patches ----------
Step "STEP 6: Recent patch logs"
$patchLogs = @()
$patchesDir = Join-Path $ProjectRoot 'patches'
if (Test-Path $patchesDir) {
    $logs = Get-ChildItem -Path $patchesDir -Recurse -File -Filter 'patch*.log' -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First $RecentPatchLogs
    foreach ($log in $logs) {
        $ver = $log.Directory.Name
        $tail = @(Get-Content -LiteralPath $log.FullName -Tail $PatchLogTail -Encoding UTF8 -ErrorAction SilentlyContinue)
        $patchLogs += [ordered]@{ version = $ver; mtime = $log.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'); tail = $tail }
    }
}
Ok ("recent patches: " + $patchLogs.Count)

# ---------- TODOs ----------
Step "STEP 7: TODOs"
$todos = @()
foreach ($f in $files | Where-Object { $_.Extension -eq '.cs' }) {
    $rel = $f.FullName.Substring($ProjectRoot.Length).TrimStart('\','/') -replace '\\','/'
    $lineNum = 0
    foreach ($line in [IO.File]::ReadAllLines($f.FullName, $utf8NoBom)) {
        $lineNum++
        if ($line -match '//\s*(TODO|FIXME|HACK|XXX)[:\s](.+)') {
            $todos += [ordered]@{ path = $rel; line = $lineNum; tag = $Matches[1]; text = $Matches[2].Trim() }
        }
    }
}
Ok ("todos: " + $todos.Count)

# ---------- symbols.json (compact manifest) ----------
Step "STEP 8: symbols.json"
$manifest = [ordered]@{ generated = (Get-Date).ToString('o'); version = $version; files = [ordered]@{} }
foreach ($rel in $fileData.Keys) {
    $d = $fileData[$rel]
    $manifest.files[$rel] = [ordered]@{
        sha256      = $d.sha256
        lines       = $d.lines
        bytes       = $d.bytes
        kind        = $d.kind
        namespace   = $d.namespace
        classCount  = $d.classCount
        memberCount = $d.memberCount
    }
}
[IO.File]::WriteAllText($symbolsPath, ($manifest | ConvertTo-Json -Depth 8), $utf8NoBom)
Ok ("saved: " + $symbolsPath)

# ---------- build pack ----------
Step "STEP 9: Build HANDOFF_PACK.md"
$sb = [System.Text.StringBuilder]::new()
$nl = "`r`n"
function Add([string]$s) { [void]$sb.Append($s + $nl) }

Add '# HANDOFF PACK - MiniCodex'
Add ''
Add ('Generated: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
Add ('Version: ' + $version)
Add ('Files: {0} C#/.axaml/.json, {1} lines, {2:N0} KB' -f $files.Count, $totalLines, ($totalBytes/1024))
Add ''

Add '## How to use this pack'
Add ''
Add '1. Read sections 1-2 (structure + API map) for orientation.'
Add '2. Section 3 = what changed since last pack. Review first.'
Add '3. For specific patches, fetch fragments via `tools/get-context.ps1` (if available).'
Add '4. **Required reading:** `docs/PATCH_FORMAT.md` - mandatory patch format.'
Add '5. For project state: `docs/HANDOFF.md`.'
Add ''

# Section 1: structure
Add '## 1. Project structure'
Add ''
$dirs = @{}
foreach ($rel in $fileData.Keys) {
    $parts = $rel -split '/'
    if ($parts.Count -ge 2) {
        $dir = $parts[0] + '/' + $parts[1]
        if (-not $dirs.ContainsKey($dir)) { $dirs[$dir] = @{ count = 0; lines = 0; bytes = 0 } }
        $dirs[$dir].count++
        $dirs[$dir].lines += $fileData[$rel].lines
        $dirs[$dir].bytes += $fileData[$rel].bytes
    }
}
Add '```'
foreach ($d in ($dirs.Keys | Sort-Object)) {
    $info = $dirs[$d]
    Add ('  {0,-45} {1,3} files  {2,6} lines  {3,7:N0} KB' -f $d, $info.count, $info.lines, ($info.bytes/1024))
}
Add '```'
Add ''

# Section 2: API map
Add '## 2. API map'
Add ''
foreach ($rel in ($fileData.Keys | Sort-Object)) {
    $d = $fileData[$rel]
    Add ('### ' + $rel)
    $meta = 'SHA256: {0}... | {1} lines | {2:N1} KB' -f $d.sha256.Substring(0,12), $d.lines, ($d.bytes/1024)
    if ($d.classCount -gt 0 -or $d.memberCount -gt 0) { $meta += (' | {0} classes, {1} members' -f $d.classCount, $d.memberCount) }
    Add $meta
    Add ''
    if ($d.symbols.Count -gt 0) {
        $lang = if ($d.kind -eq 'csharp') { 'csharp' } elseif ($d.kind -eq 'xaml') { 'xml' } else { 'json' }
        Add ('```' + $lang)
        if ($d.namespace) { Add ('namespace ' + $d.namespace + ';') }
        foreach ($s in $d.symbols) { Add $s }
        if (($d.classCount + $d.memberCount) -gt $d.symbols.Count) {
            Add ('    ... ' + (($d.classCount + $d.memberCount) - $d.symbols.Count) + ' more (see source) ...')
        }
        Add '```'
    }
    Add ''
}

# Section 3: changes
Add '## 3. Changes since last pack'
Add ''
if ($changed.Count -eq 0) {
    Add '_No changes (or first run with no prior symbols.json)._'
} else {
    foreach ($c in $changed) {
        if ($c.status -eq 'modified') { Add ('- **modified**: ' + $c.path + ' (' + $c.old + ' -> ' + $c.new + ')') }
        elseif ($c.status -eq 'added') { Add ('- **added**: ' + $c.path) }
        elseif ($c.status -eq 'deleted') { Add ('- **deleted**: ' + $c.path) }
    }
}
Add ''

# Section 4: recent patches
Add ('## 4. Recent patches (last ' + $patchLogs.Count + ', tail ' + $PatchLogTail + ')')
Add ''
if ($patchLogs.Count -eq 0) {
    Add '_No patch logs found._'
} else {
    foreach ($p in $patchLogs) {
        Add ('### ' + $p.version + ' - ' + $p.mtime)
        Add '```'
        foreach ($l in $p.tail) { Add ([string]$l) }
        Add '```'
        Add ''
    }
}

# Section 5: TODOs
Add '## 5. Open TODOs'
Add ''
if ($todos.Count -eq 0) {
    Add '_None._'
} else {
    foreach ($t in $todos) { Add ('- `' + $t.path + ':' + $t.line + '` **' + $t.tag + '** ' + $t.text) }
}
Add ''

# Section 6: checksums
Add '## 6. Checksums (first 16 hex)'
Add ''
Add '| File | SHA256 | Lines | Kind |'
Add '|---|---|---|---|'
foreach ($rel in ($fileData.Keys | Sort-Object)) {
    $d = $fileData[$rel]
    Add ('| ' + $rel + ' | `' + $d.sha256.Substring(0,16) + '` | ' + $d.lines + ' | ' + $d.kind + ' |')
}
Add ''

# Section 7: see also
Add '## 7. See also'
Add ''
Add '- `docs/PATCH_FORMAT.md` - patch format (mandatory)'
Add '- `docs/HANDOFF.md` - project state'
Add '- `docs/context/symbols.json` - machine-readable manifest (full)'
Add '- `patches/*/patch_*.log` - full patch history'
Add ''

[IO.File]::WriteAllText($packPath, $sb.ToString(), $utf8NoBom)
Ok ("saved: " + $packPath)

# ---------- save timestamp ----------
[IO.File]::WriteAllText($timestampPath, (Get-Date).ToString('o'), $utf8NoBom)

# ---------- summary ----------
$dur = ((Get-Date) - $t0).TotalSeconds
$packBytes = (Get-Item -LiteralPath $packPath).Length
Write-Host ""
Write-Host ("DONE in {0:N1}s" -f $dur) -ForegroundColor Green
Write-Host ("  pack:    {0}  ({1:N0} bytes)" -f $packPath, $packBytes)
Write-Host ("  symbols: {0}" -f $symbolsPath)
Write-Host ("  changed: {0} files since last pack" -f $changed.Count)
Write-Host ""
Write-Host "Next: open HANDOFF_PACK.md, paste into new chat, then request fragments." -ForegroundColor Cyan
# patch_0.5.9b.ps1
# 0.5.9b - Full atomic rewrite of get-context.ps1 (no ParameterSets).
#   STEP 1: Backup.
#   STEP 2: Parse-check new content (no write if invalid).
#   STEP 3: WriteAllText full file (atomic).
#   STEP 4: Verify: file parses, Get-Command shows [string]$Exact, no -Anchor.
#   Final: CHANGELOG marker, summary.
# ASCII-only. Run via:
#   powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\accept-patch.ps1"

Write-Host "=== MiniCodex patch 0.5.9b STARTING ===" -ForegroundColor Cyan

$ErrorActionPreference = 'Stop'
$version     = '0.5.9b'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir    = Join-Path $projectRoot ('patches\' + $version)
$stamp       = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir   = Join-Path $projectRoot ('backups\' + $version + '_' + $stamp)
$logPath     = Join-Path $patchDir ('patch_' + $version + '.log')
$utf8NoBom   = [Text.UTF8Encoding]::new($false)

if (-not (Test-Path $projectRoot)) { throw "Project root not found: $projectRoot" }
New-Item -ItemType Directory -Force -Path $patchDir  | Out-Null
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null

function Log([string]$msg) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $msg
    Write-Host $line
    Add-Content -Path $logPath -Value $line -Encoding UTF8
}
function Assert([bool]$cond, [string]$msg) {
    if (-not $cond) { throw ("ASSERT FAILED: " + $msg) }
}

Log ("=== MiniCodex patch " + $version + " ===")

# ============ STEP 1: Backup ============
Log "STEP 1: Backup"
$target = Join-Path $projectRoot 'tools\get-context.ps1'
if (-not (Test-Path -LiteralPath $target)) { throw "Target not found: $target" }
$bak = Join-Path $backupDir 'tools\get-context.ps1'
New-Item -ItemType Directory -Force -Path (Split-Path $bak -Parent) | Out-Null
Copy-Item -LiteralPath $target -Destination $bak -Force
Log ("  backup: tools/get-context.ps1 (" + (Get-Item -LiteralPath $target).Length + " bytes)")

# ============ New file content ============
$newContent = @'
#requires -Version 5.1
<#
.SYNOPSIS
  Fragment retrieval from project files. One file per call.

.DESCRIPTION
  Three exclusive modes, selected by which of -Exact / -Symbol / -Probe is set:
    -Exact    exact string search, returns line number + N lines of context
    -Symbol   finds method/class signature + body (heuristic brace counting)
    -Probe    batch mode: for each anchor, prints count + first occurrence line

  Exit codes: 0 = OK, 2 = fail (no match, ambiguous, or usage error).

.PARAMETER File          Path to file (relative to ProjectRoot, or absolute)
.PARAMETER Exact         Exact string to search (mode -Exact)
.PARAMETER Symbol        Symbol name (mode -Symbol)
.PARAMETER Probe         Enable probe mode (mode -Probe)
.PARAMETER Before        Lines of context before match. Default 10
.PARAMETER After         Lines of context after match. Default 10
.PARAMETER MaxLines      Cap for -Symbol body. Default 80
.PARAMETER AnchorsPipe   Pipe-separated anchors for -Probe
.PARAMETER AnchorsFile   File with anchors (one per line) for -Probe
.PARAMETER Json          Output as JSON
.PARAMETER ProjectRoot   Project root. Default: D:\AI\MiniCodex

.EXAMPLE
  .\get-context.ps1 -File "src/.../LibraryViewModel.cs" -Exact "public class LibraryViewModel" -Before 5 -After 20

.EXAMPLE
  .\get-context.ps1 -File "src/.../LibraryViewModel.cs" -Symbol "LoadAsync"

.EXAMPLE
  .\get-context.ps1 -File "src/.../LibraryViewModel.cs" -Probe -AnchorsPipe "public ICommand|public async Task"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)]
    [string]$File,

    [string]$Exact = '',

    [string]$Symbol = '',

    [switch]$Probe,

    [int]$Before = 10,

    [int]$After = 10,

    [int]$MaxLines = 80,

    [string]$AnchorsPipe = '',

    [string]$AnchorsFile = '',

    [switch]$Json,

    [string]$ProjectRoot = 'D:\AI\MiniCodex'
)

$ErrorActionPreference = 'Stop'
$utf8NoBom = [Text.UTF8Encoding]::new($false)

# ---------- Runtime mode validation ----------
$modes = @()
if ($Exact) { $modes += 'Exact' }
if ($Symbol) { $modes += 'Symbol' }
if ($Probe) { $modes += 'Probe' }
if ($modes.Count -ne 1) {
    $modeList = if ($modes.Count -eq 0) { '(none)' } else { ($modes -join ', ') }
    Write-Host ("  ERR  specify exactly one mode: -Exact, -Symbol, -Probe (got: " + $modeList + ")") -ForegroundColor Red
    exit 2
}
$mode = $modes[0]

# ---------- Helpers ----------
function Write-Header([string]$m) { if (-not $Json) { Write-Host ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $m) -ForegroundColor Cyan } }
function Write-Info([string]$m)   { if (-not $Json) { Write-Host ("  " + $m) } }
function Write-Ok([string]$m)     { if (-not $Json) { Write-Host ("  OK   " + $m) -ForegroundColor Green } }
function Write-WarnMsg([string]$m){ if (-not $Json) { Write-Host ("  WARN " + $m) -ForegroundColor Yellow } }
function Write-ErrMsg([string]$m) { if (-not $Json) { Write-Host ("  ERR  " + $m) -ForegroundColor Red } }

function Resolve-ProjectFile([string]$path, [string]$root) {
    if ([IO.Path]::IsPathRooted($path)) { return $path }
    return (Join-Path $root ($path -replace '/', '\'))
}
function Get-FileSha([string]$path) {
    return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
}
function Find-AllMatches([string]$content, [string]$needle) {
    $results = @()
    $idx = 0
    while ($true) {
        $i = $content.IndexOf($needle, $idx, [StringComparison]::Ordinal)
        if ($i -lt 0) { break }
        $lineNum = ($content.Substring(0, $i) -split "`n").Count
        $results += [pscustomobject]@{ Index = $i; Line = $lineNum }
        $idx = $i + $needle.Length
        if ($idx -ge $content.Length) { break }
    }
    return ,$results
}
function Get-LineSlice([string[]]$allLines, [int]$startLine, [int]$endLine) {
    $s = [Math]::Max(0, $startLine - 1)
    $e = [Math]::Min($allLines.Count - 1, $endLine - 1)
    $out = @()
    for ($i = $s; $i -le $e; $i++) { $out += ('{0,5}| {1}' -f ($i+1), $allLines[$i]) }
    return $out
}
function Find-SymbolMatches([string]$content, [string]$symbolName) {
    $allLines = $content -split "`r?`n"
    $symbolMatches = @()
    $wordBoundary = '(?<![\w])' + [regex]::Escape($symbolName) + '(?![\w])'
    for ($i = 0; $i -lt $allLines.Count; $i++) {
        $trim = $allLines[$i].Trim()
        if ($trim.StartsWith('//') -or $trim.StartsWith('*')) { continue }
        if ($trim -match $wordBoundary) {
            if ($trim -match '\b(class|interface|record|struct|enum|void|Task|async|public|private|protected|internal|static|override|virtual|abstract|readonly|get|set)\b' -or
                $trim -match ('\b' + [regex]::Escape($symbolName) + '\s*\(') -or
                $trim -match ('\b' + [regex]::Escape($symbolName) + '\s*[{=]')) {
                $symbolMatches += [pscustomobject]@{ Line = ($i + 1); Text = $allLines[$i] }
            }
        }
    }
    return ,$symbolMatches
}
function Find-MethodBody([string[]]$allLines, [int]$sigLine, [int]$maxLines) {
    $startIdx = $sigLine - 1
    $openIdx = -1
    for ($i = $startIdx; $i -lt [Math]::Min($startIdx + 3, $allLines.Count); $i++) {
        if ($allLines[$i] -match '\{') { $openIdx = $i; break }
    }
    if ($openIdx -lt 0) {
        $endIdx = [Math]::Min($startIdx + $maxLines - 1, $allLines.Count - 1)
        return @{ Start = $sigLine; End = ($endIdx + 1); Lines = $allLines[$startIdx..$endIdx]; HasBody = $false }
    }
    $depth = 0; $started = $false; $endIdx = -1
    for ($i = $openIdx; $i -lt $allLines.Count; $i++) {
        $clean = $allLines[$i] -replace '"[^"]*"', '""' -replace "'[^']*'", "''"
        $clean = $clean -replace '//.*$', ''
        $opens = ([regex]::Matches($clean, '\{')).Count
        $closes = ([regex]::Matches($clean, '\}')).Count
        $depth += $opens
        if ($opens -gt 0) { $started = $true }
        $depth -= $closes
        if ($started -and $depth -le 0) { $endIdx = $i; break }
        if (($i - $startIdx) -gt $maxLines * 2) { $endIdx = $i; break }
    }
    if ($endIdx -lt 0) { $endIdx = [Math]::Min($startIdx + $maxLines - 1, $allLines.Count - 1) }
    $endIdx = [Math]::Min($endIdx, $startIdx + $maxLines - 1)
    return @{ Start = $sigLine; End = ($endIdx + 1); Lines = $allLines[$startIdx..$endIdx]; HasBody = $true }
}

# ---------- Main ----------
$resolved = Resolve-ProjectFile $File $ProjectRoot
if (-not (Test-Path -LiteralPath $resolved)) {
    Write-ErrMsg ("File not found: " + $resolved)
    if ($Json) { Write-Output (@{ error = "file_not_found"; path = $resolved } | ConvertTo-Json -Compress) }
    exit 2
}
$content = [IO.File]::ReadAllText($resolved, $utf8NoBom)
$lines = $content -split "`r?`n"
$sha = Get-FileSha $resolved
$size = (Get-Item -LiteralPath $resolved).Length
$relPath = $resolved.Substring($ProjectRoot.Length).TrimStart('\','/') -replace '\\','/'

# ---------- PROBE ----------
if ($mode -eq 'Probe') {
    $list = @()
    if ($AnchorsPipe) { $list += ($AnchorsPipe -split '\|') | ForEach-Object { $_.Trim() } | Where-Object { $_ } }
    if ($AnchorsFile) {
        if (-not (Test-Path -LiteralPath $AnchorsFile)) { Write-ErrMsg ("AnchorsFile not found: " + $AnchorsFile); exit 2 }
        $list += [IO.File]::ReadAllLines($AnchorsFile, $utf8NoBom) | Where-Object { $_ -and $_.Trim() -ne '' }
    }
    if ($list.Count -eq 0) { Write-ErrMsg "Probe mode requires -AnchorsPipe or -AnchorsFile"; exit 2 }

    $probeResults = @()
    $allUnique = $true
    foreach ($a in $list) {
        $m = Find-AllMatches $content $a
        $firstLine = $null
        if ($m.Count -gt 0) { $firstLine = $m[0].Line }
        $status = 'OK'
        if ($m.Count -eq 0) { $status = 'MISSING'; $allUnique = $false }
        elseif ($m.Count -gt 1) { $status = 'AMBIGUOUS'; $allUnique = $false }
        $probeResults += [pscustomobject]@{ Anchor = $a; Count = $m.Count; FirstLine = $firstLine; Status = $status }
    }

    if ($Json) {
        $out = @{ file = $relPath; sha256 = $sha; mode = 'probe'; results = $probeResults; allUnique = $allUnique }
        Write-Output ($out | ConvertTo-Json -Depth 5)
    } else {
        Write-Header ("PROBE: " + $relPath)
        Write-Info ("SHA256: " + $sha.Substring(0,16) + "... | " + $lines.Count + " lines | " + ("{0:N1}" -f ($size/1024)) + " KB")
        $i = 0
        foreach ($r in $probeResults) {
            $i++
            $short = $r.Anchor
            if ($short.Length -gt 60) { $short = $short.Substring(0,57) + "..." }
            $lineInfo = 'line=-'
            if ($r.FirstLine) { $lineInfo = 'line=' + [string]$r.FirstLine }
            $color = 'Red'
            if ($r.Status -eq 'OK') { $color = 'Green' }
            elseif ($r.Status -eq 'AMBIGUOUS') { $color = 'Yellow' }
            Write-Host ('  [{0}] count={1,-3} {2,-15} "{3}"' -f $i, $r.Count, $lineInfo, $short) -ForegroundColor $color
        }
        Write-Host ""
        if ($allUnique) {
            Write-Ok ("all " + $list.Count + " anchors unique")
        } else {
            $badResults = @($probeResults | Where-Object { $_.Status -ne 'OK' })
            Write-ErrMsg ('{0}/{1} anchors not unique' -f $badResults.Count, $list.Count)
        }
    }
    if ($allUnique) { exit 0 } else { exit 2 }
}

# ---------- EXACT ----------
if ($mode -eq 'Exact') {
    $m = Find-AllMatches $content $Exact
    if ($m.Count -eq 0) {
        $hints = @()
        $firstWord = ($Exact -split '\s+')[0]
        $lastWord  = ($Exact -split '\s+')[-1]
        foreach ($probeWord in @($firstWord, $lastWord)) {
            if ($probeWord.Length -lt 3) { continue }
            $h = Find-AllMatches $content $probeWord
            foreach ($hh in ($h | Select-Object -First 3)) {
                if ($hints.Count -ge 5) { break }
                $hints += ('  line {0}: {1}' -f $hh.Line, $lines[$hh.Line - 1].Trim())
            }
            if ($hints.Count -ge 5) { break }
        }
        if ($Json) {
            $out = @{ file = $relPath; sha256 = $sha; mode = 'exact'; exact = $Exact; count = 0; matches = @(); hints = $hints }
            Write-Output ($out | ConvertTo-Json -Depth 5)
        } else {
            Write-Header ("EXACT: " + $relPath)
            Write-ErrMsg ('anchor "' + $Exact + '" matched 0 times')
            if ($hints.Count -gt 0) {
                Write-Info ("near-miss lines:")
                foreach ($h in $hints) { Write-Host $h -ForegroundColor DarkGray }
            } else {
                Write-Info "no near-miss lines. Try -Symbol mode."
            }
        }
        exit 2
    }
    $matchData = @()
    foreach ($hit in $m) {
        $ctx = Get-LineSlice $lines ($hit.Line - $Before) ($hit.Line + $After)
        $matchData += [pscustomobject]@{ Line = $hit.Line; Context = $ctx }
    }
    if ($Json) {
        $out = @{ file = $relPath; sha256 = $sha; mode = 'exact'; exact = $Exact; count = $m.Count; matches = $matchData }
        Write-Output ($out | ConvertTo-Json -Depth 5)
    } else {
        Write-Header ("EXACT: " + $relPath)
        Write-Info ("SHA256: " + $sha.Substring(0,16) + "... | " + $lines.Count + " lines | " + ("{0:N1}" -f ($size/1024)) + " KB")
        Write-Info ('anchor: "' + $Exact + '"')
        Write-Info ("count: " + $m.Count)
        foreach ($md in $matchData) {
            Write-Host ""
            Write-Host ("--- match at line " + $md.Line + " ---") -ForegroundColor Yellow
            foreach ($l in $md.Context) { Write-Host $l }
        }
    }
    exit 0
}

# ---------- SYMBOL ----------
if ($mode -eq 'Symbol') {
    $m = Find-SymbolMatches $content $Symbol
    if ($m.Count -eq 0) {
        if ($Json) {
            $out = @{ file = $relPath; sha256 = $sha; mode = 'symbol'; symbol = $Symbol; count = 0; matches = @() }
            Write-Output ($out | ConvertTo-Json -Depth 5)
        } else {
            Write-Header ("SYMBOL: " + $relPath)
            Write-ErrMsg ('symbol "' + $Symbol + '" not found')
        }
        exit 2
    }
    $matchData = @()
    foreach ($hit in $m) {
        $body = Find-MethodBody $lines $hit.Line $MaxLines
        $matchData += [pscustomobject]@{
            StartLine = $body.Start; EndLine = $body.End
            Signature = $hit.Text.Trim(); HasBody = $body.HasBody; Body = $body.Lines
        }
    }
    if ($Json) {
        $out = @{ file = $relPath; sha256 = $sha; mode = 'symbol'; symbol = $Symbol; count = $m.Count; matches = $matchData }
        Write-Output ($out | ConvertTo-Json -Depth 5)
    } else {
        Write-Header ("SYMBOL: " + $relPath)
        Write-Info ("SHA256: " + $sha.Substring(0,16) + "... | " + $lines.Count + " lines | " + ("{0:N1}" -f ($size/1024)) + " KB")
        Write-Info ("symbol: " + $Symbol + " | matches: " + $m.Count)
        foreach ($md in $matchData) {
            $bodyNote = ''
            if (-not $md.HasBody) { $bodyNote = ', no body' }
            Write-Host ""
            Write-Host ('--- match: lines {0}-{1} ({2} lines{3}) ---' -f $md.StartLine, $md.EndLine, ($md.EndLine - $md.StartLine + 1), $bodyNote) -ForegroundColor Yellow
            $offset = $md.StartLine - 1
            for ($i = 0; $i -lt $md.Body.Count; $i++) {
                Write-Host ('{0,5}| {1}' -f ($offset + $i + 1), $md.Body[$i])
            }
        }
    }
    exit 0
}
'@

# ============ STEP 2: Parse-check new content ============
Log "STEP 2: Parse-check"
$tokens = $null
$parseErrors = $null
[void][System.Management.Automation.Language.Parser]::ParseInput($newContent, [ref]$tokens, [ref]$parseErrors)
Assert ($null -eq $parseErrors -or $parseErrors.Count -eq 0) ("new content has " + $(if ($parseErrors) { $parseErrors.Count } else { 0 }) + " parse errors: " + ($parseErrors[0].Message))
Log ("  new content parses OK (" + $newContent.Length + " chars)")

# ============ STEP 3: Write ============
Log "STEP 3: Write file (atomic)"
[IO.File]::WriteAllText($target, $newContent, $utf8NoBom)
$readBack = [IO.File]::ReadAllText($target, $utf8NoBom)
Assert ($readBack.Length -eq $newContent.Length) ("read-back length mismatch: " + $readBack.Length + " vs " + $newContent.Length)
Log ("  wrote: " + (Get-Item -LiteralPath $target).Length + " bytes")

# ============ STEP 4: Verify params via Get-Command ============
Log "STEP 4: Verify param binding"
$cmd = Get-Command $target
Assert ($cmd.Parameters.ContainsKey('Exact'))                          "verify: -Exact param missing"
Assert ($cmd.Parameters['Exact'].ParameterType -eq [string])          "verify: -Exact not [string]"
Assert ($cmd.Parameters.ContainsKey('Symbol'))                         "verify: -Symbol missing"
Assert ($cmd.Parameters.ContainsKey('Probe'))                          "verify: -Probe missing"
Assert ($cmd.Parameters['Probe'].ParameterType -eq [System.Management.Automation.SwitchParameter]) "verify: -Probe not [switch]"
Assert ($cmd.Parameters.ContainsKey('AnchorsPipe'))                    "verify: -AnchorsPipe missing"
Assert ($cmd.Parameters.ContainsKey('AnchorsFile'))                    "verify: -AnchorsFile missing"
Assert (-not $cmd.Parameters.ContainsKey('Anchor'))                    "verify: -Anchor still present (should be removed)"
Assert (-not $cmd.Parameters.ContainsKey('Anchors'))                   "verify: -Anchors still present (should be removed)"
Log ("  Get-Command OK: Exact=[string], Probe=[switch], no -Anchor/-Anchors")

# ============ Final: CHANGELOG ============
Log "Final: CHANGELOG"
$clPath = Join-Path $projectRoot 'CHANGELOG.md'
$marker = "<!-- patch " + $version + " applied -->"
if (Test-Path -LiteralPath $clPath) {
    $cl = [IO.File]::ReadAllText($clPath, $utf8NoBom)
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG marker already present - skipping"
    } else {
        $entry = "`r`n## " + $version + " - get-context.ps1 full rewrite`r`n`r`n- Full atomic rewrite (WriteAllText, not Replace-Exact chains)." + "`r`n- Removed all ParameterSets: -Anchor/-Anchors/-AnchorsPipe/-AnchorsFile ambiguity eliminated." + "`r`n- Single param block: -Exact [string], -Symbol [string], -Probe [switch]. Mode checked at runtime." + "`r`n- All PS 5.1 prefix-matching and Mandatory-binding quirks avoided." + "`r`n- Fixes: 0.5.9a.2, 0.5.9a.2.1, 0.5.9a.2.2, 0.5.9a.2.3 (all superseded by this rewrite)." + "`r`n" + $marker + "`r`n"
        [IO.File]::AppendAllText($clPath, $entry, $utf8NoBom)
        Log "  CHANGELOG appended"
    }
}

Log ("=== Patch " + $version + " applied ===")
Log ("Backup: " + $backupDir)
Write-Host ""
Write-Host ("Done. Backup: " + $backupDir) -ForegroundColor Green
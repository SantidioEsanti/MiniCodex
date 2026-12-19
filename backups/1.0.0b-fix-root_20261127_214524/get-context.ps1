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
.PARAMETER ProjectRoot   Project root. Default: auto-detect (parent of tools/).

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

    [string]$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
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
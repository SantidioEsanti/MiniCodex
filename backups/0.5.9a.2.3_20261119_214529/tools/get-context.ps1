#requires -Version 5.1
<#
.SYNOPSIS
  Fragment retrieval from project files. One file per call.

.DESCRIPTION
  Three modes:
    -Anchor   exact string search, returns line number + N lines of context
    -Symbol   finds method/class signature + body (heuristic: brace counting)
    -Probe    batch mode: for each anchor, prints count + first occurrence line, no body

  Exit codes: 0 = OK, 2 = fail (no match, or ambiguous in probe mode).

.PARAMETER File          Path to file (relative to ProjectRoot, or absolute)
.PARAMETER Anchor        Exact string to search (for -Anchor and -Probe modes)
.PARAMETER Symbol        Symbol name (for -Symbol mode)
.PARAMETER Before        Lines of context before anchor. Default 10
.PARAMETER After         Lines of context after anchor. Default 10
.PARAMETER MaxLines      Cap for -Symbol body. Default 80
.PARAMETER Probe         Probe mode: no body, just count + first line
.PARAMETER Anchors       Array of anchors for -Probe
.PARAMETER AnchorsFile   File with anchors (one per line) for -Probe
.PARAMETER Json          Output as JSON
.PARAMETER ProjectRoot   Project root. Default: D:\AI\MiniCodex

.EXAMPLE
  .\get-context.ps1 -File "src/.../LibraryViewModel.cs" -Anchor "public async Task SaveAsync()" -Before 5 -After 20

.EXAMPLE
  .\get-context.ps1 -File "src/.../LibraryViewModel.cs" -Symbol "SaveAsync"

.EXAMPLE
  .\get-context.ps1 -File "src/.../LibraryViewModel.cs" -Probe -Anchors @("public async Task SaveAsync()", "private void ResetFilter()")

.EXAMPLE
  .\get-context.ps1 -File "lang/en.json" -Probe -AnchorsFile "tools/anchors.txt"
#>
[CmdletBinding(DefaultParameterSetName = 'Anchor')]
param(
    [Parameter(Mandatory=$true)]
    [string]$File,

    [Parameter(Mandatory=$true, ParameterSetName='Anchor')]
    [string]$Anchor,

    [Parameter(Mandatory=$true, ParameterSetName='Symbol')]
    [string]$Symbol,

    [Parameter(Mandatory=$true, ParameterSetName='Probe')]
    [switch]$Probe,

    [Parameter(ParameterSetName='Anchor')]
    [Parameter(ParameterSetName='Symbol')]
    [int]$Before = 10,

    [Parameter(ParameterSetName='Anchor')]
    [Parameter(ParameterSetName='Symbol')]
    [int]$After = 10,

    [Parameter(ParameterSetName='Symbol')]
    [int]$MaxLines = 80,

    [Parameter(ParameterSetName='Probe')]
    [string[]]$Anchors,

    [Parameter(ParameterSetName='Probe')]
    [string]$AnchorsPipe,

    [Parameter(ParameterSetName='Probe')]
    [string]$AnchorsFile,

    [switch]$Json,

    [string]$ProjectRoot = 'D:\AI\MiniCodex'
)

$ErrorActionPreference = 'Stop'
$utf8NoBom = [Text.UTF8Encoding]::new($false)

function Write-Header([string]$m) { if (-not $Json) { Write-Host ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $m) -ForegroundColor Cyan } }
function Write-Info([string]$m)   { if (-not $Json) { Write-Host ("  " + $m) } }
function Write-Ok([string]$m)     { if (-not $Json) { Write-Host ("  OK   " + $m) -ForegroundColor Green } }
function Write-Warn([string]$m)   { if (-not $Json) { Write-Host ("  WARN " + $m) -ForegroundColor Yellow } }
function Write-Err([string]$m)    { if (-not $Json) { Write-Host ("  ERR  " + $m) -ForegroundColor Red } }
function Stop-Fail([string]$m) {
    Write-Err $m
    if ($Json) { Write-Output (@{ error = $m } | ConvertTo-Json -Compress) }
    exit 2
}

function Resolve-ProjectFile([string]$path, [string]$root) {
    if ([IO.Path]::IsPathRooted($path)) { return $path }
    return (Join-Path $root ($path -replace '/', '\'))
}

function Get-Sha256([string]$path) {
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

function Get-LineSlice([string[]]$lines, [int]$startLine, [int]$endLine) {
    $s = [Math]::Max(0, $startLine - 1)
    $e = [Math]::Min($lines.Count - 1, $endLine - 1)
    $out = @()
    for ($i = $s; $i -le $e; $i++) {
        $out += ('{0,5}| {1}' -f ($i+1), $lines[$i])
    }
    return $out
}

function Find-SymbolMatches([string]$content, [string]$symbolName) {
    # signature patterns for C#: method, property, class
    # match lines that contain the symbol name as identifier followed by (, or {, or = (property)
    $lines = $content -split "`r?`n"
    $symbolMatches = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $trim = $lines[$i].Trim()
        if ($trim.StartsWith('//') -or $trim.StartsWith('*')) { continue }
        # word boundary match for the symbol name
        $wordBoundary = '(?<![\w])' + [regex]::Escape($symbolName) + '(?![\w])'
        if ($trim -match $wordBoundary) {
            # filter: must look like a declaration or a call
            if ($trim -match '\b(class|interface|record|struct|enum|void|Task|async|public|private|protected|internal|static|override|virtual|abstract|readonly|get|set)\b' -or
                $trim -match ('\b' + [regex]::Escape($symbolName) + '\s*\(') -or
                $trim -match ('\b' + [regex]::Escape($symbolName) + '\s*[{=]')) {
                $symbolMatches += [pscustomobject]@{ Line = ($i + 1); Text = $lines[$i]; Raw = $lines }
            }
        }
    }
    return ,$symbolMatches
}

function Find-MethodBody([string[]]$lines, [int]$sigLine, [int]$maxLines) {
    # sigLine is 1-based, points to signature line
    # find '{' from sigLine onwards
    $startIdx = $sigLine - 1
    $openIdx = -1
    for ($i = $startIdx; $i -lt [Math]::Min($startIdx + 3, $lines.Count); $i++) {
        if ($lines[$i] -match '\{') { $openIdx = $i; break }
    }
    if ($openIdx -lt 0) {
        # no body: return signature + a few lines
        $endIdx = [Math]::Min($startIdx + $maxLines - 1, $lines.Count - 1)
        return @{ Start = $sigLine; End = ($endIdx + 1); Lines = $lines[$startIdx..$endIdx]; HasBody = $false }
    }
    # count braces with heuristic (ignore strings and // comments)
    $depth = 0
    $started = $false
    $endIdx = -1
    for ($i = $openIdx; $i -lt $lines.Count; $i++) {
        $raw = $lines[$i]
        # remove string literals (approximate)
        $clean = $raw -replace '"[^"]*"', '""' -replace "'[^']*'", "''"
        # remove // comment portion
        $clean = $clean -replace '//.*$', ''
        $opens = ([regex]::Matches($clean, '\{')).Count
        $closes = ([regex]::Matches($clean, '\}')).Count
        $depth += $opens
        if ($opens -gt 0) { $started = $true }
        $depth -= $closes
        if ($started -and $depth -le 0) { $endIdx = $i; break }
        if (($i - $startIdx) -gt $maxLines * 2) { $endIdx = $i; break }  # safety
    }
    if ($endIdx -lt 0) { $endIdx = [Math]::Min($startIdx + $maxLines - 1, $lines.Count - 1) }
    $endIdx = [Math]::Min($endIdx, $startIdx + $maxLines - 1)
    return @{ Start = $sigLine; End = ($endIdx + 1); Lines = $lines[$startIdx..$endIdx]; HasBody = $true }
}

# ============ Main ============

$resolved = Resolve-ProjectFile $File $ProjectRoot
if (-not (Test-Path -LiteralPath $resolved)) {
    Stop-Fail ("File not found: " + $resolved)
}
$content = [IO.File]::ReadAllText($resolved, $utf8NoBom)
$lines = $content -split "`r?`n"
$sha = Get-Sha256 $resolved
$size = (Get-Item -LiteralPath $resolved).Length
$relPath = $resolved.Substring($ProjectRoot.Length).TrimStart('\','/') -replace '\\','/'

# ---------- PROBE mode ----------
if ($Probe) {
    $list = @()
    if ($Anchors) { $list += $Anchors }
    if ($AnchorsPipe) {
        $list += ($AnchorsPipe -split '\|') | ForEach-Object { $_.Trim() } | Where-Object { $_ }
    }
    if ($AnchorsFile) {
        if (-not (Test-Path -LiteralPath $AnchorsFile)) { Stop-Fail ("AnchorsFile not found: " + $AnchorsFile) }
        $list += [IO.File]::ReadAllLines($AnchorsFile, $utf8NoBom) | Where-Object { $_ -and $_.Trim() -ne '' }
    }
    if ($list.Count -eq 0) { Stop-Fail "Probe mode requires -Anchors (direct call), -AnchorsPipe (pipe-separated), or -AnchorsFile" }

    $probeResults = @()
    $allUnique = $true
    foreach ($a in $list) {
        $m = Find-AllMatches $content $a
        $firstLine = if ($m.Count -gt 0) { $m[0].Line } else { $null }
        $status = if ($m.Count -eq 1) { 'OK' } elseif ($m.Count -eq 0) { 'MISSING' } else { 'AMBIGUOUS' }
        if ($status -ne 'OK') { $allUnique = $false }
        $probeResults += [pscustomobject]@{ Anchor = $a; Count = $m.Count; FirstLine = $firstLine; Status = $status }
    }

    if ($Json) {
        $out = @{
            file = $relPath
            sha256 = $sha
            mode = 'probe'
            results = $probeResults
            allUnique = $allUnique
        }
        Write-Output ($out | ConvertTo-Json -Depth 5)
    } else {
        Write-Header ("PROBE: " + $relPath)
        Write-Info ("SHA256: " + $sha.Substring(0,16) + "... | " + $lines.Count + " lines | " + ("{0:N1}" -f ($size/1024)) + " KB")
        $i = 0
        foreach ($r in $probeResults) {
            $i++
            $short = if ($r.Anchor.Length -gt 60) { $r.Anchor.Substring(0,57) + "..." } else { $r.Anchor }
            $lineInfo = 'line=-'
            if ($r.FirstLine) { $lineInfo = 'line=' + [string]$r.FirstLine }
            $color = 'Red'
            if ($r.Status -eq 'OK') { $color = 'Green' }
            elseif ($r.Status -eq 'AMBIGUOUS') { $color = 'Yellow' }
            $lineStr = '  [{0}] count={1,-3} {2,-15} "{3}"' -f $i, $r.Count, $lineInfo, $short
            Write-Host $lineStr -ForegroundColor $color
        }
        Write-Host ""
        if ($allUnique) {
            Write-Ok ("all " + $list.Count + " anchors unique")
        } else {
            $badResults = @($probeResults | Where-Object { $_.Status -ne 'OK' })
            $badCount = $badResults.Count
            $errMsg = '{0}/{1} anchors not unique' -f $badCount, $list.Count
            Write-Err $errMsg
        }
    }
    if ($allUnique) { exit 0 } else { exit 2 }
}

# ---------- ANCHOR mode ----------
if ($PSCmdlet.ParameterSetName -eq 'Anchor') {
    $m = Find-AllMatches $content $Anchor
    if ($m.Count -eq 0) {
        $hints = @()
        $firstWord = ($Anchor -split '\s+')[0]
        $lastWord  = ($Anchor -split '\s+')[-1]
        foreach ($probe in @($firstWord, $lastWord)) {
            if ($probe.Length -lt 3) { continue }
            $h = Find-AllMatches $content $probe
            foreach ($hh in ($h | Select-Object -First 3)) {
                if ($hints.Count -ge 5) { break }
                $hints += ('  line {0}: {1}' -f $hh.Line, $lines[$hh.Line - 1].Trim())
            }
            if ($hints.Count -ge 5) { break }
        }
        if ($Json) {
            $out = @{ file = $relPath; sha256 = $sha; mode = 'anchor'; anchor = $Anchor; count = 0; matches = @(); hints = $hints }
            Write-Output ($out | ConvertTo-Json -Depth 5)
        } else {
            Write-Header ("ANCHOR: " + $relPath)
            Write-Err ('anchor "' + $Anchor + '" matched 0 times')
            if ($hints.Count -gt 0) {
                Write-Info ("near-miss lines (search by words '" + $firstWord + "' / '" + $lastWord + "'):")
                foreach ($h in $hints) { Write-Host $h -ForegroundColor DarkGray }
            } else {
                Write-Info "no near-miss lines found. Try -Symbol mode."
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
        $out = @{
            file = $relPath; sha256 = $sha; mode = 'anchor'
            anchor = $Anchor; count = $m.Count; matches = $matchData
        }
        Write-Output ($out | ConvertTo-Json -Depth 5)
    } else {
        Write-Header ("ANCHOR: " + $relPath)
        Write-Info ("SHA256: " + $sha.Substring(0,16) + "... | " + $lines.Count + " lines | " + ("{0:N1}" -f ($size/1024)) + " KB")
        Write-Info ('anchor: "' + $Anchor + '"')
        Write-Info ("count: " + $m.Count)
        foreach ($md in $matchData) {
            Write-Host ""
            Write-Host ("--- match at line " + $md.Line + " ---") -ForegroundColor Yellow
            foreach ($l in $md.Context) { Write-Host $l }
        }
    }
    if ($m.Count -eq 1) { exit 0 } else { exit 0 }
}

# ---------- SYMBOL mode ----------
if ($PSCmdlet.ParameterSetName -eq 'Symbol') {
    $m = Find-SymbolMatches $content $Symbol
    if ($m.Count -eq 0) {
        if ($Json) {
            $out = @{ file = $relPath; sha256 = $sha; mode = 'symbol'; symbol = $Symbol; count = 0; matches = @() }
            Write-Output ($out | ConvertTo-Json -Depth 5)
        } else {
            Write-Header ("SYMBOL: " + $relPath)
            Write-Err ('symbol "' + $Symbol + '" not found')
        }
        exit 2
    }

    $matchData = @()
    foreach ($hit in $m) {
        $body = Find-MethodBody $lines $hit.Line $MaxLines
        $matchData += [pscustomobject]@{
            StartLine = $body.Start
            EndLine   = $body.End
            Signature = $hit.Text.Trim()
            HasBody   = $body.HasBody
            Body      = $body.Lines
        }
    }

    if ($Json) {
        $out = @{
            file = $relPath; sha256 = $sha; mode = 'symbol'
            symbol = $Symbol; count = $m.Count; matches = $matchData
        }
        Write-Output ($out | ConvertTo-Json -Depth 5)
    } else {
        Write-Header ("SYMBOL: " + $relPath)
        Write-Info ("SHA256: " + $sha.Substring(0,16) + "... | " + $lines.Count + " lines | " + ("{0:N1}" -f ($size/1024)) + " KB")
        Write-Info ("symbol: " + $Symbol + " | matches: " + $m.Count)
        foreach ($md in $matchData) {
            Write-Host ""
            $bodyNote = ''
            if (-not $md.HasBody) { $bodyNote = ', no body' }
            $matchHeader = '--- match: lines {0}-{1} ({2} lines{3}) ---' -f $md.StartLine, $md.EndLine, ($md.EndLine - $md.StartLine + 1), $bodyNote
            Write-Host $matchHeader -ForegroundColor Yellow
            $offset = $md.StartLine - 1
            for ($i = 0; $i -lt $md.Body.Count; $i++) {
                Write-Host ('{0,5}| {1}' -f ($offset + $i + 1), $md.Body[$i])
            }
        }
    }
    exit 0
}
#requires -Version 5.1
<#
.SYNOPSIS
    Clipboard-based patch runner. Reads a .ps1 patch from clipboard,
    validates it, derives target folder from $version inside the patch
    (NEVER from user input), writes file, verifies write, runs patch,
    copies last N log lines back to clipboard.

.PARAMETER PreviewOnly   Validate and preview only. Do not write, do not run.
                         Note: -PreviewOnly does NOT update clipboard (patch not run).
.PARAMETER NoRun         Write file but do not run the patch.
.PARAMETER Yes           Skip interactive confirmations.
.PARAMETER TailLines     Lines to copy back to clipboard. Default 80.
.PARAMETER ProjectRoot   Project root. Default: auto-detect (parent of tools/).
.PARAMETER SkipAlreadyApplied  Exit 0 if CHANGELOG has marker for version.
.PARAMETER NoClipboard   Do not touch clipboard; print tail to console only.
.PARAMETER CreateRoot    Create ProjectRoot if missing (for temp tests). Default: fail.

.EXAMPLE
    # Copy patch text from chat (Ctrl+C), then:
    powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\accept-patch.ps1"
#>
[CmdletBinding()]
param(
    [switch]$PreviewOnly,
    [switch]$NoRun,
    [switch]$Yes,
    [int]$TailLines = 80,
    [string]$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [switch]$SkipAlreadyApplied,
    [switch]$NoClipboard,
    [switch]$CreateRoot
)

$ErrorActionPreference = 'Stop'
$utf8NoBom = [Text.UTF8Encoding]::new($false)

function Write-Step([string]$m) { Write-Host ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $m) -ForegroundColor Cyan }
function Write-Ok([string]$m)   { Write-Host ("  OK   {0}" -f $m) -ForegroundColor Green }
function Write-Warn([string]$m) { Write-Host ("  WARN {0}" -f $m) -ForegroundColor Yellow }
function Write-Err([string]$m)  { Write-Host ("  ERR  {0}" -f $m) -ForegroundColor Red }
function Fail([string]$m) {
    Write-Err $m
    if ($script:raw -and $script:raw.Length -gt 0) {
        $snip = $script:raw.Substring(0, [Math]::Min(140, $script:raw.Length)) -replace "`r?`n", ' \n '
        Write-Host ("  Clipboard head: {0}" -f $snip) -ForegroundColor DarkGray
    }
    Write-Host ""
    Write-Host "Aborted. Nothing was written." -ForegroundColor Red
    exit 2
}

if ($TailLines -lt 1) { Fail "-TailLines must be >= 1" }

# ---------- STEP 1: read clipboard ----------
Write-Step "STEP 1: Read clipboard"
$raw = $null
try { $raw = Get-Clipboard -Raw } catch { Fail ("Get-Clipboard failed: " + $_.Exception.Message) }
if ([string]::IsNullOrWhiteSpace($raw)) { Fail "Clipboard is empty. Copy the .ps1 patch text first (Ctrl+C in chat)." }
$raw = $raw -replace "`r`n", "`n"
Write-Ok ("clipboard: {0} chars, {1} lines" -f $raw.Length, (($raw -split "`n").Count))

# ---------- STEP 2: sanitize ----------
Write-Step "STEP 2: Sanitize"
$content = $raw
if ($content -match '^\s*```[a-zA-Z0-9]*\s*\n') {
    $content = $content -replace '^\s*```[a-zA-Z0-9]*\s*\n', ''
    Write-Ok "stripped leading markdown fence"
}
if ($content -match '\n\s*```\s*$') {
    $content = $content -replace '\n\s*```\s*$', ''
    Write-Ok "stripped trailing markdown fence"
}
$content = $content.TrimStart("`n")
$content = $content -replace "`r?`n", "`r`n"

# ---------- STEP 3: validate ----------
Write-Step "STEP 3: Validate"

# 3a version FIRST (case-insensitive: $version or $Version)
$vm = [regex]::Match($content, '\$version\s*=\s*[''"]([^''"]+)[''"]', [Text.RegularExpressions.RegexOptions]::IgnoreCase)
if (-not $vm.Success) {
    Fail "No `$version = '...' (or `$Version = '...') found in clipboard."
}
$version = $vm.Groups[1].Value.Trim()
if ($version -notmatch '^[0-9]+\.[0-9]+[0-9a-zA-Z._-]*$') {
    Fail ("Version '{0}' does not look like MAJOR.MINOR[...]." -f $version)
}
Write-Ok "version: $version"

# 3b ErrorActionPreference
if ($content -notmatch "(?i)\`$ErrorActionPreference\s*=\s*'Stop'") {
    Fail "Missing `$ErrorActionPreference = 'Stop'."
}
Write-Ok "ErrorActionPreference = Stop"

# 3c ascii-only
$nonAscii = [regex]::Matches($content, '[^\x00-\x7F]')
if ($nonAscii.Count -gt 0) {
    $i0 = $nonAscii[0].Index
    $s = $content.Substring([Math]::Max(0, $i0 - 30), [Math]::Min(90, $content.Length - [Math]::Max(0, $i0 - 30)))
    Fail ("{0} non-ASCII char(s); first near: ...{1}..." -f $nonAscii.Count, $s)
}
Write-Ok "ASCII-only"

# 3d no triple backticks
if ($content -match '```') {
    $i0 = $content.IndexOf('```')
    $s = $content.Substring([Math]::Max(0, $i0 - 30), [Math]::Min(90, $content.Length - [Math]::Max(0, $i0 - 30)))
    Fail ("Triple backtick inside patch near: ...{0}..." -f $s)
}
Write-Ok "no markdown fences inside"

# 3e here-string closers at column 0
$hc = [regex]::Matches($content, '\r\n([ \t]+)[''"]@')
if ($hc.Count -gt 0) {
    Fail ("{0} here-string closer(s) with leading indent. Closers must be at column 0." -f $hc.Count)
}
Write-Ok "here-string closers at column 0"

# 3f size sanity
$byteLen = $utf8NoBom.GetByteCount($content)
if ($byteLen -lt 1500) {
    Fail ("Patch is only {0} bytes (expected >=1500). Possible truncation." -f $byteLen)
}
Write-Ok ("size: {0} bytes, {1} lines" -f $byteLen, (($content -split "`r`n").Count))

# 3g banner - WEAK signal, warn only (legacy patches may differ)
$first40 = (($content -split "`r`n") | Where-Object { $_ -match '\S' } | Select-Object -First 40) -join "`n"
if ($first40 -match '(?i)mini\s*codex.*patch|patch.*mini\s*codex|===\s*patch|patch\s*[0-9]+\.[0-9]+') {
    Write-Ok "banner present"
} else {
    $firstLine = (($content -split "`r`n") | Where-Object { $_ -match '\S' } | Select-Object -First 1)
    Write-Warn ("banner not recognized (first line: {0}) - continuing" -f $firstLine)
}

# ---------- STEP 4: target path ----------
Write-Step "STEP 4: Target path"
$patchDir  = Join-Path $ProjectRoot ('patches\' + $version)
$patchFile = Join-Path $patchDir ('patch_' + $version + '.ps1')
$logFile   = Join-Path $patchDir ('patch_' + $version + '.log')
$logLegacy = Join-Path $patchDir 'patch.log'
$metaFile  = Join-Path $patchDir ('patch_' + $version + '.meta.json')
if (-not (Test-Path $ProjectRoot)) {
    if ($CreateRoot) {
        Write-Warn ("project root does not exist: {0}" -f $ProjectRoot)
        if (-not $PreviewOnly) {
            New-Item -ItemType Directory -Force -Path $ProjectRoot | Out-Null
            Write-Ok "created project root (-CreateRoot)"
        } else {
            Write-Ok "root would be created with -CreateRoot + real run (-PreviewOnly keeps it clean)"
        }
    } else {
        Fail ("Project root not found: {0}. Create it or pass -CreateRoot." -f $ProjectRoot)
    }
}
Write-Host ("  dir:  {0}" -f $patchDir)
Write-Host ("  file: {0}" -f $patchFile)
Write-Ok "derived from patch content, not from user input"

# ---------- STEP 5: already applied (CHANGELOG marker) ----------
Write-Step "STEP 5: Already-applied check (CHANGELOG)"
$clPath = Join-Path $ProjectRoot 'CHANGELOG.md'
$applied = $false
if (Test-Path -LiteralPath $clPath) {
    $cl = [IO.File]::ReadAllText($clPath, $utf8NoBom)
    if ($cl.Contains("<!-- patch $version applied -->")) { $applied = $true }
}
if ($applied) {
    if ($SkipAlreadyApplied) { Write-Warn "Already applied. Skipping per -SkipAlreadyApplied."; exit 0 }
    Write-Warn "CHANGELOG already has marker for $version."
    if (-not $Yes) {
        Write-Host "  Proceed anyway? [y/N] " -NoNewline
        $r = Read-Host
        if ($r -notmatch '^[yY]') { Fail "Aborted (already applied)." }
    }
} else {
    Write-Ok "no marker in CHANGELOG"
}

# ---------- STEP 5b: identical-file check ----------
Write-Step "STEP 5b: Identical-file check"
$incomingSha = $null
$identical = $false
if (Test-Path -LiteralPath $patchFile) {
    $sha256 = [Security.Cryptography.SHA256]::Create()
    try {
        $incomingSha = [BitConverter]::ToString($sha256.ComputeHash($utf8NoBom.GetBytes($content))).Replace('-','')
        $existingRaw = [IO.File]::ReadAllText($patchFile, $utf8NoBom)
        $existingNorm = $existingRaw -replace "`r?`n", "`r`n"
        $existingSha = [BitConverter]::ToString($sha256.ComputeHash($utf8NoBom.GetBytes($existingNorm))).Replace('-','')
    } finally { $sha256.Dispose() }
    if ($existingSha -eq $incomingSha) {
        $identical = $true
        Write-Warn ("identical file already at target (sha256={0}) - likely already applied via file system" -f $incomingSha.Substring(0,12))
    } else {
        Write-Ok ("file exists, content differs (existing sha256={0})" -f $existingSha.Substring(0,12))
    }
} else {
    Write-Ok "no existing file"
}

# ---------- STEP 6: existing file ----------
Write-Step "STEP 6: Existing file"
if (Test-Path -LiteralPath $patchFile) {
    $old = (Get-Item -LiteralPath $patchFile).Length
    Write-Warn ("{0} exists ({1} bytes) - will be overwritten after confirmation." -f $patchFile, $old)
} else {
    Write-Ok "no existing file at target"
}

# ---------- STEP 7: preview ----------
Write-Step "STEP 7: Preview"
$lines = $content -split "`r`n"
$n = [Math]::Min(25, $lines.Count)
Write-Host ("  --- {0}/{1} lines ---" -f $n, $lines.Count) -ForegroundColor DarkGray
for ($i = 0; $i -lt $n; $i++) { Write-Host ("  {0,3}| {1}" -f ($i+1), $lines[$i]) -ForegroundColor DarkGray }
if ($lines.Count -gt $n) { Write-Host ("  ... {0} more ..." -f ($lines.Count - $n)) -ForegroundColor DarkGray }
Write-Host ""

if ($PreviewOnly) {
    Write-Host "PreviewOnly: validated, nothing written." -ForegroundColor Green
    Write-Host "Note: -PreviewOnly does not copy log to clipboard (patch is not run)." -ForegroundColor DarkGray
    exit 0
}

# ---------- STEP 8: confirm ----------
if (-not $Yes) {
    if ($identical -and -not $applied) {
        Write-Host ""
        Write-Host "  DANGER: identical file already at target, but no CHANGELOG marker." -ForegroundColor Yellow
        Write-Host "  Usually means: patch was applied, then its marker was removed or never written." -ForegroundColor Yellow
        Write-Host "  Re-running may be NON-IDEMPOTENT (e.g. duplicate JSON insertion)." -ForegroundColor Yellow
        Write-Host "  Type 'overwrite' to proceed, or press Enter to abort: " -NoNewline
        $r = Read-Host
        if ($r -ne 'overwrite') { Fail "Aborted by user (identical file, unmarked)." }
    } else {
        Write-Host "Write and run? [y/N] " -NoNewline
        $r = Read-Host
        if ($r -notmatch '^[yY]') { Fail "Aborted by user." }
    }
}

# ---------- STEP 9: write + verify ----------
Write-Step "STEP 9: Write + verify"
New-Item -ItemType Directory -Force -Path $patchDir | Out-Null
[IO.File]::WriteAllText($patchFile, $content, $utf8NoBom)

if (-not (Test-Path -LiteralPath $patchFile)) { Fail ("Post-write: file does not exist at {0}" -f $patchFile) }
$fi = Get-Item -LiteralPath $patchFile
if ($fi.Length -ne $byteLen) { Fail ("Post-write: expected {0} bytes, got {1}." -f $byteLen, $fi.Length) }
$written = [IO.File]::ReadAllText($patchFile, $utf8NoBom)
if ($written.Length -ne $content.Length) { Fail ("Post-write: content length mismatch ({0} vs {1})." -f $written.Length, $content.Length) }
$sha = (Get-FileHash -LiteralPath $patchFile -Algorithm SHA256).Hash
Write-Ok ("verified: {0} bytes, sha256={1}..." -f $fi.Length, $sha.Substring(0,16))
Write-Ok ("exact path: {0}" -f $fi.FullName)

# ---------- STEP 10: meta ----------
Write-Step "STEP 10: Meta"
$meta = [ordered]@{
    version = $version; source = 'clipboard'; timestamp = (Get-Date).ToString('o')
    path = $fi.FullName; bytes = $fi.Length; sha256 = $sha
    user = $env:USERNAME; machine = $env:COMPUTERNAME
}
[IO.File]::WriteAllText($metaFile, ($meta | ConvertTo-Json -Depth 5), $utf8NoBom)
Write-Ok ("meta: {0}" -f $metaFile)

# ---------- STEP 11: run ----------
if ($NoRun) {
    Write-Step "STEP 11: Run SKIPPED (-NoRun)"
    Write-Host ("  To run: powershell -ExecutionPolicy Bypass -File `"{0}`"" -f $fi.FullName) -ForegroundColor DarkGray
    exit 0
}

Write-Step "STEP 11: Run patch"
Write-Host ("  > powershell -ExecutionPolicy Bypass -File `"{0}`"" -f $fi.FullName) -ForegroundColor DarkGray
$t0 = Get-Date
# *>&1 captures Information stream (Write-Host) in PS 5.1, not just stderr.
$stdout = & powershell -ExecutionPolicy Bypass -File $fi.FullName *>&1
$runExit = $LASTEXITCODE
$dur = ((Get-Date) - $t0).TotalSeconds
$stdout | ForEach-Object { Write-Host ([string]$_) }
Write-Host ""
if ($runExit -eq 0) {
    Write-Host ("Patch OK in {0:N1}s (exit=0)." -f $dur) -ForegroundColor Green
} else {
    Write-Host ("Patch FAILED in {0:N1}s (exit={1})." -f $dur, $runExit) -ForegroundColor Red
    $bk = ($stdout | Where-Object { ([string]$_) -match 'Backup:\s*(.+)' } | Select-Object -First 1)
    if ($bk -and ([string]$bk) -match 'Backup:\s*(.+)') {
        $bkPath = $Matches[1].Trim()
        Write-Host "Restore (manual):" -ForegroundColor Yellow
        Write-Host ("  Copy-Item -Path '{0}\*' -Destination '{1}\' -Recurse -Force" -f $bkPath, $ProjectRoot) -ForegroundColor Yellow
    } else {
        Write-Host ("  Backup path not found in output - see {0}" -f $logFile) -ForegroundColor Yellow
    }
}

# ---------- STEP 11b: safety-net CHANGELOG marker ----------
if ($runExit -eq 0 -and -not $applied) {
    Write-Step "STEP 11b: Safety-net CHANGELOG marker"
    if (Test-Path -LiteralPath $clPath) {
        $clNow = [IO.File]::ReadAllText($clPath, $utf8NoBom)
        $marker = "<!-- patch $version applied -->"
        if (-not $clNow.Contains($marker)) {
            $entry = "`r`n$marker`r`n"
            [IO.File]::AppendAllText($clPath, $entry, $utf8NoBom)
            Write-Ok "appended marker (patch did not write it): $marker"
        } else {
            Write-Ok "marker present (written by patch)"
        }
    } else {
        Write-Warn "no CHANGELOG.md at project root - marker not appended"
    }
}

# ---------- STEP 12: tail -> clipboard ----------
Write-Step "STEP 12: Tail -> clipboard"

# 12a: find log file (support both naming conventions)
$foundLog = $null
foreach ($cand in @($logFile, $logLegacy)) {
    if (Test-Path -LiteralPath $cand) { $foundLog = $cand; break }
}
if ($foundLog) {
    Write-Ok ("log source: {0}" -f $foundLog)
    $tail = @(Get-Content -LiteralPath $foundLog -Tail $TailLines -Encoding UTF8)
} else {
    Write-Warn "log file not found (tried patch_{version}.log and patch.log) - falling back to captured stdout"
    $tail = @($stdout | Select-Object -Last $TailLines | ForEach-Object { [string]$_ })
}
Write-Ok ("tail: {0} lines" -f $tail.Count)

# 12b: build tail text
$header = "=== v$version | exit=$runExit | sha256=$($sha.Substring(0,12)) | $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ==="
$tailText = $header + "`n" + ($tail -join "`n")

# 12c: copy to clipboard (with verify + fallback)
if ($NoClipboard) {
    Write-Step "STEP 12b: Clipboard SKIPPED (-NoClipboard)"
    Write-Host "  --- tail ---" -ForegroundColor DarkGray
    Write-Host $tailText -ForegroundColor DarkGray
} else {
    $clipOk = $false
    try {
        Set-Clipboard -Value $tailText -ErrorAction Stop
        Start-Sleep -Milliseconds 150
        $verify = Get-Clipboard -Raw -ErrorAction SilentlyContinue
        if ($verify -and $verify.Length -ge [int]($tailText.Length * 0.9)) {
            $clipOk = $true
            Write-Ok ("copied {0} lines ({1} chars) to clipboard - verified" -f $tail.Count, $tailText.Length)
        } else {
            $got = if ($verify) { $verify.Length } else { 0 }
            Write-Warn ("clipboard verify mismatch: set {0} chars, read back {1} chars" -f $tailText.Length, $got)
        }
    } catch {
        Write-Warn ("Set-Clipboard failed: {0}" -f $_.Exception.Message)
    }

    if (-not $clipOk) {
        # Fallback 1: clip.exe
        $clipExe = $null
        try {
            $tmp = [IO.Path]::GetTempFileName()
            [IO.File]::WriteAllText($tmp, $tailText, $utf8NoBom)
            Get-Content -LiteralPath $tmp -Raw | clip.exe
            $clipExe = $LASTEXITCODE
            Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
        } catch {
            $clipExe = -1
        }
        if ($clipExe -eq 0) {
            $clipOk = $true
            Write-Ok "copied via clip.exe fallback"
        }
    }

    if (-not $clipOk) {
        # Fallback 2: write to file
        $fallback = Join-Path $patchDir ('clipboard_' + $version + '.txt')
        try {
            [IO.File]::WriteAllText($fallback, $tailText, $utf8NoBom)
            Write-Warn ("clipboard unavailable. Tail written to: {0}" -f $fallback)
            Write-Host ("  Copy manually: Get-Content '{0}' -Raw | Set-Clipboard" -f $fallback) -ForegroundColor Yellow
        } catch {
            Write-Warn ("fallback write failed: {0}" -f $_.Exception.Message)
            Write-Host "  Printing tail to console:" -ForegroundColor Yellow
            Write-Host $tailText -ForegroundColor DarkGray
        }
    }

    if ($clipOk) {
        Write-Host ""
        Write-Host "=== Clipboard ready - paste into chat (Ctrl+V) ===" -ForegroundColor Green
    }
}

Write-Host ""
Write-Host ("Summary: v{0} | exit={1} | {2:N1}s | sha256={3}" -f $version, $runExit, $dur, $sha.Substring(0,12)) -ForegroundColor Cyan
exit $runExit
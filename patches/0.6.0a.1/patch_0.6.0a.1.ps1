# patch_0.6.0a.1.ps1 - Redo 0.6.0a from project root (cwd fix; see R18)

$version = '0.6.0a.1'
$projectRoot = 'D:\AI\MiniCodex'
if ($PSScriptRoot) {
    $candidate = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    if (Test-Path -LiteralPath (Join-Path $candidate 'CHANGELOG.md')) { $projectRoot = $candidate }
}
Set-Location -LiteralPath $projectRoot
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $patchDir)) { New-Item -ItemType Directory -Path $patchDir -Force | Out-Null }

function Log {
    param([string]$Message)
    $ts = Get-Date -Format 'HH:mm:ss'
    $line = '[' + $ts + '] ' + $Message
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Assert {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw ('Assert failed: ' + $Message) }
}

function Replace-Exact {
    param([string]$Path, [string]$Old, [string]$New)
    $text = [System.IO.File]::ReadAllText($Path)
    $count = [regex]::Matches($text, [regex]::Escape($Old)).Count
    if ($count -ne 1) { throw ('Replace-Exact: expected 1 occurrence in ' + $Path + ', found ' + $count) }
    $text = $text.Replace($Old, $New)
    [System.IO.File]::WriteAllText($Path, $text, [System.Text.UTF8Encoding]::new($false))
    Log ('  replace-exact OK: ' + $Path)
}

Write-Host '=== MiniCodex patch 0.6.0a.1 STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
Assert (Test-Path -LiteralPath $changelogPath) 'CHANGELOG.md missing at project root'
Copy-Item -LiteralPath $changelogPath -Destination $backupDir
Log ('  backup: ' + $changelogPath)

# STEP 2: Create tools/Test-Patch.ps1
Log 'STEP 2: tools/Test-Patch.ps1'
$tpPath = Join-Path $projectRoot 'tools\Test-Patch.ps1'
if (Test-Path -LiteralPath $tpPath) { throw ('Test-Patch.ps1 already exists: ' + $tpPath) }
$tpContent = @'
# tools/Test-Patch.ps1 - Pre-flight linter for MiniCodex patches (MVP)
# Checks: R4 (helpers), R5 (STEP structure), R6 (backup subset), R13 (func names >=4), post-write verify.
# Usage: powershell -File tools/Test-Patch.ps1 -Path patches/{version}/patch_{version}.ps1
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath $Path)) {
    Write-Host ("FAIL  file not found: " + $Path)
    exit 2
}
$content = [System.IO.File]::ReadAllText($Path)
$passCount = 0; $failCount = 0; $warnCount = 0

function Log-Result {
    param([string]$Level, [string]$Rule, [string]$Message)
    $tag = ("[" + $Level + "]").PadRight(8)
    Write-Host ("{0} {1,-8} {2}" -f $tag, $Rule, $Message)
}

# R4: required helpers defined
$missingHelpers = @()
foreach ($h in @("Log", "Assert", "Replace-Exact")) {
    if ($content -notmatch ("function\s+" + [regex]::Escape($h) + "\b")) { $missingHelpers += $h }
}
if ($missingHelpers.Count -eq 0) {
    Log-Result "PASS" "R4" "helpers Log/Assert/Replace-Exact defined"; $passCount++
} else {
    Log-Result "FAIL" "R4" ("missing: " + ($missingHelpers -join ", ")); $failCount++
}

# R5a: first STEP is Backup
$stepRx = [regex]::Matches($content, "(?m)(?<!\w)STEP\s+(\d+|Final)\b")
if ($stepRx.Count -eq 0) {
    Log-Result "FAIL" "R5a" "no STEP markers found"; $failCount++
} elseif ($stepRx[0].Groups[1].Value -ne "1") {
    Log-Result "FAIL" "R5a" ("first STEP=" + $stepRx[0].Groups[1].Value + ", expected 1"); $failCount++
} else {
    $step1End = $content.Length
    if ($stepRx.Count -gt 1) { $step1End = $stepRx[1].Index }
    $step1Body = $content.Substring($stepRx[0].Index, $step1End - $stepRx[0].Index)
    if ($step1Body -match "(?i)backup") {
        Log-Result "PASS" "R5a" "STEP 1 is Backup"; $passCount++
    } else {
        Log-Result "FAIL" "R5a" "STEP 1 has no backup call"; $failCount++
    }
}

# R5b: Final step is last
if ($stepRx.Count -gt 0 -and $stepRx[$stepRx.Count - 1].Groups[1].Value -eq "Final") {
    Log-Result "PASS" "R5b" "Final step last"; $passCount++
} else {
    Log-Result "FAIL" "R5b" "Final missing or not last"; $failCount++
}

# R6: backup subset of modified (literal paths only; variables -> WARN)
$backupRx = [regex]::Matches($content, "Copy-Item\s+(?:-LiteralPath\s+)?[\x27\x22]([^\x27\x22]+)[\x27\x22]")
$modifyPatterns = @(
    "Replace-Exact\s+(?:-Path\s+)?[\x27\x22]([^\x27\x22]+)[\x27\x22]",
    "WriteAllText\s*\(\s*[\x27\x22]([^\x27\x22]+)[\x27\x22]",
    "Set-Content\s+(?:-Path\s+)?[\x27\x22]([^\x27\x22]+)[\x27\x22]"
)
$backupPaths = @(); foreach ($m in $backupRx) { $backupPaths += $m.Groups[1].Value }
$modifyPaths = @()
foreach ($p in $modifyPatterns) { foreach ($m in [regex]::Matches($content, $p)) { $modifyPaths += $m.Groups[1].Value } }
$r6skip = $false
if ($backupPaths.Count -eq 0) { Log-Result "WARN" "R6" "no literal backup paths"; $warnCount++; $r6skip = $true }
if ($modifyPaths.Count -eq 0) { Log-Result "WARN" "R6" "no literal modify paths"; $warnCount++; $r6skip = $true }
if (-not $r6skip) {
    $missing = @($modifyPaths | Where-Object { $backupPaths -notcontains $_ })
    if ($missing.Count -gt 0) {
        Log-Result "FAIL" "R6" ("modified not backed up: " + ($missing -join ", ")); $failCount++
    } else {
        Log-Result "PASS" "R6" "backup covers modified"; $passCount++
    }
}

# R13: function names >= 4 chars
$funcRx = [regex]::Matches($content, "function\s+([A-Za-z_][\w-]*)")
$shortFuncs = @()
foreach ($m in $funcRx) { if ($m.Groups[1].Value.Length -lt 4) { $shortFuncs += $m.Groups[1].Value } }
if ($shortFuncs.Count -eq 0) {
    Log-Result "PASS" "R13" "all function names >=4"; $passCount++
} else {
    Log-Result "FAIL" "R13" ("short names: " + ($shortFuncs -join ", ")); $failCount++
}

# Post-write: each WriteAllText/Set-Content followed by Assert or Get-Content
$writeRx = [regex]::Matches($content, "(?m)(WriteAllText|Set-Content)\s")
if ($writeRx.Count -eq 0) {
    Log-Result "WARN" "post-write" "no writes found"; $warnCount++
} else {
    $badWrites = 0
    foreach ($m in $writeRx) {
        $afterEnd = [Math]::Min($m.Index + 2000, $content.Length)
        $after = $content.Substring($m.Index, $afterEnd - $m.Index)
        if ($after -notmatch "(?s)(Assert|Get-Content)") {
            Log-Result "FAIL" "post-write" ("no verify after write at " + $m.Index); $failCount++; $badWrites++
        }
    }
    if ($badWrites -eq 0) {
        Log-Result "PASS" "post-write" ($writeRx.Count.ToString() + " writes verified"); $passCount++
    }
}

# Summary
Write-Host ""
$verdict = "NOT READY"; if ($failCount -eq 0) { $verdict = "READY" }
Write-Host ("Summary: " + $passCount + " PASS, " + $failCount + " FAIL, " + $warnCount + " WARN - " + $verdict)
$ec = 0; if ($failCount -gt 0) { $ec = 1 }
exit $ec
'@
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[System.IO.File]::WriteAllText($tpPath, $tpContent, $utf8NoBom)
$tpVerify = [System.IO.File]::ReadAllText($tpPath)
Assert ($tpVerify -match 'Pre-flight linter for MiniCodex') 'Test-Patch.ps1 content missing expected header'
Log ('  written: ' + $tpPath + ' (' + $tpContent.Length + ' chars)')

# STEP 3: CHANGELOG
Log 'STEP 3: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $entry = @"
## [$version] - $(Get-Date -Format 'yyyy-MM-dd')

### Added
- tools/Test-Patch.ps1: pre-flight linter (MVP: R4 helpers, R5 STEP structure, R6 backup subset, R13 func names, post-write verify)
- Workflow: AI runs Test-Patch locally before sending patch to user

### Fixed
- R18: patches run via ``powershell -File`` inherit user's cwd, not project root. Added ``Set-Location -LiteralPath \$projectRoot`` in header. Lesson from 0.6.0a failure.

$marker

"@
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.6.0a.1 applied ==='
Log ('Backup: ' + $backupDir)
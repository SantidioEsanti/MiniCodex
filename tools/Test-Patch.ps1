# tools/Test-Patch.ps1 - Pre-flight linter for MiniCodex patches (MVP v2)
# Checks: R4 (used=>defined), R5a (backup before modify), R6 (backup subset), R13 (func names >=3), post-write (WARN).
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
    Write-Host ("{0} {1,-10} {2}" -f $tag, $Rule, $Message)
}

# R4: helper used => must be defined in same file
$helperNames = @("Log", "Assert", "Replace-Exact")
$usedHelpers = @()
$definedHelpers = @()
foreach ($h in $helperNames) {
    $esc = [regex]::Escape($h)
    if ($content -match ("(?m)^\s*function\s+" + $esc + "\b")) { $definedHelpers += $h }
    if ($content -match ("(?m)^\s*" + $esc + "\s+[\x27\x22\(\$]")) { $usedHelpers += $h }
}
$r4missing = @($usedHelpers | Where-Object { $definedHelpers -notcontains $_ })
if ($r4missing.Count -eq 0) {
    $definedList = "none"
    if ($definedHelpers.Count -gt 0) { $definedList = (($definedHelpers | Sort-Object) -join ",") }
    Log-Result "PASS" "R4" ("used helpers defined: " + $definedList); $passCount++
} else {
    Log-Result "FAIL" "R4" ("used but not defined: " + ($r4missing -join ", ")); $failCount++
}

# Parse STEP blocks from Log calls only (excludes comments/docstrings)
$stepMatches = [regex]::Matches($content, "(?m)^\s*Log\s+[\x27\x22]STEP\s+(\d+|Final)\b")
$stepBlocks = @()
for ($i = 0; $i -lt $stepMatches.Count; $i++) {
    $start = $stepMatches[$i].Index
    $end = $content.Length
    if ($i -lt $stepMatches.Count - 1) { $end = $stepMatches[$i + 1].Index }
    $stepBlocks += [pscustomobject]@{
        Label = $stepMatches[$i].Groups[1].Value
        Body  = $content.Substring($start, $end - $start)
    }
}

# R5a: backup step exists and comes before first modification step
if ($stepBlocks.Count -eq 0) {
    Log-Result "FAIL" "R5a" "no STEP markers in Log calls"; $failCount++
} else {
    $backupStep = $stepBlocks | Where-Object { $_.Body -match "(?i)backup" } | Select-Object -First 1
    $modifyStep = $stepBlocks | Where-Object { $_.Body -match "(WriteAllText|Replace-Exact|Set-Content)" } | Select-Object -First 1
    if (-not $backupStep) {
        Log-Result "FAIL" "R5a" "no STEP block contains 'backup'"; $failCount++
    } elseif (-not $modifyStep) {
        Log-Result "PASS" "R5a" ("backup at STEP " + $backupStep.Label + " (no modifications)"); $passCount++
    } else {
        $bs = [int]::MaxValue; if ($backupStep.Label -ne "Final") { $bs = [int]$backupStep.Label }
        $ms = [int]::MaxValue; if ($modifyStep.Label -ne "Final") { $ms = [int]$modifyStep.Label }
        if ($bs -le $ms) {
            Log-Result "PASS" "R5a" ("backup STEP " + $backupStep.Label + " <= first modify STEP " + $modifyStep.Label); $passCount++
        } else {
            Log-Result "FAIL" "R5a" ("backup STEP " + $backupStep.Label + " > first modify STEP " + $modifyStep.Label); $failCount++
        }
    }
}

# R6: literal backup paths cover literal modify paths (variables -> WARN once)
$backupRx = [regex]::Matches($content, "Copy-Item\s+(?:-LiteralPath\s+)?[\x27\x22]([^\x27\x22]+)[\x27\x22]")
$modifyPatterns = @(
    "Replace-Exact\s+(?:-Path\s+)?[\x27\x22]([^\x27\x22]+)[\x27\x22]",
    "WriteAllText\s*\(\s*[\x27\x22]([^\x27\x22]+)[\x27\x22]",
    "Set-Content\s+(?:-Path\s+)?[\x27\x22]([^\x27\x22]+)[\x27\x22]"
)
$backupPaths = @(); foreach ($m in $backupRx) { $backupPaths += $m.Groups[1].Value }
$modifyPaths = @()
foreach ($p in $modifyPatterns) { foreach ($m in [regex]::Matches($content, $p)) { $modifyPaths += $m.Groups[1].Value } }
if ($backupPaths.Count -eq 0 -or $modifyPaths.Count -eq 0) {
    Log-Result "WARN" "R6" ("cannot verify (variable paths: " + $backupPaths.Count + " backup, " + $modifyPaths.Count + " modify literals)"); $warnCount++
} else {
    $missing = @($modifyPaths | Where-Object { $backupPaths -notcontains $_ })
    if ($missing.Count -gt 0) {
        Log-Result "FAIL" "R6" ("modified not backed up: " + ($missing -join ", ")); $failCount++
    } else {
        Log-Result "PASS" "R6" ("backup covers " + $modifyPaths.Count + " modified"); $passCount++
    }
}

# R13: function names >= 3 chars (PS 5.1 built-in aliases are all <= 2 chars)
$funcRx = [regex]::Matches($content, "function\s+([A-Za-z_][\w-]*)")
$shortFuncs = @()
foreach ($m in $funcRx) { if ($m.Groups[1].Value.Length -lt 3) { $shortFuncs += $m.Groups[1].Value } }
if ($shortFuncs.Count -eq 0) {
    Log-Result "PASS" "R13" "all function names >=3"; $passCount++
} else {
    Log-Result "FAIL" "R13" ("names <3: " + ($shortFuncs -join ", ")); $failCount++
}

# Post-write: WARN (heuristic) if no Assert/Get-Content within 2000 chars after any write
$writeRx = [regex]::Matches($content, "(?m)(WriteAllText|Set-Content)[\s(]")
if ($writeRx.Count -eq 0) {
    Log-Result "WARN" "post-write" "no writes found"; $warnCount++
} else {
    $badWrites = 0
    foreach ($m in $writeRx) {
        $afterEnd = [Math]::Min($m.Index + 2000, $content.Length)
        $after = $content.Substring($m.Index, $afterEnd - $m.Index)
        if ($after -notmatch "(?s)(Assert|Get-Content)") { $badWrites++ }
    }
    if ($badWrites -eq 0) {
        Log-Result "PASS" "post-write" ($writeRx.Count.ToString() + " writes verified"); $passCount++
    } else {
        Log-Result "WARN" "post-write" ($badWrites.ToString() + "/" + $writeRx.Count.ToString() + " writes unverified (heuristic)"); $warnCount++
    }
}

# Summary
Write-Host ""
$verdict = "NOT READY"; if ($failCount -eq 0) { $verdict = "READY" }
Write-Host ("Summary: " + $passCount + " PASS, " + $failCount + " FAIL, " + $warnCount + " WARN - " + $verdict)
$ec = 0; if ($failCount -gt 0) { $ec = 1 }
exit $ec
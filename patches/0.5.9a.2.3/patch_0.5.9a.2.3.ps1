# patch_0.5.9a.2.3.ps1
# 0.5.9a.2.3 - get-context.ps1: rename -Anchor to -Exact (fix STEP 3 multi-match, best-effort docs).
#   STEP 1: Backup.
#   STEP 2: Rename $Anchor -> $Exact (word-bounded, all).
#   STEP 3: Rename ParameterSetName='Anchor' -> 'Exact' (all, expect 3).
#   STEP 4: Fix $PSCmdlet.ParameterSetName check.
#   STEP 5: Remove Mandatory from [switch]$Probe.
#   STEP 6: Docs (best-effort, warn on failure).
#   Final: post-write verify, CHANGELOG marker, summary.
# ASCII-only. Run via:
#   powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\accept-patch.ps1"

Write-Host "=== MiniCodex patch 0.5.9a.2.3 STARTING ===" -ForegroundColor Cyan

$ErrorActionPreference = 'Stop'
$version     = '0.5.9a.2.3'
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
function Replace-Exact([string]$content, [string]$old, [string]$new, [string]$tag) {
    $oldN     = $old     -replace "`r?`n", "`n"
    $newN     = $new     -replace "`r?`n", "`n"
    $contentN = $content -replace "`r?`n", "`n"
    $cnt = [regex]::Matches($contentN, [regex]::Escape($oldN)).Count
    Assert ($cnt -eq 1) ("anchor '" + $tag + "' matched " + $cnt + " times (expected 1)")
    Log ("  replace-exact OK: " + $tag)
    return (($contentN.Replace($oldN, $newN)) -replace "`n", "`r`n")
}

Log ("=== MiniCodex patch " + $version + " ===")

# ============ STEP 1: Backup ============
Log "STEP 1: Backup"
$target = Join-Path $projectRoot 'tools\get-context.ps1'
if (-not (Test-Path -LiteralPath $target)) { throw "Target not found: $target" }
$bak = Join-Path $backupDir 'tools\get-context.ps1'
New-Item -ItemType Directory -Force -Path (Split-Path $bak -Parent) | Out-Null
Copy-Item -LiteralPath $target -Destination $bak -Force
Log "  backup: tools/get-context.ps1"

$content = [IO.File]::ReadAllText($target, $utf8NoBom)
$originalLen = $content.Length
$anyChange = $false
Log ("  loaded: " + $originalLen + " chars")

# ============ STEP 2: Rename $Anchor -> $Exact ============
Log "STEP 2: Rename `$Anchor -> `$Exact (all, word-bounded)"
$exactCount = [regex]::Matches($content, '(?<!\w)\$Exact(?!\w)').Count
$anchorCount = [regex]::Matches($content, '(?<!\w)\$Anchor(?!\w)').Count
if ($anchorCount -eq 0 -and $exactCount -gt 0) {
    Log ("  already renamed (" + $exactCount + " `$Exact, 0 `$Anchor) - skipping")
} elseif ($anchorCount -gt 0) {
    Log ("  found " + $anchorCount + " `$Anchor, renaming to `$Exact")
    $content = [regex]::Replace($content, '(?<!\w)\$Anchor(?!\w)', '$$Exact')
    $anyChange = $true
} else {
    Log "  WARN: neither `$Anchor nor `$Exact found - unexpected file state"
}

# ============ STEP 3: Rename ParameterSetName='Anchor' (all 3) ============
Log "STEP 3: Rename ParameterSetName='Anchor' -> 'Exact' (all)"
$psnAnchorPattern = [regex]::Escape("ParameterSetName='Anchor'")
$psnAnchorCount = [regex]::Matches($content, $psnAnchorPattern).Count
if ($psnAnchorCount -eq 0) {
    Log "  ParameterSetName='Anchor' not found - skipping"
} else {
    Assert ($psnAnchorCount -eq 3) ("STEP3: expected 3 occurrences of ParameterSetName='Anchor', found " + $psnAnchorCount)
    $content = [regex]::Replace($content, $psnAnchorPattern, "ParameterSetName='Exact'")
    $anyChange = $true
    Log ("  replaced " + $psnAnchorCount + " occurrences")
}

# ============ STEP 3b: DefaultParameterSetName ============
if ($content.Contains("DefaultParameterSetName = 'Anchor'")) {
    $oldDefault = @'
DefaultParameterSetName = 'Anchor'
'@
    $newDefault = @'
DefaultParameterSetName = 'Exact'
'@
    $content = Replace-Exact $content $oldDefault $newDefault 'default-psn'
    $anyChange = $true
} else {
    Log "  DefaultParameterSetName already 'Exact' or absent - skipping"
}

# ============ STEP 4: $PSCmdlet.ParameterSetName check ============
Log "STEP 4: Fix `$PSCmdlet.ParameterSetName check"
$psnCheckOld = @'
$PSCmdlet.ParameterSetName -eq 'Anchor'
'@
if ($content -match [regex]::Escape($psnCheckOld.Trim())) {
    $psnCheckNew = @'
$PSCmdlet.ParameterSetName -eq 'Exact'
'@
    $content = Replace-Exact $content $psnCheckOld $psnCheckNew 'psn-check'
    $anyChange = $true
} else {
    Log "  psn check already 'Exact' or absent - skipping"
}

# ============ STEP 5: Remove Mandatory from [switch]$Probe ============
Log "STEP 5: Remove Mandatory from [switch]`$Probe"
$probeOld = @'
[Parameter(Mandatory=$true, ParameterSetName='Probe')]
'@
if ($content -match [regex]::Escape($probeOld.Trim())) {
    $probeNew = @'
[Parameter(ParameterSetName='Probe')]
'@
    $content = Replace-Exact $content $probeOld $probeNew 'probe-no-mandatory'
    $anyChange = $true
} else {
    Log "  Mandatory already removed or absent - skipping"
}

# ============ STEP 6: Docs (best-effort, warn on failure) ============
Log "STEP 6: Docs (best-effort)"

# 6a: SYNOPSIS mode list
try {
    $synOld = '    -Anchor   exact string search, returns line number + N lines of context'
    $synNew = '    -Exact    exact string search, returns line number + N lines of context'
    if ($content.Contains($synNew)) {
        Log "  6a: already updated"
    } elseif ($content.Contains($synOld)) {
        $content = $content.Replace($synOld, $synNew)
        $anyChange = $true
        Log "  6a: synopsis mode list updated"
    } else {
        Log "  6a WARN: synopsis mode list anchor not found"
    }
} catch { Log ("  6a WARN: " + $_.Exception.Message) }

# 6b: .PARAMETER Anchor heading
try {
    if ($content -match '\.PARAMETER Exact\b') {
        Log "  6b: already updated"
    } elseif ($content -match '\.PARAMETER Anchor\b') {
        $content = [regex]::Replace($content, '\.PARAMETER Anchor\b', '.PARAMETER Exact')
        $anyChange = $true
        Log "  6b: .PARAMETER heading updated"
    } else {
        Log "  6b WARN: .PARAMETER heading not found"
    }
} catch { Log ("  6b WARN: " + $_.Exception.Message) }

# 6c: parenthetical inside .PARAMETER description
try {
    $parenOld = '(for -Anchor and -Probe modes)'
    $parenNew = '(for -Exact and -Probe modes)'
    if ($content.Contains($parenNew)) {
        Log "  6c: already updated"
    } elseif ($content.Contains($parenOld)) {
        $content = $content.Replace($parenOld, $parenNew)
        $anyChange = $true
        Log "  6c: param paren updated"
    } else {
        Log "  6c WARN: param paren not found"
    }
} catch { Log ("  6c WARN: " + $_.Exception.Message) }

# 6d: .EXAMPLE flags
try {
    if ($content -match '(?<!\w)-Anchor "') {
        $content = [regex]::Replace($content, '(?<!\w)-Anchor "', '-Exact "')
        $anyChange = $true
        Log "  6d: example flags updated"
    } else {
        Log "  6d: already updated or not present"
    }
} catch { Log ("  6d WARN: " + $_.Exception.Message) }

# ============ Write ============
if ($anyChange) {
    Log "Writing file"
    [IO.File]::WriteAllText($target, $content, $utf8NoBom)
    $newLen = $content.Length
    Log ("  wrote: " + $newLen + " chars (was " + $originalLen + ")")
} else {
    Log "No changes made - file not rewritten"
}

# ============ Post-write verify (critical only, not docs) ============
Log "Post-write verify (critical)"
$v = [IO.File]::ReadAllText($target, $utf8NoBom)

Assert ($v -match [regex]::Escape('[string]$Exact,'))                     'verify: [string]$Exact, not found'
Assert (-not ($v -match [regex]::Escape('[string]$Anchor,')))             'verify: [string]$Anchor, still present'
Assert (-not ($v -match [regex]::Escape("ParameterSetName='Anchor'")))    'verify: ParameterSetName Anchor still present'
Assert ($v -match [regex]::Escape("ParameterSetName='Exact'"))            'verify: ParameterSetName Exact not found'
Assert ($v.Contains("DefaultParameterSetName = 'Exact'"))                 'verify: DefaultParameterSetName Exact not found'
Assert ($v.Contains("`$PSCmdlet.ParameterSetName -eq 'Exact'"))           'verify: PSCmdlet check not updated'
Assert (-not ($v.Contains('[Parameter(Mandatory=$true, ParameterSetName=''Probe'')]'))) 'verify: Mandatory on Probe still present'
Assert ($v.Contains('[switch]$Probe'))                                    'verify: [switch]$Probe missing'

# Docs - warn only (best-effort)
if (-not $v.Contains('.PARAMETER Exact')) { Log "  WARN docs: .PARAMETER Exact not found (cosmetic)" }
if ($v -match '(?<!\w)-Anchor "')        { Log "  WARN docs: -Anchor in example remains (cosmetic)" }

Log "  all 8 critical verify checks passed"

# ============ Final: CHANGELOG ============
Log "Final: CHANGELOG"
$clPath = Join-Path $projectRoot 'CHANGELOG.md'
$marker = "<!-- patch " + $version + " applied -->"
if (Test-Path -LiteralPath $clPath) {
    $cl = [IO.File]::ReadAllText($clPath, $utf8NoBom)
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG marker already present - skipping"
    } else {
        $entry = "`r`n## " + $version + " - get-context.ps1 param rename (complete)" + "`r`n`r`n- Rename -Anchor to -Exact (eliminates PS 5.1 prefix ambiguity with -Anchors)." + "`r`n- Rename all 3 ParameterSetName='Anchor' to 'Exact' (was: only 1 replaced in .2.1/.2.2)." + "`r`n- Remove Mandatory=`$true from [switch]`$Probe." + "`r`n- Docs: best-effort try/catch, no functional impact on failure." + "`r`n" + $marker + "`r`n"
        [IO.File]::AppendAllText($clPath, $entry, $utf8NoBom)
        Log "  CHANGELOG appended"
    }
}

Log ("=== Patch " + $version + " applied ===")
Log ("Backup: " + $backupDir)
Write-Host ""
Write-Host ("Done. Backup: " + $backupDir) -ForegroundColor Green
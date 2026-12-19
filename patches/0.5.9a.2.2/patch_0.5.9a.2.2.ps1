# patch_0.5.9a.2.2.ps1
# 0.5.9a.2.2 - get-context.ps1: rename -Anchor to -Exact (fix doc-param-header regex).
#   STEP 1: Backup tools/get-context.ps1.
#   STEP 2: Rename $Anchor -> $Exact (all usages).
#   STEP 3: Rename ParameterSetName 'Anchor' -> 'Exact'.
#   STEP 4: Fix $PSCmdlet.ParameterSetName check (here-string).
#   STEP 5: Remove Mandatory=$true from [switch]$Probe.
#   STEP 6: Update synopsis docs (word boundary, exact strings).
#   Final: post-write verify, CHANGELOG marker, summary.
# ASCII-only. Run via:
#   powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\accept-patch.ps1"

Write-Host "=== MiniCodex patch 0.5.9a.2.2 STARTING ===" -ForegroundColor Cyan

$ErrorActionPreference = 'Stop'
$version     = '0.5.9a.2.2'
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
function Replace-Regex-Once([string]$content, [string]$pattern, [string]$replacement, [string]$tag) {
    $cnt = [regex]::Matches($content, $pattern).Count
    Assert ($cnt -eq 1) ("pattern '" + $tag + "' matched " + $cnt + " times (expected 1)")
    Log ("  replace-regex-once OK: " + $tag)
    return [regex]::Replace($content, $pattern, $replacement)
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
Log "STEP 2: Rename `$Anchor -> `$Exact"
$alreadyRenamed = ($content -match '(?<!\w)\$Exact(?!\w)') -and ($content -notmatch '(?<!\w)\$Anchor(?!\w)')
if ($alreadyRenamed) {
    Log "  already renamed - skipping"
} else {
    $cnt = [regex]::Matches($content, '(?<!\w)\$Anchor(?!\w)').Count
    Assert ($cnt -ge 1) ("STEP2: `$Anchor matched " + $cnt + " times (expected >=1)")
    $content = [regex]::Replace($content, '(?<!\w)\$Anchor(?!\w)', '$$Exact')
    $anyChange = $true
    Log ("  replaced " + $cnt + " occurrences of `$Anchor")
}

# ============ STEP 3: Rename ParameterSetName ============
Log "STEP 3: Rename ParameterSetName 'Anchor' -> 'Exact'"
if ($content -match "ParameterSetName='Anchor'") {
    $content = Replace-Regex-Once $content "ParameterSetName='Anchor'" "ParameterSetName='Exact'" 'psn-attr'
    $anyChange = $true
} else {
    Log "  ParameterSetName='Anchor' not found - skipping"
}

if ($content -match "DefaultParameterSetName = 'Anchor'") {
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

# ============ STEP 4: Fix $PSCmdlet.ParameterSetName check (here-string) ============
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

# ============ STEP 6: Update synopsis docs (with word boundary) ============
Log "STEP 6: Update synopsis docs"

# 6a: SYNOPSIS mode list
$synOld = '    -Anchor   exact string search, returns line number + N lines of context'
if ($content.Contains($synOld)) {
    $synNew = '    -Exact    exact string search, returns line number + N lines of context'
    $content = Replace-Exact $content $synOld $synNew 'doc-synopsis-mode'
    $anyChange = $true
} else {
    Log "  synopsis mode list already updated - skipping"
}

# 6b: .PARAMETER Anchor heading (word boundary!)
if ($content -match '\.PARAMETER Anchor\b') {
    $content = Replace-Regex-Once $content '\.PARAMETER Anchor\b' '.PARAMETER Exact' 'doc-param-heading'
    $anyChange = $true
} else {
    Log "  .PARAMETER Anchor heading already updated - skipping"
}

# 6c: parenthetical inside .PARAMETER description
$parenOld = '(for -Anchor and -Probe modes)'
if ($content.Contains($parenOld)) {
    $parenNew = '(for -Exact and -Probe modes)'
    $content = Replace-Exact $content $parenOld $parenNew 'doc-param-paren'
    $anyChange = $true
} else {
    Log "  param paren already updated - skipping"
}

# 6d: .EXAMPLE flags (-Anchor "..." -> -Exact "...")
if ($content -match '(?<!\w)-Anchor (?=")') {
    $content = Replace-Regex-Once $content '(?<!\w)-Anchor (?=")' '-Exact ' 'doc-example-flag'
    $anyChange = $true
} else {
    Log "  example flags already updated - skipping"
}

# ============ Write ============
if ($anyChange) {
    Log "Writing file"
    [IO.File]::WriteAllText($target, $content, $utf8NoBom)
    $newLen = $content.Length
    Log ("  wrote: " + $newLen + " chars (was " + $originalLen + ")")
} else {
    Log "No changes made - file not rewritten"
}

# ============ Post-write verify ============
Log "Post-write verify"
$v = [IO.File]::ReadAllText($target, $utf8NoBom)

# Param block
Assert ($v -match [regex]::Escape('[string]$Exact,'))                     'verify: [string]$Exact, not found'
Assert (-not ($v -match [regex]::Escape('[string]$Anchor,')))             'verify: [string]$Anchor, still present'

# ParameterSetName
Assert ($v -match [regex]::Escape("ParameterSetName='Exact'"))            'verify: ParameterSetName Exact not found'
Assert (-not ($v -match [regex]::Escape("ParameterSetName='Anchor'")))    'verify: ParameterSetName Anchor still present'
Assert ($v -match [regex]::Escape("DefaultParameterSetName = 'Exact'"))   'verify: DefaultParameterSetName Exact not found'

# $PSCmdlet check
Assert ($v.Contains("`$PSCmdlet.ParameterSetName -eq 'Exact'"))           'verify: PSCmdlet check not updated'

# Probe mandatory
Assert (-not ($v.Contains('[Parameter(Mandatory=$true, ParameterSetName=''Probe'')]'))) 'verify: Mandatory on Probe still present'
Assert ($v.Contains('[switch]$Probe'))                                    'verify: [switch]$Probe missing'

# Docs
Assert ($v.Contains('.PARAMETER Exact'))                                  'verify: .PARAMETER Exact heading not found'
Assert (-not $v.Contains('.PARAMETER Anchor '))                           'verify: .PARAMETER Anchor heading still present'

Log "  all 10 verify checks passed"

# ============ Final: CHANGELOG ============
Log "Final: CHANGELOG"
$clPath = Join-Path $projectRoot 'CHANGELOG.md'
$marker = "<!-- patch " + $version + " applied -->"
if (Test-Path -LiteralPath $clPath) {
    $cl = [IO.File]::ReadAllText($clPath, $utf8NoBom)
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG marker already present - skipping"
    } else {
        $entry = "`r`n## " + $version + " - get-context.ps1 param rename (final)" + "`r`n`r`n- Rename -Anchor to -Exact (eliminates PS 5.1 prefix ambiguity with -Anchors)." + "`r`n- Rename ParameterSetName 'Anchor' to 'Exact'." + "`r`n- Remove Mandatory=`$true from [switch]`$Probe." + "`r`n- Docs: .PARAMETER heading with word boundary (was matching Anchors/AnchorsFile)." + "`r`n" + $marker + "`r`n"
        [IO.File]::AppendAllText($clPath, $entry, $utf8NoBom)
        Log "  CHANGELOG appended"
    }
}

Log ("=== Patch " + $version + " applied ===")
Log ("Backup: " + $backupDir)
Write-Host ""
Write-Host ("Done. Backup: " + $backupDir) -ForegroundColor Green
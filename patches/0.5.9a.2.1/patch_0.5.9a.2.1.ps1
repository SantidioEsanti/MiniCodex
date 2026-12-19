# patch_0.5.9a.2.1.ps1
# 0.5.9a.2.1 - get-context.ps1: rename -Anchor to -Exact (fix broken STEP 4 from 0.5.9a.2).
#   STEP 1: Backup tools/get-context.ps1.
#   STEP 2: Rename parameter $Anchor to $Exact (all usages).
#   STEP 3: Rename ParameterSetName 'Anchor' to 'Exact'.
#   STEP 4: Fix $PSCmdlet.ParameterSetName check (here-string, no interpolation).
#   STEP 5: Remove Mandatory=$true from [switch]$Probe.
#   STEP 6: Update synopsis docs.
#   Final: post-write verify, CHANGELOG marker, summary.
# ASCII-only. Run via:
#   powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\accept-patch.ps1"

Write-Host "=== MiniCodex patch 0.5.9a.2.1 STARTING ===" -ForegroundColor Cyan

$ErrorActionPreference = 'Stop'
$version     = '0.5.9a.2.1'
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
function Replace-Regex([string]$content, [string]$pattern, [string]$replacement, [string]$tag) {
    $cnt = [regex]::Matches($content, $pattern).Count
    Assert ($cnt -ge 1) ("pattern '" + $tag + "' matched " + $cnt + " times (expected >=1)")
    Log ("  replace-regex OK: " + $tag + " (" + $cnt + " matches)")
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
Log ("  loaded: " + $originalLen + " chars")

# ============ STEP 2: Rename $Anchor -> $Exact ============
Log "STEP 2: Rename `$Anchor -> `$Exact"
$alreadyRenamed = ($content -match '(?<!\w)\$Exact(?!\w)') -and ($content -notmatch '(?<!\w)\$Anchor(?!\w)')
if ($alreadyRenamed) {
    Log "  already renamed - skipping"
} else {
    $content = Replace-Regex $content '(?<!\w)\$Anchor(?!\w)' '$$Exact' 'var-rename'
}

# ============ STEP 3: Rename ParameterSetName ============
Log "STEP 3: Rename ParameterSetName 'Anchor' -> 'Exact'"
if (-not ($content -match "ParameterSetName='Anchor'")) {
    Log "  no ParameterSetName='Anchor' - skipping"
} else {
    $content = Replace-Regex $content "ParameterSetName='Anchor'" "ParameterSetName='Exact'" 'psn-attr'
}

if ($content -match "DefaultParameterSetName = 'Exact'") {
    Log "  DefaultParameterSetName already 'Exact' - skipping"
} else {
    $oldDefault = @'
DefaultParameterSetName = 'Anchor'
'@
    $newDefault = @'
DefaultParameterSetName = 'Exact'
'@
    $content = Replace-Exact $content $oldDefault $newDefault 'default-psn'
}

# ============ STEP 4: Fix $PSCmdlet.ParameterSetName check ============
Log "STEP 4: Fix `$PSCmdlet.ParameterSetName check (here-string)"
if (-not ($content -match [regex]::Escape("`$PSCmdlet.ParameterSetName -eq 'Anchor'"))) {
    Log "  check already 'Exact' or not present - skipping"
} else {
    $oldPsnCheck = @'
$PSCmdlet.ParameterSetName -eq 'Anchor'
'@
    $newPsnCheck = @'
$PSCmdlet.ParameterSetName -eq 'Exact'
'@
    $content = Replace-Exact $content $oldPsnCheck $newPsnCheck 'psn-check'
}

# ============ STEP 5: Remove Mandatory from [switch]$Probe ============
Log "STEP 5: Remove Mandatory from [switch]`$Probe"
$oldProbeAttr = @'
[Parameter(Mandatory=$true, ParameterSetName='Probe')]
'@
if (-not ($content -match [regex]::Escape($oldProbeAttr.Trim()))) {
    Log "  Mandatory already removed - skipping"
} else {
    $newProbeAttr = @'
[Parameter(ParameterSetName='Probe')]
'@
    $content = Replace-Exact $content $oldProbeAttr $newProbeAttr 'probe-no-mandatory'
}

# ============ STEP 6: Update synopsis docs ============
Log "STEP 6: Update synopsis docs"
if ($content -match '    -Anchor   exact string search') {
    $content = Replace-Exact $content '    -Anchor   exact string search' '    -Exact    exact string search' 'doc-param'
}
if ($content -match '\.PARAMETER Anchor') {
    $content = Replace-Exact $content '.PARAMETER Anchor' '.PARAMETER Exact' 'doc-param-header'
}
if ($content -match ' -Anchor "') {
    $content = Replace-Regex $content ' -Anchor "' ' -Exact "' 'doc-examples'
}

# ============ Write ============
Log "Writing file"
[IO.File]::WriteAllText($target, $content, $utf8NoBom)
$newLen = $content.Length
Log ("  wrote: " + $newLen + " chars (was " + $originalLen + ")")
Assert ($newLen -ne $originalLen) "file size unchanged - nothing was replaced"

# ============ Post-write verify ============
Log "Post-write verify"
$v = [IO.File]::ReadAllText($target, $utf8NoBom)
Assert ($v -match [regex]::Escape('[string]$Exact,'))                   'verify: [string]$Exact, not found'
Assert (-not ($v -match [regex]::Escape('[string]$Anchor,')))           'verify: [string]$Anchor, still present'
Assert ($v -match [regex]::Escape("ParameterSetName='Exact'"))          'verify: ParameterSetName Exact not found'
Assert (-not ($v -match [regex]::Escape("ParameterSetName='Anchor'")))  'verify: ParameterSetName Anchor still present'
Assert ($v -match [regex]::Escape("DefaultParameterSetName = 'Exact'")) 'verify: DefaultParameterSetName Exact not found'
Assert ($v -match [regex]::Escape("`$PSCmdlet.ParameterSetName -eq 'Exact'")) 'verify: PSCmdlet check not updated'
Assert (-not ($v -match [regex]::Escape('[Parameter(Mandatory=$true, ParameterSetName=''Probe'')]'))) 'verify: Mandatory on Probe still present'
Assert ($v -match [regex]::Escape('[switch]$Probe'))                    'verify: [switch]$Probe missing'
Log "  all 8 verify checks passed"

# ============ Final: CHANGELOG ============
Log "Final: CHANGELOG"
$clPath = Join-Path $projectRoot 'CHANGELOG.md'
$marker = "<!-- patch " + $version + " applied -->"
if (Test-Path -LiteralPath $clPath) {
    $cl = [IO.File]::ReadAllText($clPath, $utf8NoBom)
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG marker already present - skipping"
    } else {
        $entry = "`r`n## " + $version + " - get-context.ps1 param rename (fix)" + "`r`n`r`n- Fix: STEP 4 from 0.5.9a.2 used backslash-dollar in double-quoted string; replaced with here-string." + "`r`n- Rename -Anchor to -Exact (eliminates PS 5.1 prefix ambiguity with -Anchors)." + "`r`n- Rename ParameterSetName 'Anchor' to 'Exact'." + "`r`n- Remove Mandatory=`$true from [switch]`$Probe." + "`r`n" + $marker + "`r`n"
        [IO.File]::AppendAllText($clPath, $entry, $utf8NoBom)
        Log "  CHANGELOG appended"
    }
}

Log ("=== Patch " + $version + " applied ===")
Log ("Backup: " + $backupDir)
Write-Host ""
Write-Host ("Done. Backup: " + $backupDir) -ForegroundColor Green
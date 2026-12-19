# patch_0.5.9a.1.ps1
# 0.5.9a.1 - Fix get-context.ps1: inline if in Symbol mode, defensive Probe mode.
#   STEP 1: Backup tools/get-context.ps1.
#   STEP 2: Fix A - replace inline if in Symbol mode with explicit statement.
#   STEP 3: Fix B - defensive Probe mode (explicit if-statements, -f format).
#   Final: post-write verify, CHANGELOG marker, summary.
# ASCII-only. Run via:
#   powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\accept-patch.ps1"

Write-Host "=== MiniCodex patch 0.5.9a.1 STARTING ===" -ForegroundColor Cyan

$ErrorActionPreference = 'Stop'
$version     = '0.5.9a.1'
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
    $result = $contentN.Replace($oldN, $newN)
    return ($result -replace "`n", "`r`n")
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

# ============ STEP 2: Fix A - inline if in Symbol mode ============
Log "STEP 2: Fix A - inline if in Symbol mode"

# Pre-flight: is fix already applied?
$fixAdone = ($content -match '\$bodyNote\s*=')
if ($fixAdone) {
    Log "  fix A already applied (`$bodyNote found) - skipping"
} else {
    $oldA = @'
            Write-Host ("--- match: lines " + $md.StartLine + "-" + $md.EndLine + " (" + ($md.EndLine - $md.StartLine + 1) + " lines" + (if ($md.HasBody) { "" } else { ", no body" }) + ") ---") -ForegroundColor Yellow
'@
    $newA = @'
            $bodyNote = ''
            if (-not $md.HasBody) { $bodyNote = ', no body' }
            $matchHeader = '--- match: lines {0}-{1} ({2} lines{3}) ---' -f $md.StartLine, $md.EndLine, ($md.EndLine - $md.StartLine + 1), $bodyNote
            Write-Host $matchHeader -ForegroundColor Yellow
'@
    $content = Replace-Exact $content $oldA $newA 'fixA-symbol-inline-if'
}

# ============ STEP 3: Fix B - defensive Probe mode ============
Log "STEP 3: Fix B - defensive Probe mode"

$fixBdone = ($content -match '\$lineInfo\s*=\s*''line=-''')
if ($fixBdone) {
    Log "  fix B already applied - skipping"
} else {
    # 3.1: $lineInfo and $color explicit statements
    $oldB1 = @'
            $lineInfo = if ($r.FirstLine) { "line=" + $r.FirstLine } else { "line=-" }
            $color = if ($r.Status -eq 'OK') { 'Green' } elseif ($r.Status -eq 'AMBIGUOUS') { 'Yellow' } else { 'Red' }
            $lineStr = '  [{0}] count={1,-3} {2,-15} "{3}"' -f $i, $r.Count, $lineInfo, $short
            Write-Host $lineStr -ForegroundColor $color
'@
    $newB1 = @'
            $lineInfo = 'line=-'
            if ($r.FirstLine) { $lineInfo = 'line=' + [string]$r.FirstLine }
            $color = 'Red'
            if ($r.Status -eq 'OK') { $color = 'Green' }
            elseif ($r.Status -eq 'AMBIGUOUS') { $color = 'Yellow' }
            $lineStr = '  [{0}] count={1,-3} {2,-15} "{3}"' -f $i, $r.Count, $lineInfo, $short
            Write-Host $lineStr -ForegroundColor $color
'@
    $content = Replace-Exact $content $oldB1 $newB1 'fixB1-lineinfo-color'

    # 3.2: $bad defensive in final probe summary
    $oldB2 = @'
        } else {
            $bad = ($probeResults | Where-Object { $_.Status -ne 'OK' }).Count
            Write-Err ($bad + "/" + $list.Count + " anchors not unique")
        }
'@
    $newB2 = @'
        } else {
            $badResults = @($probeResults | Where-Object { $_.Status -ne 'OK' })
            $badCount = $badResults.Count
            $errMsg = '{0}/{1} anchors not unique' -f $badCount, $list.Count
            Write-Err $errMsg
        }
'@
    $content = Replace-Exact $content $oldB2 $newB2 'fixB2-bad-count'
}

# ============ Write ============
Log "Writing file"
[IO.File]::WriteAllText($target, $content, $utf8NoBom)
$newLen = $content.Length
Log ("  wrote: " + $newLen + " chars (was " + $originalLen + ")")

# ============ Post-write verify ============
Log "Post-write verify"
$v = [IO.File]::ReadAllText($target, $utf8NoBom)
$vA = ($v -match '\$bodyNote\s*=') -and ($v -notmatch '\(if \(\$md\.HasBody\)')
$vB1 = ($v -match "\`$lineInfo\s*=\s*'line=-'") -and ($v -match "\`$color\s*=\s*'Red'")
$vB2 = ($v -match '\$badCount\s*=') -and ($v -notmatch '\(\$bad \+ "/"')
Assert $vA  "verify A: inline if in Symbol mode not removed"
Assert $vB1 "verify B1: lineInfo/color still inline"
Assert $vB2 "verify B2: bad/errMsg not replaced"
Log "  all fixes verified in written file"

# ============ Final: CHANGELOG ============
Log "Final: CHANGELOG"
$clPath = Join-Path $projectRoot 'CHANGELOG.md'
$marker = "<!-- patch " + $version + " applied -->"
if (Test-Path -LiteralPath $clPath) {
    $cl = [IO.File]::ReadAllText($clPath, $utf8NoBom)
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG marker already present - skipping"
    } else {
        $entry = "`r`n## " + $version + " - get-context.ps1 fix (inline if, defensive)`r`n`r`n- Fix A: inline if in Symbol mode replaced with explicit `$bodyNote.`r`n- Fix B: defensive Probe mode (`$lineInfo`, `$color` explicit; `$badCount` via -f format).`r`n" + $marker + "`r`n"
        [IO.File]::AppendAllText($clPath, $entry, $utf8NoBom)
        Log "  CHANGELOG appended"
    }
}

Log ("=== Patch " + $version + " applied ===")
Log ("Backup: " + $backupDir)
Write-Host ""
Write-Host ("Done. Backup: " + $backupDir) -ForegroundColor Green
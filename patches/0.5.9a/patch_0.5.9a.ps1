# patch_0.5.9a.ps1
# 0.5.9a - Fix get-context.ps1: $matches collision, -AnchorsPipe, near-miss hints.
#   STEP 1: Backup tools/get-context.ps1.
#   STEP 2: Fix 1 - rename $matches to $symbolMatches in Find-SymbolMatches.
#   STEP 3: Fix 2 - add -AnchorsPipe parameter and PROBE parsing.
#   STEP 4: Fix 3 - add near-miss hints on 0-match in ANCHOR mode.
#   Final: post-write verify, CHANGELOG marker, summary.
# ASCII-only. Run via:
#   powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\accept-patch.ps1"

Write-Host "=== MiniCodex patch 0.5.9a STARTING ===" -ForegroundColor Cyan

$ErrorActionPreference = 'Stop'
$version     = '0.5.9a'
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
$target    = Join-Path $projectRoot 'tools\get-context.ps1'
$targetRel = 'tools/get-context.ps1'
if (-not (Test-Path -LiteralPath $target)) { throw "Target file not found: $target" }
$bak = Join-Path $backupDir 'tools\get-context.ps1'
New-Item -ItemType Directory -Force -Path (Split-Path $bak -Parent) | Out-Null
Copy-Item -LiteralPath $target -Destination $bak -Force
Log ("  backup: " + $targetRel)

$content = [IO.File]::ReadAllText($target, $utf8NoBom)
$originalLen = $content.Length
Log ("  loaded: " + $originalLen + " chars")

# ============ STEP 2: Fix 1 - $matches -> $symbolMatches ============
Log "STEP 2: Fix 1 - rename `$matches"
$fix1a = ($content -match '\$symbolMatches\s*=\s*@\(\)')
$fix1b = ($content -match '\$symbolMatches\s*\+=') -and ($content -notmatch '\$matches\s*\+=')
$fix1c = ($content -match 'return\s+,\s*\$symbolMatches') -and ($content -notmatch 'return\s+,\s*\$matches')

if ($fix1a) { Log "  fix1a already applied (found `$symbolMatches = @()) - skipping" }
else {
    $content = Replace-Exact $content '$matches = @()' '$symbolMatches = @()' 'fix1a-init'
}

if ($fix1b) { Log "  fix1b already applied (found `$symbolMatches +=) - skipping" }
else {
    $content = Replace-Exact $content '$matches += [pscustomobject]' '$symbolMatches += [pscustomobject]' 'fix1b-append'
}

if ($fix1c) { Log "  fix1c already applied (found return ,`$symbolMatches) - skipping" }
else {
    $content = Replace-Exact $content 'return ,$matches' 'return ,$symbolMatches' 'fix1c-return'
}

# ============ STEP 3: Fix 2 - -AnchorsPipe ============
Log "STEP 3: Fix 2 - -AnchorsPipe parameter"

$fix2param = ($content -match '\[string\]\$AnchorsPipe\s*,')
if ($fix2param) { Log "  fix2 param already applied - skipping" }
else {
    $oldParam = @'
    [Parameter(ParameterSetName='Probe')]
    [string]$AnchorsFile,
'@
    $newParam = @'
    [Parameter(ParameterSetName='Probe')]
    [string]$AnchorsPipe,

    [Parameter(ParameterSetName='Probe')]
    [string]$AnchorsFile,
'@
    $content = Replace-Exact $content $oldParam $newParam 'fix2-param'
}

$fix2body = ($content -match '\$AnchorsPipe\s+-split')
if ($fix2body) { Log "  fix2 body already applied - skipping" }
else {
    $oldBody = @'
    $list = @()
    if ($Anchors) { $list += $Anchors }
    if ($AnchorsFile) {
        if (-not (Test-Path -LiteralPath $AnchorsFile)) { Stop-Fail ("AnchorsFile not found: " + $AnchorsFile) }
        $list += [IO.File]::ReadAllLines($AnchorsFile, $utf8NoBom) | Where-Object { $_ -and $_.Trim() -ne '' }
    }
    if ($list.Count -eq 0) { Stop-Fail "Probe mode requires -Anchors or -AnchorsFile" }
'@
    $newBody = @'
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
'@
    $content = Replace-Exact $content $oldBody $newBody 'fix2-body'
}

# ============ STEP 4: Fix 3 - near-miss hints ============
Log "STEP 4: Fix 3 - near-miss hints"
$fix3 = ($content -match 'near-miss lines')
if ($fix3) { Log "  fix3 already applied - skipping" }
else {
    $oldHint = @'
    $m = Find-AllMatches $content $Anchor
    if ($m.Count -eq 0) {
        if ($Json) {
            $out = @{ file = $relPath; sha256 = $sha; mode = 'anchor'; anchor = $Anchor; count = 0; matches = @() }
            Write-Output ($out | ConvertTo-Json -Depth 5)
        } else {
            Write-Header ("ANCHOR: " + $relPath)
            Write-Err ('anchor "' + $Anchor + '" matched 0 times')
        }
        exit 2
    }
'@
    $newHint = @'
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
'@
    $content = Replace-Exact $content $oldHint $newHint 'fix3-nearmiss'
}

# ============ Write ============
Log "Writing file"
[IO.File]::WriteAllText($target, $content, $utf8NoBom)
$newLen = $content.Length
Log ("  wrote: " + $newLen + " chars (was " + $originalLen + ")")
Assert ($newLen -gt $originalLen) "file should grow, not shrink"

# ============ Post-write verify ============
Log "Post-write verify"
$verifyContent = [IO.File]::ReadAllText($target, $utf8NoBom)
$v1 = ($verifyContent -match '\$symbolMatches\s*=\s*@\(\)') -and ($verifyContent -notmatch '\$matches\s*\+=') -and ($verifyContent -notmatch 'return\s+,\s*\$matches')
$v2 = ($verifyContent -match '\[string\]\$AnchorsPipe\s*,') -and ($verifyContent -match '\$AnchorsPipe\s+-split')
$v3 = ($verifyContent -match 'near-miss lines')
Assert $v1 "verify: Fix 1 (symbolMatches) not applied"
Assert $v2 "verify: Fix 2 (AnchorsPipe) not applied"
Assert $v3 "verify: Fix 3 (near-miss) not applied"
Log "  all 3 fixes verified in written file"

# ============ Final: CHANGELOG ============
Log "Final: CHANGELOG"
$clPath = Join-Path $projectRoot 'CHANGELOG.md'
$marker = "<!-- patch " + $version + " applied -->"
if (Test-Path -LiteralPath $clPath) {
    $cl = [IO.File]::ReadAllText($clPath, $utf8NoBom)
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG marker already present - skipping"
    } else {
        $entry = "`r`n## " + $version + " - get-context.ps1 fixes`r`n`r`n- Fix 1: rename `$matches to `$symbolMatches (was colliding with built-in `$Matches).`r`n- Fix 2: add -AnchorsPipe parameter (powershell -File does not support arrays).`r`n- Fix 3: add near-miss hints on 0-match in ANCHOR mode.`r`n" + $marker + "`r`n"
        [IO.File]::AppendAllText($clPath, $entry, $utf8NoBom)
        Log "  CHANGELOG appended"
    }
}

Log ("=== Patch " + $version + " applied ===")
Log ("Backup: " + $backupDir)
Write-Host ""
Write-Host ("Done. Backup: " + $backupDir) -ForegroundColor Green
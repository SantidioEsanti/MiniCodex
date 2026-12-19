# patch_0.6.0b.ps1 - Integrate Test-Patch into workflow: R18, tool status, HANDOFF step 3

$version = '0.6.0b'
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

Write-Host '=== MiniCodex patch 0.6.0b STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$docPath = Join-Path $projectRoot 'docs\PATCH_FORMAT.md'
$handoffPath = Join-Path $projectRoot 'docs\HANDOFF.md'
Assert (Test-Path -LiteralPath $changelogPath) 'CHANGELOG.md missing'
Assert (Test-Path -LiteralPath $docPath) 'docs/PATCH_FORMAT.md missing'
Assert (Test-Path -LiteralPath $handoffPath) 'docs/HANDOFF.md missing'
Copy-Item -LiteralPath $changelogPath -Destination $backupDir
Copy-Item -LiteralPath $docPath -Destination $backupDir
Copy-Item -LiteralPath $handoffPath -Destination $backupDir
Log ('  backup: ' + $changelogPath)
Log ('  backup: ' + $docPath)
Log ('  backup: ' + $handoffPath)

# STEP 2: PATCH_FORMAT.md - add R18
Log 'STEP 2: PATCH_FORMAT.md R18'
$r18 = '| **R18** | Patches run via `powershell -File` inherit user cwd, not `$projectRoot`. Require `Set-Location -LiteralPath $projectRoot` after resolve, or all paths via `Join-Path $projectRoot`. Precedent: 0.6.0a STEP 1 failed on `Copy-Item CHANGELOG.md` from user cwd. | manual review |'
$old = '| manual, on 3rd fix |'
$new = $old + "`r`n" + $r18
Replace-Exact -Path $docPath -Old $old -New $new
$fmtVerify = [System.IO.File]::ReadAllText($docPath)
Assert ($fmtVerify -match 'R18') 'PATCH_FORMAT R18 missing after write'

# STEP 3: PATCH_FORMAT.md - update Test-Patch tool status
Log 'STEP 3: PATCH_FORMAT.md tool status'
$old = '| `tools/Test-Patch.ps1` | Extended linter (R4-R6, R13, R16) | P1 |'
$new = '| `tools/Test-Patch.ps1` | Pre-flight linter (R4, R5a, R6, R13, post-write) | ready (MVP v2) |'
Replace-Exact -Path $docPath -Old $old -New $new
$fmtVerify = [System.IO.File]::ReadAllText($docPath)
Assert ($fmtVerify -match 'ready \(MVP v2\)') 'PATCH_FORMAT tool status missing after write'

# STEP 4: PATCH_FORMAT.md - section 12 limitations
Log 'STEP 4: PATCH_FORMAT.md section 12'
$lim = @'

## 12. Test-Patch.ps1 -- known limitations (MVP v2)

- **R6** -- variable-path patches yield WARN `cannot verify`. All real patches use variables. Expected, not an error.
- **R5a** -- backup STEP number may be misattributed if the word `backup` appears in a previous STEP comment. Semantic check (backup <= first modify STEP) remains valid.
- **R13** -- threshold 3 misses `wmi`/`gwmi`/`gci`/`gps` (3-4 char PS 5.1 aliases). Deny-list = future work.
- **post-write** -- WARN not FAIL. Heuristic 2000-char window. Misses `[System.IO.File]::WriteAllText(` (regex bug, fix planned 0.6.0c). Here-string content inside `$tpContent = @'...'@` may add noise.
'@
$old = '| `tools/metrics.ps1` | Session metrics | P2 |'
$new = $old + $lim
Replace-Exact -Path $docPath -Old $old -New $new
$fmtVerify = [System.IO.File]::ReadAllText($docPath)
Assert ($fmtVerify -match 'known limitations') 'PATCH_FORMAT section 12 missing after write'

# STEP 5: HANDOFF.md - workflow integration
Log 'STEP 5: HANDOFF.md workflow'
$old = 'Step 3. AI writes a patch using tools/PATCH_TEMPLATE.ps1, sends it to the user. User: Ctrl+C -> accept-patch -> y -> Ctrl+V.'
$new = 'Step 3. AI writes a patch using tools/PATCH_TEMPLATE.ps1. AI runs tools/Test-Patch.ps1 -Path patches/{version}/patch_{version}.ps1 -- on FAIL, fix locally and do not send; on WARN, judge. Then sends to the user. User: Ctrl+C -> accept-patch -> y -> Ctrl+V.'
Replace-Exact -Path $handoffPath -Old $old -New $new
$handoffVerify = [System.IO.File]::ReadAllText($handoffPath)
Assert ($handoffVerify -match 'Test-Patch.ps1 -Path') 'HANDOFF step 3 update missing after write'

# STEP 6: CHANGELOG
Log 'STEP 6: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $entry = "## [$version] - $dateStr`r`n`r`n### Added`r`n- Test-Patch.ps1 integrated into workflow: HANDOFF.md Step 3 requires running linter before sending patches`r`n- PATCH_FORMAT.md R18: cwd inheritance for 'powershell -File' (0.6.0a precedent)`r`n- PATCH_FORMAT.md section 11: Test-Patch status -> ready (MVP v2)`r`n- PATCH_FORMAT.md section 12: known limitations of Test-Patch MVP v2 (R6/R5a/R13/post-write)`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.6.0b applied ==='
Log ('Backup: ' + $backupDir)
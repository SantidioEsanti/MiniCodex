# patch_1.0.0b-fix-root.ps1 - Fix R23 ($PSScriptRoot empty in param defaults) for 3 tools in ProjectTemplate

$version = '1.0.0b-fix-root'
$projectRoot = 'D:\AI\MiniCodex'
if ($PSScriptRoot) {
    $candidate = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    if (Test-Path -LiteralPath (Join-Path $candidate 'CHANGELOG.md')) { $projectRoot = $candidate }
}
Set-Location -LiteralPath $projectRoot
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')
$templateRoot = 'D:\AI\ProjectTemplate'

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
    if ($count -ne 1) { throw ('Replace-Exact: expected 1 in ' + $Path + ', found ' + $count) }
    $text = $text.Replace($Old, $New)
    [System.IO.File]::WriteAllText($Path, $text, [System.Text.UTF8Encoding]::new($false))
    Log ('  replace-exact OK: ' + (Split-Path $Path -Leaf))
}

Write-Host '=== MiniCodex patch 1.0.0b-fix-root STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$pfPath = Join-Path $projectRoot 'docs\PATCH_FORMAT.md'
$apPath = Join-Path $templateRoot 'tools\accept-patch.ps1'
$gcPath = Join-Path $templateRoot 'tools\get-context.ps1'
$hpPath = Join-Path $templateRoot 'tools\handoff-pack.ps1'
foreach ($p in @($changelogPath, $pfPath, $apPath, $gcPath, $hpPath)) {
    Assert (Test-Path -LiteralPath $p) ('missing: ' + $p)
    Copy-Item -LiteralPath $p -Destination $backupDir
}
Log '  backup: 5 files'

# STEP 2: accept-patch param default
Log 'STEP 2: accept-patch param'
Replace-Exact -Path $apPath `
    -Old "[string]`$ProjectRoot = (Resolve-Path (Join-Path `$PSScriptRoot '..')).Path," `
    -New "[string]`$ProjectRoot = '',"

# STEP 3: accept-patch body insert
Log 'STEP 3: accept-patch body'
$apAnchor = '$patchDir  = Join-Path $ProjectRoot (''patches\'' + $version)'
$apBlock = "if (-not `$ProjectRoot) {`r`n    if (-not `$PSScriptRoot) { throw 'ProjectRoot not set; pass -ProjectRoot explicitly' }`r`n    `$ProjectRoot = (Resolve-Path (Join-Path `$PSScriptRoot '..')).Path`r`n}`r`n`r`n" + $apAnchor
Replace-Exact -Path $apPath -Old $apAnchor -New $apBlock

# STEP 4: get-context param default
Log 'STEP 4: get-context param'
Replace-Exact -Path $gcPath `
    -Old "[string]`$ProjectRoot = (Resolve-Path (Join-Path `$PSScriptRoot '..')).Path" `
    -New "[string]`$ProjectRoot = ''"

# STEP 5: get-context body insert
Log 'STEP 5: get-context body'
$gcAnchor = '$resolved = Resolve-ProjectFile $File $ProjectRoot'
$gcBlock = "if (-not `$ProjectRoot) {`r`n    if (-not `$PSScriptRoot) { throw 'ProjectRoot not set; pass -ProjectRoot explicitly' }`r`n    `$ProjectRoot = (Resolve-Path (Join-Path `$PSScriptRoot '..')).Path`r`n}`r`n`r`n" + $gcAnchor
Replace-Exact -Path $gcPath -Old $gcAnchor -New $gcBlock

# STEP 6: handoff-pack param default
Log 'STEP 6: handoff-pack param'
Replace-Exact -Path $hpPath `
    -Old "[string]`$ProjectRoot = (Resolve-Path (Join-Path `$PSScriptRoot '..')).Path," `
    -New "[string]`$ProjectRoot = '',"

# STEP 7: handoff-pack body insert
Log 'STEP 7: handoff-pack body'
$hpAnchor = '$outPath = Join-Path $ProjectRoot $OutputDir'
$hpBlock = "if (-not `$ProjectRoot) {`r`n    if (-not `$PSScriptRoot) { throw 'ProjectRoot not set; pass -ProjectRoot explicitly' }`r`n    `$ProjectRoot = (Resolve-Path (Join-Path `$PSScriptRoot '..')).Path`r`n}`r`n`r`n" + $hpAnchor
Replace-Exact -Path $hpPath -Old $hpAnchor -New $hpBlock

# STEP 8: parse-check 3 tools
Log 'STEP 8: parse-check'
foreach ($p in @($apPath, $gcPath, $hpPath)) {
    $null = [ScriptBlock]::Create([System.IO.File]::ReadAllText($p))
    Log ('  parse OK: ' + (Split-Path $p -Leaf))
}

# STEP 9: PATCH_FORMAT R23
Log 'STEP 9: PATCH_FORMAT R23'
$r23 = '| **R23** | `$PSScriptRoot` / `$PSCommandPath` are NOT available inside `param()` default expressions (empty at evaluation time). For auto-detect, declare `[string]$ProjectRoot = ''''` in param, then in body: `if (-not $ProjectRoot) { ... Resolve-Path $PSScriptRoot ... }`. Precedent: 1.0.0a-init, 3 tools failed at first call in SmokeProject. | manual |'
$pfText = [System.IO.File]::ReadAllText($pfPath)
$pfAnchor = '| **R22** | Patch build gatekeeper MUST target'
$pfAnchorEnd = $pfText.IndexOf("`n", $pfText.IndexOf($pfAnchor)) + 1
Assert ($pfAnchorEnd -gt 0) 'R22 anchor not found in PATCH_FORMAT'
$pfText = $pfText.Substring(0, $pfAnchorEnd) + $r23 + "`r`n" + $pfText.Substring($pfAnchorEnd)
[System.IO.File]::WriteAllText($pfPath, $pfText, $utf8NoBom)
$pfVerify = [System.IO.File]::ReadAllText($pfPath)
Assert ($pfVerify -match 'R23.*PSScriptRoot.*param\(\)') 'PATCH_FORMAT R23 not added'

# STEP 10: CHANGELOG
Log 'STEP 10: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $entry = "## [$version] - $dateStr`r`n`r`n### Fixed`r`n- ProjectTemplate tools (accept-patch, get-context, handoff-pack): R23 - `$PSScriptRoot was empty in param() default, causing 'Join-Path: empty string' at first call in SmokeProject. Moved auto-detect to body: param default '' -> body check 'if (-not ProjectRoot) { ... }'.`r`n`r`n### Docs`r`n- PATCH_FORMAT.md section 9: R23 added (PSScriptRoot not available in param defaults).`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 1.0.0b-fix-root applied ==='
Log ('Backup: ' + $backupDir)
Log 'NEXT: re-create SmokeProject (delete old, New-Project again), then accept-patch -PreviewOnly to verify'
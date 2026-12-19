# patch_0.6.0c.ps1 - Test-Patch.ps1 v3: fix post-write regex for ::WriteAllText(; R13 note in section 12

$version = '0.6.0c'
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

Write-Host '=== MiniCodex patch 0.6.0c STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$docPath = Join-Path $projectRoot 'docs\PATCH_FORMAT.md'
$tpPath = Join-Path $projectRoot 'tools\Test-Patch.ps1'
Assert (Test-Path -LiteralPath $changelogPath) 'CHANGELOG.md missing'
Assert (Test-Path -LiteralPath $docPath) 'PATCH_FORMAT.md missing'
Assert (Test-Path -LiteralPath $tpPath) 'Test-Patch.ps1 missing'
Copy-Item -LiteralPath $changelogPath -Destination $backupDir
Copy-Item -LiteralPath $docPath -Destination $backupDir
Copy-Item -LiteralPath $tpPath -Destination $backupDir
Log ('  backup: ' + $changelogPath)
Log ('  backup: ' + $docPath)
Log ('  backup: ' + $tpPath)

# STEP 2: Fix post-write regex in Test-Patch.ps1
Log 'STEP 2: post-write regex'
$old = '$writeRx = [regex]::Matches($content, "(?m)(WriteAllText|Set-Content)\s")'
$new = '$writeRx = [regex]::Matches($content, "(?m)(WriteAllText|Set-Content)[\s(]")'
Replace-Exact -Path $tpPath -Old $old -New $new
$tpVerify = [System.IO.File]::ReadAllText($tpPath)
Assert ($tpVerify -match 'WriteAllText\|Set-Content\)\[\\s\(\]') 'Test-Patch.ps1 post-write regex not updated'

# STEP 3: PATCH_FORMAT.md section 12 - R13 note
Log 'STEP 3: PATCH_FORMAT.md R13 note'
$old = '- **R13** -- threshold 3 misses `wmi`/`gwmi`/`gci`/`gps` (3-4 char PS 5.1 aliases). Deny-list = future work.'
$new = '- **R13** -- tool threshold 3 (matches practice: `Log` is 3 and safe). Section 2 text says 4. Tool is intentionally permissive; manual review should verify 3-char names against built-in aliases (`gal`/`gci`/`gps`/`gcm`). Deny-list = future work.'
Replace-Exact -Path $docPath -Old $old -New $new
$docVerify = [System.IO.File]::ReadAllText($docPath)
Assert ($docVerify -match 'intentionally permissive') 'PATCH_FORMAT.md R13 note not added'

# STEP 4: CHANGELOG
Log 'STEP 4: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $entry = "## [$version] - $dateStr`r`n`r`n### Fixed`r`n- Test-Patch.ps1: post-write regex now catches `[System.IO.File]::WriteAllText(...)` and `WriteAllText(` call forms (previously only `WriteAllText ` statement form). False negative on 100% of ::-qualified writes.`r`n- PATCH_FORMAT.md section 12: R13 threshold discrepancy documented (tool=3, doc=4; tool intentionally permissive)`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.6.0c applied ==='
Log ('Backup: ' + $backupDir)
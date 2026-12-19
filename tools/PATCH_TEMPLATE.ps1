# patch_{version}.ps1
# {version} - {one-line title}
#   STEP 1: Backup.
#   STEP 2: {step}
#   STEP N: {step}
#   Final: CHANGELOG marker, summary.
# ASCII-only. Run via:
#   powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\patches\{version}\patch_{version}.ps1"
# Or via accept-patch runner:
#   powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\accept-patch.ps1"
#
# Helper naming (R13): function names must be >=4 chars, must not collide with
# built-in PS 5.1 aliases (h=Get-History, w=Where-Object, r=Invoke-History, ...).
# Use: Log, Assert, Replace-Exact, Replace-Regex-All, Replace-Regex-Once, Step.

Write-Host "=== MiniCodex patch {version} STARTING ===" -ForegroundColor Cyan

$ErrorActionPreference = 'Stop'
$version     = '{version}'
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
function Step([string]$msg) {
    Log ("STEP: " + $msg)
}
function Assert([bool]$cond, [string]$msg) {
    if (-not $cond) { throw ("ASSERT FAILED: " + $msg) }
}

# Replace-Exact: exactly one occurrence, else fail. Use for C#/XAML anchors.
function Replace-Exact([string]$content, [string]$old, [string]$new, [string]$tag) {
    $oldN     = $old     -replace "`r?`n", "`n"
    $newN     = $new     -replace "`r?`n", "`n"
    $contentN = $content -replace "`r?`n", "`n"
    $cnt = [regex]::Matches($contentN, [regex]::Escape($oldN)).Count
    Assert ($cnt -eq 1) ("anchor '" + $tag + "' matched " + $cnt + " times (expected 1)")
    Log ("  replace-exact OK: " + $tag)
    return (($contentN.Replace($oldN, $newN)) -replace "`n", "`r`n")
}

# Replace-Regex-All: expect exactly N matches (N >= 1), replace all.
# Use for identifier renames where count is known. Guards against over-match.
function Replace-Regex-All([string]$content, [string]$pattern, [string]$replacement, [int]$expectedCount, [string]$tag) {
    $cnt = [regex]::Matches($content, $pattern).Count
    Assert ($cnt -eq $expectedCount) ("regex '" + $tag + "' matched " + $cnt + " times (expected " + $expectedCount + ")")
    Log ("  replace-regex-all OK: " + $tag + " (" + $cnt + ")")
    return [regex]::Replace($content, $pattern, $replacement)
}

# Replace-Regex-Once: expect exactly 1 match, replace 1.
function Replace-Regex-Once([string]$content, [string]$pattern, [string]$replacement, [string]$tag) {
    $cnt = [regex]::Matches($content, $pattern).Count
    Assert ($cnt -eq 1) ("regex '" + $tag + "' matched " + $cnt + " times (expected 1)")
    Log ("  replace-regex-once OK: " + $tag)
    return [regex]::Replace($content, $pattern, $replacement)
}

Log ("=== MiniCodex patch " + $version + " ===")

# ============ STEP 1: Backup ============
Step "1: Backup"
foreach ($rel in @()) {
    if (-not $rel) { continue }
    $src = Join-Path $projectRoot ($rel -replace '/', '\')
    if (Test-Path -LiteralPath $src) {
        $dst = Join-Path $backupDir ($rel -replace '/', '\')
        New-Item -ItemType Directory -Force -Path (Split-Path $dst -Parent) | Out-Null
        Copy-Item -LiteralPath $src -Destination $dst -Force
        Log ("  backup: " + $rel)
    }
}

# ============ STEP 2..N: Work ============
Step "2: Work"
# Example (replace with actual changes):
# $path = Join-Path $projectRoot 'src\MiniCodex.App\SomeFile.cs'
# $c = [IO.File]::ReadAllText($path, $utf8NoBom)
# $c = Replace-Exact $c 'old exact block' 'new exact block' 'some-anchor'
# [IO.File]::WriteAllText($path, $c, $utf8NoBom)

# ============ Final: CHANGELOG ============
Step "Final: CHANGELOG"
$clPath = Join-Path $projectRoot 'CHANGELOG.md'
if (Test-Path -LiteralPath $clPath) {
    $cl = [IO.File]::ReadAllText($clPath, $utf8NoBom)
    $marker = "<!-- patch " + $version + " applied -->"
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG marker already present - skipping"
    } else {
        $entry = "`r`n## " + $version + " - {title}`r`n`r`n- {detail}`r`n" + $marker + "`r`n"
        [IO.File]::AppendAllText($clPath, $entry, $utf8NoBom)
        Log "  CHANGELOG appended"
    }
} else {
    Log "  CHANGELOG.md not found - marker not appended"
}

Log ("=== Patch " + $version + " applied ===")
Log ("Backup: " + $backupDir)
Write-Host ""
Write-Host ("Done. Backup: " + $backupDir) -ForegroundColor Green
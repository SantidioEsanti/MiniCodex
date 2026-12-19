# patch_0.5.8b.ps1
# 0.5.8b - build-release.ps1: read Version from csproj
#   Symptom: script was run without -Version, so the default "0.1.0-alpha"
#   was used, producing dist/MiniCodex-v0.1.0-alpha-win-x64.zip instead of
#   MiniCodex-v0.1.3-win-x64.zip.
#   Fix: default value of $Version becomes ""; if empty, parse <Version> from
#   MiniCodex.App.csproj. -Version explicit override still wins.
#   Not auto-deleting the mislabeled artifacts (user decides).
#
# ASCII-only. Run:
#   powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\patches\0.5.8b\patch_0.5.8b.ps1"

Write-Host "=== MiniCodex patch 0.5.8b STARTING ===" -ForegroundColor Cyan
Write-Host ("Script: " + $PSCommandPath)

$ErrorActionPreference = 'Stop'
$version     = '0.5.8b'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir    = Join-Path $projectRoot ('patches\' + $version)
$stamp       = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir   = Join-Path $projectRoot ('backups\' + $version + '_' + $stamp)
$logPath     = Join-Path $patchDir ('patch_' + $version + '.log')

if (-not (Test-Path $projectRoot)) { throw ("Project root not found: " + $projectRoot) }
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
    $cnt = [regex]::Matches($content, [regex]::Escape($old)).Count
    Assert ($cnt -eq 1) ("anchor '" + $tag + "' matched " + $cnt + " times (expected 1)")
    Log ("  replace-exact OK: " + $tag)
    return $content.Replace($old, $new)
}

Log ("=== MiniCodex patch " + $version + " ===")

$brPath = Join-Path $projectRoot 'build-release.ps1'
$clPath = Join-Path $projectRoot 'CHANGELOG.md'

Assert (Test-Path $brPath) ("Missing: " + $brPath)
Assert (Test-Path $clPath) ("Missing: " + $clPath)

# ================================================================
# STEP 1: Backup
# ================================================================
Log "STEP 1: Backup"
foreach ($rel in @('build-release.ps1','CHANGELOG.md')) {
    $src = Join-Path $projectRoot $rel
    if (Test-Path $src) {
        Copy-Item -LiteralPath $src -Destination (Join-Path $backupDir $rel) -Force
        Log ("  backup: " + $rel)
    }
}

# ================================================================
# STEP 2: Fix build-release.ps1
# ================================================================
Log "STEP 2: build-release.ps1"

$br = Get-Content -LiteralPath $brPath -Raw -Encoding UTF8

if ($br.Contains('if ([string]::IsNullOrWhiteSpace($Version))')) {
    Log "  already fixed - skipping (idempotent)"
} else {
    # 2a. param default "" (was "0.1.0-alpha")
    $oldParam = @'
param(
    [string]$Version = "0.1.0-alpha"
)
'@
    $newParam = @'
param(
    [string]$Version = ""
)
'@
    $br = Replace-Exact $br $oldParam $newParam "build-release.ps1: param default"

    # 2b. insert csproj-version resolution after $appCsproj line
    $oldAnchor = @'
$root = $PSScriptRoot
$appCsproj = Join-Path $root "src\MiniCodex.App\MiniCodex.App.csproj"
$dist = Join-Path $root "dist"
'@
    $newAnchor = @'
$root = $PSScriptRoot
$appCsproj = Join-Path $root "src\MiniCodex.App\MiniCodex.App.csproj"

# 0.5.8b: if -Version not provided, read <Version> from the app csproj.
# Explicit -Version on the command line still wins.
if ([string]::IsNullOrWhiteSpace($Version)) {
    if (-not (Test-Path -LiteralPath $appCsproj)) {
        Write-Host "ERROR: App csproj not found (needed for Version): $appCsproj"
        exit 1
    }
    $csprojContent = Get-Content -LiteralPath $appCsproj -Raw -Encoding UTF8
    $m = [regex]::Match($csprojContent, '<Version>\s*([^<]+?)\s*</Version>')
    if (-not $m.Success) {
        Write-Host "ERROR: could not read <Version> from csproj. Pass -Version explicitly."
        exit 1
    }
    $Version = $m.Groups[1].Value.Trim()
    Write-Host ("== Version from csproj: " + $Version + " ==")
}

$dist = Join-Path $root "dist"
'@
    $br = Replace-Exact $br $oldAnchor $newAnchor "build-release.ps1: csproj-version resolution"

    # 2c. sync .PARAMETER Version in header docs
    $oldHelp = @'
.PARAMETER Version
    Version string used in output zip filename. Default: 0.1.0-alpha.
'@
    $newHelp = @'
.PARAMETER Version
    Version string used in output zip filename. If omitted, read from
    MiniCodex.App.csproj <Version> tag.
'@
    $br = Replace-Exact $br $oldHelp $newHelp "build-release.ps1: header docs"

    Set-Content -LiteralPath $brPath -Value $br -Encoding UTF8 -NoNewline
    Log ("  written (" + $br.Length + " chars)")
}

# post-write verify
$brBack = Get-Content -LiteralPath $brPath -Raw -Encoding UTF8
Assert ($brBack.Contains('[string]$Version = ""')) "post-write: param default not changed"
Assert (-not $brBack.Contains('[string]$Version = "0.1.0-alpha"')) "post-write: old default still present"
Assert ($brBack.Contains('if ([string]::IsNullOrWhiteSpace($Version))')) "post-write: version-resolution block missing"
Assert ($brBack.Contains("'<Version>\s*([^<]+?)\s*</Version>'")) "post-write: csproj regex missing"
Assert ($brBack.Contains('Version from csproj')) "post-write: log line missing"
Log "  post-write verify OK"

# ================================================================
# STEP 3: CHANGELOG marker
# ================================================================
Log "STEP 3: CHANGELOG marker 0.5.8b"

$cl = Get-Content -LiteralPath $clPath -Raw -Encoding UTF8
if ($cl.Contains('<!-- patch 0.5.8b applied -->')) {
    Log "  marker already present - skipping"
} else {
    $clLines = @(
        '',
        '## 0.5.8b - build-release.ps1 version auto-detect',
        '',
        '- Symptom: running build-release.ps1 without -Version used the hardcoded default "0.1.0-alpha", producing dist/MiniCodex-v0.1.0-alpha-win-x64.zip for v0.1.3.',
        '- Fix: $Version default is now ""; if empty, <Version> is parsed from src/MiniCodex.App/MiniCodex.App.csproj. Explicit -Version on the command line still wins.',
        '<!-- patch 0.5.8b applied -->'
    )
    Add-Content -LiteralPath $clPath -Value ($clLines -join "`n") -Encoding UTF8
    Log "  CHANGELOG appended"
}

# ================================================================
# STEP 4: Report mislabeled artifacts (do not delete)
# ================================================================
Log "STEP 4: Report mislabeled dist artifacts"

$distDir = Join-Path $projectRoot 'dist'
if (Test-Path $distDir) {
    $stale = @(Get-ChildItem -LiteralPath $distDir -Filter 'MiniCodex-v0.1.0-alpha*' -ErrorAction SilentlyContinue)
    if ($stale.Count -gt 0) {
        Log ("  WARN: " + $stale.Count + " mislabeled artifact(s) in dist/:")
        foreach ($s in $stale) { Log ("    " + $s.Name) }
        Log "  To clean (recommended before rebuild):"
        Log "    Remove-Item `"$($distDir)\MiniCodex-v0.1.0-alpha-win-x64.zip`" -Force -ErrorAction SilentlyContinue"
        Log "    Remove-Item `"$($distDir)\MiniCodex-v0.1.0-alpha-win-x64`" -Recurse -Force -ErrorAction SilentlyContinue"
    } else {
        Log "  no stale v0.1.0-alpha artifacts in dist/"
    }
} else {
    Log "  dist/ does not exist yet"
}

Log ("=== Patch " + $version + " applied ===")
Log ("Backup: " + $backupDir)
Write-Host ""
Write-Host ("Done. Backup: " + $backupDir) -ForegroundColor Green
Write-Host "Next: clean stale artifact, then rebuild (build-release.ps1 picks up 0.1.3 from csproj)." -ForegroundColor Cyan
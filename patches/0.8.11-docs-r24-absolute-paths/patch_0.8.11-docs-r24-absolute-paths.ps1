# patch_0.8.11-docs-r24-absolute-paths.ps1 - Add R24 (absolute paths) to PATCH_FORMAT.md
Write-Host "=== MiniCodex patch 0.8.11-docs-r24-absolute-paths STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.11-docs-r24-absolute-paths'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$target        = Join-Path $projectRoot 'docs\PATCH_FORMAT.md'

New-Item -ItemType Directory -Path $patchDir  -Force | Out-Null
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
if (Test-Path $logPath) { Remove-Item -LiteralPath $logPath -Force }

function Log {
    param([string]$Message)
    $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Message"
    Write-Host $line
    [System.IO.File]::AppendAllText($logPath, "$line`r`n", (New-Object System.Text.UTF8Encoding($false)))
}

function Assert {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) {
        Log "ASSERT FAILED: $Message"
        throw $Message
    }
}

function Replace-Exact {
    param([string]$Content, [string]$Old, [string]$New, [int]$ExpectedCount = 1)
    $cnt = [regex]::Matches($Content, [regex]::Escape($Old)).Count
    if ($cnt -ne $ExpectedCount) {
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"
Log "target      = $target"

# STEP 1: Backup (R5, R6)
Log "STEP 1: backup PATCH_FORMAT.md"
$bkPath = Join-Path $backupDir "PATCH_FORMAT.md.bak_$version"
Copy-Item -LiteralPath $target -Destination $bkPath -Force
Log "  backed up -> $bkPath"

# STEP 2: Pre-flight (R21, A9)
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)
$sha = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
Log "  SHA256 prefix: $($sha.Substring(0,16))"

$cntR24 = [regex]::Matches($content, [regex]::Escape('| **R24** |')).Count
Log "  gate1: R24 row count = $cntR24 (must be 0)"
Assert ($cntR24 -eq 0) "R24 already present - patch may already be applied"

$cntR18 = [regex]::Matches($content, [regex]::Escape('| **R18** |')).Count
Log "  gate2: R18 row count = $cntR18 (must be 1)"
Assert ($cntR18 -eq 1) "R18 anchor count=$cntR18 - file changed unexpectedly"

# Detect line ending in file
$nl = "`r`n"
if ($content.Contains("`n") -and -not $content.Contains("`r`n")) { $nl = "`n" }
Log "  line-ending: $(if ($nl -eq "`r`n") { 'CRLF' } else { 'LF' })"

# STEP 3: insert R24 after R18 row
Log "STEP 3: insert R24 after R18 row"
$oldR18 = '| **R18** | Patches run via `powershell -File` inherit user cwd, not `$projectRoot`. Require `Set-Location -LiteralPath $projectRoot` after resolve, or all paths via `Join-Path $projectRoot`. Precedent: 0.6.0a STEP 1 failed on `Copy-Item CHANGELOG.md` from user cwd. | manual review |'
$r24    = '| **R24** | **All paths in PowerShell commands MUST be absolute. Relative paths are forbidden in patches, smoke commands, and workflow instructions.** Always prefix with `D:\AI\MiniCodex\` or use `Join-Path $projectRoot ...`. Precedent: 0.8.10 smoke `MSB1009` when `dotnet run --project src\...` was executed from `C:\Users\<user>`. | manual review |'
$newBlock = $oldR18 + $nl + $r24
$content = Replace-Exact -Content $content -Old $oldR18 -New $newBlock -ExpectedCount 1
Log "  inserted [R24 row]"

[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

# STEP 4: build gatekeeper (R19, R22, Debug; docs-only but consistent with 0.8.9 precedent)
Log "STEP 4: build gatekeeper (App.csproj, Debug; unchanged code, sanity)"
Push-Location $projectRoot
try {
    $buildOut = & dotnet build 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1
    $buildExit = $LASTEXITCODE
    foreach ($ln in $buildOut) {
        Write-Host $ln
        [System.IO.File]::AppendAllText($logPath, "$ln`r`n", (New-Object System.Text.UTF8Encoding($false)))
    }
} finally {
    Pop-Location
}
Assert ($buildExit -eq 0) "dotnet build failed (exit=$buildExit)"
Log "  build OK"

# STEP 5: CHANGELOG (R10)
Log "STEP 5: CHANGELOG prepend entry + marker"
$marker = '<!-- patch 0.8.11-docs-r24-absolute-paths applied -->'
$entry = @'
## 0.8.11 - R24: absolute paths in PowerShell commands

- PATCH_FORMAT.md R24 added: all PowerShell paths absolute, no relative.
- Covers patches, smoke commands, and workflow instructions.
- Precedent: 0.8.10 smoke MSB1009 when run from user cwd.

'@
if (Test-Path $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    if ($cl.Contains($marker)) {
        Log "  marker already present - skipping"
    } else {
        $cl2 = $entry + $marker + "`r`n`r`n" + $cl
        [System.IO.File]::WriteAllText($changelogPath, $cl2, (New-Object System.Text.UTF8Encoding($false)))
        Log "  prepended entry + marker"
    }
} else {
    Log "  WARN: CHANGELOG.md not found - skipping"
}

Log ""
Log "=== patch $version DONE ==="
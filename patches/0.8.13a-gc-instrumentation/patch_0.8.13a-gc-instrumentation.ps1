# patch_0.8.13a-gc-instrumentation.ps1 - Measure GC.Collect duration in PreviewGenerator finally
Write-Host "=== MiniCodex patch 0.8.13a-gc-instrumentation STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.13a-gc-instrumentation'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$target        = Join-Path $projectRoot 'src\MiniCodex.Core\Services\PreviewGenerator.cs'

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
Log "STEP 1: backup PreviewGenerator.cs"
$bkPath = Join-Path $backupDir "PreviewGenerator.cs.bak_$version"
Copy-Item -LiteralPath $target -Destination $bkPath -Force
Log "  backed up -> $bkPath"

# STEP 2: Pre-flight (R21, A1, A9)
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)
$sha = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
Log "  SHA256 prefix: $($sha.Substring(0,16)) (PACK expected: 4AB39C5D20A0B3A9)"
if ($sha.Substring(0,16) -ne '4AB39C5D20A0B3A9') {
    Log "  WARN: SHA256 differs from PACK; proceeding on anchor-gate only"
}

$oldGcLine = '            try { GC.Collect(GC.MaxGeneration, GCCollectionMode.Optimized, blocking: false); } catch { }'
$cnt1 = [regex]::Matches($content, [regex]::Escape($oldGcLine)).Count
Log "  gate1: GC.Collect line count = $cnt1 (must be 1)"
Assert ($cnt1 -eq 1) "GC.Collect line count=$cnt1 - already instrumented or changed"

$cnt2 = [regex]::Matches($content, [regex]::Escape('[PERF] GC.Collect took=')).Count
Log "  gate2: [PERF] GC.Collect marker count = $cnt2 (must be 0)"
Assert ($cnt2 -eq 0) "[PERF] GC.Collect already present - patch may already be applied"

$cnt3 = [regex]::Matches($content, [regex]::Escape('__sw')).Count
Log "  gate3: __sw token count = $cnt3 (must be 0)"
Assert ($cnt3 -eq 0) "__sw token already present - patch may already be applied"

# STEP 3: instrument GC.Collect (in-place, same try/catch structure)
Log "STEP 3: instrument GC.Collect with Stopwatch"
$newGcLine = '            try { var __sw = System.Diagnostics.Stopwatch.StartNew(); GC.Collect(GC.MaxGeneration, GCCollectionMode.Optimized, blocking: false); __sw.Stop(); Log.Info("[PERF] GC.Collect took=" + __sw.Elapsed.TotalMilliseconds.ToString("F2") + "ms tid=" + Environment.CurrentManagedThreadId + " model=" + modelId); } catch { }'
$content = Replace-Exact -Content $content -Old $oldGcLine -New $newGcLine -ExpectedCount 1
Log "  replaced [GC.Collect instrumentation]"

[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

# STEP 4: build gatekeeper (R19, R22, Debug)
Log "STEP 4: build gatekeeper (App.csproj, Debug)"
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
$marker = '<!-- patch 0.8.13a-gc-instrumentation applied -->'
$entry = @'
## 0.8.13a - GC.Collect instrumentation (measurement only, no fix)

- PreviewGenerator.cs:132 wrapped GC.Collect in Stopwatch, log [PERF] GC.Collect took=X.XXms tid=Y model=Z.
- Fact: existing call is GCCollectionMode.Optimized + blocking:false (already soft).
- Purpose: verify whether contention is real before any fix (PERF_BASELINE section 6 was hypothesis-only).
- Next: 0.8.13b fix or close-as-not-repro, decision driven by measurement.

'@
if (Test-Path $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    if ($cl.Contains($marker)) {
        Log "  marker already present - skipping CHANGELOG"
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
Write-Host ""
Write-Host "Smoke (run manually, R24 absolute path):"
Write-Host "  dotnet run --project 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'"
Write-Host ""
Write-Host "Then clear preview cache, reopen library, wait for storm, grep [PERF] GC.Collect."
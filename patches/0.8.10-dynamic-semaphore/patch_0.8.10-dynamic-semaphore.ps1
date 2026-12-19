# patch_0.8.10-dynamic-semaphore.ps1 - Adaptive preview concurrency (CPU-count aware)
Write-Host "=== MiniCodex patch 0.8.10-dynamic-semaphore STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.10-dynamic-semaphore'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$target        = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\LibraryViewModel.cs'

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
        $preview = $Old.Substring(0, [Math]::Min(60, $Old.Length))
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount. anchor prefix: '$preview'"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"
Log "target      = $target"

# STEP 1: Backup (R5, R6)
Log "STEP 1: backup LibraryViewModel.cs"
$bkPath = Join-Path $backupDir "LibraryViewModel.cs.bak_$version"
Copy-Item -LiteralPath $target -Destination $bkPath -Force
Log "  backed up -> $bkPath"

# STEP 2: Pre-flight (R21, A1, A9)
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)

$sha = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
Log "  SHA256 prefix: $($sha.Substring(0,16)) (PACK expected: D94F4FC65BFF75B1)"
if ($sha.Substring(0,16) -ne 'D94F4FC65BFF75B1') {
    Log "  WARN: SHA256 differs from PACK; proceeding on anchor-gate only"
}

$oldLine = '    private readonly SemaphoreSlim _previewSemaphore = new SemaphoreSlim(3, 3);'
$cnt = [regex]::Matches($content, [regex]::Escape($oldLine)).Count
Log "  gate1: semaphore-init anchor count = $cnt (must be 1)"
Assert ($cnt -eq 1) "semaphore init anchor count=$cnt - already applied or changed"

$cntHelper = [regex]::Matches($content, [regex]::Escape('ComputePreviewConcurrency')).Count
Log "  gate2: ComputePreviewConcurrency count = $cntHelper (must be 0)"
Assert ($cntHelper -eq 0) "ComputePreviewConcurrency already present - patch may already be applied"

$cntStatic = [regex]::Matches($content, [regex]::Escape('static LibraryViewModel()')).Count
Log "  gate3: static LibraryViewModel() count = $cntStatic (must be 0)"
Assert ($cntStatic -eq 0) "static LibraryViewModel() already exists - patch may already be applied"

# STEP 3: replace semaphore init
Log "STEP 3: replace preview semaphore init"
$newLine = '    private readonly SemaphoreSlim _previewSemaphore = new SemaphoreSlim(ComputePreviewConcurrency(), ComputePreviewConcurrency());'
$content = Replace-Exact -Content $content -Old $oldLine -New $newLine -ExpectedCount 1
Log "  replaced [dynamic preview concurrency]"

# STEP 4: insert static ctor + helper before the field
Log "STEP 4: insert static ctor + ComputePreviewConcurrency helper"
$insertBlock = @'
    static LibraryViewModel()
    {
        Log.Info($"Preview concurrency = {ComputePreviewConcurrency()} (cores={Environment.ProcessorCount})");
    }

    private static int ComputePreviewConcurrency()
    {
        // Reserve 1 core for UI thread; cap at 8 to bound peak memory (~2GB per Hy3D decode).
        return Math.Max(1, Math.Min(Environment.ProcessorCount - 1, 8));
    }

'@
$replacement = $insertBlock + $newLine
$content = Replace-Exact -Content $content -Old $newLine -New $replacement -ExpectedCount 1
Log "  inserted [static ctor + helper]"

[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

# STEP 5: build gatekeeper (R19, R22, Debug)
Log "STEP 5: build gatekeeper (App.csproj, Debug)"
Push-Location $projectRoot
try {
    $buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1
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

# STEP 6: CHANGELOG (R10)
Log "STEP 6: CHANGELOG prepend entry + marker"
$marker = '<!-- patch 0.8.10-dynamic-semaphore applied -->'
$entry = @'
## 0.8.10 - Adaptive preview concurrency (pre-v0.3.0)

- Preview semaphore sized via Math.Max(1, Math.Min(Environment.ProcessorCount - 1, 8)).
- 4 cores -> 3 (regression-free baseline). 2 cores -> 1 (OOM-safe). 32 cores -> 8 (utilization bound).
- Static ctor logs chosen concurrency once per process (PERF observability).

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
Write-Host "Smoke test (run manually):"
Write-Host "  dotnet run --project src\MiniCodex.App\MiniCodex.App.csproj"
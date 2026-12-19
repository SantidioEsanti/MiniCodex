# patch_0.8.1.2-profile-instrumentation.ps1 - Fix: exclude idle gaps from SlowFrame stats

$version = '0.8.1.2-profile-instrumentation'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.8.1.2-profile-instrumentation STARTING ==="
$ErrorActionPreference = 'Stop'

function Log {
    param([string]$msg)
    $line = '[' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '] ' + $msg
    Write-Host $line
    [System.IO.File]::AppendAllText($logPath, $line + [Environment]::NewLine, [System.Text.Encoding]::UTF8)
}

function Assert {
    param([bool]$cond, [string]$msg)
    if (-not $cond) { throw ("ASSERT FAILED: " + $msg) }
}

function Replace-Exact {
    param([string]$path, [string]$old, [string]$new, [string]$label)
    if (-not (Test-Path -LiteralPath $path)) { throw ("file missing: " + $path) }
    $bytes = [System.IO.File]::ReadAllBytes($path)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $content = [System.IO.File]::ReadAllText($path)
    $isCrlf = $content.Contains("`r`n")
    $contentNorm = $content -replace "`r`n", "`n"
    $oldNorm = $old -replace "`r`n", "`n"
    $newNorm = $new -replace "`r`n", "`n"
    $cnt = [regex]::Matches($contentNorm, [regex]::Escape($oldNorm)).Count
    Assert ($cnt -eq 1) ("Replace-Exact [" + $label + "]: expected 1, found " + $cnt)
    $newContentNorm = $contentNorm.Replace($oldNorm, $newNorm)
    $newContent = $newContentNorm
    if ($isCrlf) { $newContent = $newContent -replace "`n", "`r`n" }
    $enc = [System.Text.UTF8Encoding]::new($hasBom)
    [System.IO.File]::WriteAllText($path, $newContent, $enc)
    Log ("  replaced [" + $label + "]")
}

if (-not (Test-Path -LiteralPath $patchDir)) { New-Item -ItemType Directory -Force -Path $patchDir | Out-Null }
if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Force -Path $backupDir | Out-Null }
Set-Location -LiteralPath $projectRoot

$viewPath = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.axaml.cs'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log ("projectRoot=" + $projectRoot + " version=" + $version)
Log ("backupDir=" + $backupDir)

Log "STEP 1: backup"
Assert (Test-Path -LiteralPath $viewPath) ("missing " + $viewPath)
Copy-Item -LiteralPath $viewPath -Destination (Join-Path $backupDir 'LibraryView.axaml.cs') -Force
Log "  backup LibraryView.axaml.cs"
if (Test-Path -LiteralPath $changelogPath) {
    Copy-Item -LiteralPath $changelogPath -Destination (Join-Path $backupDir 'CHANGELOG.md') -Force
    Log "  backup CHANGELOG.md"
} else {
    Log "  CHANGELOG.md not found; skip backup"
}

Log "STEP 2: add idle gaps field and thresholds"
$fieldsOld = @'
    // --- PERF profile (0.8.1.1) slow frames ---
    private readonly List<long> _perfSlowFrames = new();
    private int _perfSlowFrameLogCount = 0;
    private int _perfLastGc2 = 0;

    public LibraryView()
'@
$fieldsNew = @'
    // --- PERF profile (0.8.1.1) slow frames ---
    private readonly List<long> _perfSlowFrames = new();
    private int _perfSlowFrameLogCount = 0;
    private int _perfLastGc2 = 0;

    // --- PERF profile (0.8.1.2) idle gap classification ---
    private readonly List<long> _perfIdleGaps = new();
    private const long PerfSlowFrameThresholdMs = 500;
    private const long PerfIdleGapThresholdMs = 5000;

    public LibraryView()
'@
Replace-Exact $viewPath $fieldsOld $fieldsNew "idle gap fields"

Log "STEP 3: OnPerfLayoutUpdated classify slow vs idle"
$onLayoutOld = @'
        var elapsed = _perfLayoutSw.ElapsedMilliseconds;
        _perfLayoutIntervals.Add(elapsed);
        _perfLayoutSw.Restart();
        if (elapsed >= 500)
        {
            _perfSlowFrames.Add(elapsed);
            if (_perfSlowFrameLogCount < 50)
            {
                _perfSlowFrameLogCount++;
                LogPerfSlowFrame(elapsed);
            }
        }
    }
'@
$onLayoutNew = @'
        var elapsed = _perfLayoutSw.ElapsedMilliseconds;
        _perfLayoutIntervals.Add(elapsed);
        _perfLayoutSw.Restart();
        if (elapsed >= PerfIdleGapThresholdMs)
        {
            _perfIdleGaps.Add(elapsed);
        }
        else if (elapsed >= PerfSlowFrameThresholdMs)
        {
            _perfSlowFrames.Add(elapsed);
            if (_perfSlowFrameLogCount < 50)
            {
                _perfSlowFrameLogCount++;
                LogPerfSlowFrame(elapsed);
            }
        }
    }
'@
Replace-Exact $viewPath $onLayoutOld $onLayoutNew "OnPerfLayoutUpdated classification"

Log "STEP 4: LogPerfLayoutSummary add idle summary"
$summaryOld = @'
    private void LogPerfSlowFrameSummary()
    {
        if (_perfSlowFrames.Count == 0)
        {
            Log.Info("[PERF] SlowFrameSummary count=0");
            return;
        }
        var sortedSlow = _perfSlowFrames.ToArray();
'@
$summaryNew = @'
    private void LogPerfSlowFrameSummary()
    {
        if (_perfIdleGaps.Count > 0)
        {
            var idleMax = 0L;
            var idleTotal = 0L;
            foreach (var v in _perfIdleGaps) { if (v > idleMax) idleMax = v; idleTotal += v; }
            Log.Info("[PERF] IdleGaps count=" + _perfIdleGaps.Count + " max=" + idleMax + "ms total=" + idleTotal + "ms");
        }
        else
        {
            Log.Info("[PERF] IdleGaps count=0");
        }
        if (_perfSlowFrames.Count == 0)
        {
            Log.Info("[PERF] SlowFrameSummary count=0");
            return;
        }
        var sortedSlow = _perfSlowFrames.ToArray();
'@
Replace-Exact $viewPath $summaryOld $summaryNew "SlowFrameSummary idle gaps"

Log "STEP 5: build gatekeeper (App.csproj R22)"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1 | Out-String
Log $buildOut
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 6: CHANGELOG prepend entry and marker"
if (Test-Path -LiteralPath $changelogPath) {
    $changelog = [System.IO.File]::ReadAllText($changelogPath)
    $marker = "<!-- patch 0.8.1.2-profile-instrumentation applied -->"
    if ($changelog.Contains($marker)) {
        Log "  marker already present; skip"
    } else {
        $date = Get-Date -Format 'yyyy-MM-dd'
        $entry = "## [$version] - $date`r`n`r`n### Fixed`r`n- SlowFrame instrumentation: LayoutUpdated elapsed >= 5000ms now classified as IdleGaps (separate list, excluded from SlowFrame statistics). Eliminates false-positive max in SlowFrameSummary during cold scan / idle periods. New log line: IdleGaps count=N max=Xms total=Yms.`r`n`r`n$marker`r`n`r`n"
        $bytes = [System.IO.File]::ReadAllBytes($changelogPath)
        $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
        $enc = [System.Text.UTF8Encoding]::new($hasBom)
        [System.IO.File]::WriteAllText($changelogPath, ($entry + $changelog), $enc)
        Log "  prepend entry + marker"
    }
} else {
    Log "  CHANGELOG.md not found; skip"
}

Log ""
Log "=== patch 0.8.1.2-profile-instrumentation DONE ==="
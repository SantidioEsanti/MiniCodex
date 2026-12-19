# patch_0.8.1.1-profile.ps1 - Profile slow frames (>500ms) in LibraryView LayoutUpdated

$version = '0.8.1.1-profile'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.8.1.1-profile STARTING ==="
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

Log "STEP 2: using System.Threading and PERF profile fields"
Replace-Exact $viewPath `
    "using System.Linq;`r`nusing Avalonia;" `
    "using System.Linq;`r`nusing System.Threading;`r`nusing Avalonia;" `
    "add using System.Threading"

$fieldsOld = @'
    private bool _perfLayoutFirst = true;

    public LibraryView()
    {
        InitializeComponent();
        LayoutUpdated += OnPerfLayoutUpdated;
        _perfLayoutSw.Start();
    }
'@
$fieldsNew = @'
    private bool _perfLayoutFirst = true;

    // --- PERF profile (0.8.1.1) slow frames ---
    private readonly List<long> _perfSlowFrames = new();
    private int _perfSlowFrameLogCount = 0;
    private int _perfLastGc2 = 0;

    public LibraryView()
    {
        InitializeComponent();
        LayoutUpdated += OnPerfLayoutUpdated;
        _perfLayoutSw.Start();
        _perfLastGc2 = GC.CollectionCount(2);
    }
'@
Replace-Exact $viewPath $fieldsOld $fieldsNew "PERF profile fields and constructor"

Log "STEP 3: OnPerfLayoutUpdated slow-frame detection and LogPerfSlowFrame method"
$onLayoutOld = @'
    private void OnPerfLayoutUpdated(object? sender, EventArgs e)
    {
        if (_perfLayoutFirst)
        {
            _perfLayoutFirst = false;
            _perfLayoutSw.Restart();
            return;
        }
        var elapsed = _perfLayoutSw.ElapsedMilliseconds;
        _perfLayoutIntervals.Add(elapsed);
        _perfLayoutSw.Restart();
    }
'@
$onLayoutNew = @'
    private void OnPerfLayoutUpdated(object? sender, EventArgs e)
    {
        if (_perfLayoutFirst)
        {
            _perfLayoutFirst = false;
            _perfLayoutSw.Restart();
            return;
        }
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

    private void LogPerfSlowFrame(long elapsedMs)
    {
        var vm = DataContext as LibraryViewModel;
        var cards = vm != null ? vm.Cards.Count : 0;
        var previewsDone = vm != null ? vm.PreviewsDone : 0;
        var previewsTotal = vm != null ? vm.PreviewsTotal : 0;
        var mem = Log.MemoryMb();
        var gc0 = GC.CollectionCount(0);
        var gc1 = GC.CollectionCount(1);
        var gc2 = GC.CollectionCount(2);
        var gc2Delta = gc2 - _perfLastGc2;
        _perfLastGc2 = gc2;
        var pending = ThreadPool.PendingWorkItemCount;
        var threads = ThreadPool.ThreadCount;
        Log.Info("[PERF] SlowFrame ms=" + elapsedMs + " cards=" + cards + " previews=" + previewsDone + "/" + previewsTotal + " mem=" + mem + "MB gc0=" + gc0 + " gc1=" + gc1 + " gc2=" + gc2 + " gc2_delta=" + gc2Delta + " threadpool_pending=" + pending + " threads=" + threads);
    }
'@
Replace-Exact $viewPath $onLayoutOld $onLayoutNew "OnPerfLayoutUpdated and LogPerfSlowFrame"

Log "STEP 4: LogPerfLayoutSummary extend with SlowFrameSummary"
$summaryOld = @'
        Log.Info("[PERF] LayoutSummary count=" + sorted.Length + " p50=" + p50 + "ms p95=" + p95 + "ms max=" + maxVal + "ms avg=" + avg + "ms");
    }
'@
$summaryNew = @'
        Log.Info("[PERF] LayoutSummary count=" + sorted.Length + " p50=" + p50 + "ms p95=" + p95 + "ms max=" + maxVal + "ms avg=" + avg + "ms");
        LogPerfSlowFrameSummary();
    }

    private void LogPerfSlowFrameSummary()
    {
        if (_perfSlowFrames.Count == 0)
        {
            Log.Info("[PERF] SlowFrameSummary count=0");
            return;
        }
        var sortedSlow = _perfSlowFrames.ToArray();
        Array.Sort(sortedSlow);
        var slowP50 = sortedSlow[(int)(sortedSlow.Length * 0.50)];
        var slowP95Idx = (int)(sortedSlow.Length * 0.95);
        if (slowP95Idx >= sortedSlow.Length) slowP95Idx = sortedSlow.Length - 1;
        var slowP95 = sortedSlow[slowP95Idx];
        var slowMax = sortedSlow[sortedSlow.Length - 1];
        Log.Info("[PERF] SlowFrameSummary count=" + sortedSlow.Length + " p50=" + slowP50 + "ms p95=" + slowP95 + "ms max=" + slowMax + "ms logged=" + _perfSlowFrameLogCount);
    }
'@
Replace-Exact $viewPath $summaryOld $summaryNew "LogPerfLayoutSummary extend"

Log "STEP 5: build gatekeeper (App.csproj R22)"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1 | Out-String
Log $buildOut
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 6: CHANGELOG prepend entry and marker"
if (Test-Path -LiteralPath $changelogPath) {
    $changelog = [System.IO.File]::ReadAllText($changelogPath)
    $marker = "<!-- patch 0.8.1.1-profile applied -->"
    if ($changelog.Contains($marker)) {
        Log "  marker already present; skip"
    } else {
        $date = Get-Date -Format 'yyyy-MM-dd'
        $entry = "## [$version] - $date`r`n`r`n### Added`r`n- LibraryView slow-frame profiling: LogPerfSlowFrame on LayoutUpdated >=500ms (cards, previews, memory, GC0/1/2, GC2 delta, ThreadPool pending/threads), LogPerfSlowFrameSummary on detach. Measurement only.`r`n`r`n$marker`r`n`r`n"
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
Log "=== patch 0.8.1.1-profile DONE ==="
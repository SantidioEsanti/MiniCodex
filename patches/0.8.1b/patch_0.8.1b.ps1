# patch_0.8.1b.ps1 - Baseline: LibraryView LayoutUpdated frame time measurement (temporary)

$version = '0.8.1b'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.8.1b STARTING ==="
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

Log "STEP 2: using System.Diagnostics"
Replace-Exact $viewPath `
    "using System.Collections.Generic;`r`nusing System.Linq;" `
    "using System.Collections.Generic;`r`nusing System.Diagnostics;`r`nusing System.Linq;" `
    "add using System.Diagnostics"

Log "STEP 3: PERF fields and constructor hook"
$ctorOld = @'
    private ModelCardViewModel? _lastClickedCard;

    public LibraryView()
    {
        InitializeComponent();
    }
'@
$ctorNew = @'
    private ModelCardViewModel? _lastClickedCard;

    // --- PERF baseline (0.8.1b) frame time ---
    private readonly Stopwatch _perfLayoutSw = new();
    private readonly List<long> _perfLayoutIntervals = new();
    private bool _perfLayoutFirst = true;

    public LibraryView()
    {
        InitializeComponent();
        LayoutUpdated += OnPerfLayoutUpdated;
        _perfLayoutSw.Start();
    }
'@
Replace-Exact $viewPath $ctorOld $ctorNew "constructor + PERF fields"

Log "STEP 4: OnPerfLayoutUpdated and LogPerfLayoutSummary methods"
$focusOld = @'
    private void OnFocusSearchRequested(object? sender, EventArgs e)
    {
        SearchBox?.Focus();
    }
'@
$focusNew = @'
    private void OnFocusSearchRequested(object? sender, EventArgs e)
    {
        SearchBox?.Focus();
    }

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

    private void LogPerfLayoutSummary()
    {
        if (_perfLayoutIntervals.Count == 0)
        {
            Log.Info("[PERF] LayoutSummary count=0");
            return;
        }
        var sorted = _perfLayoutIntervals.ToArray();
        Array.Sort(sorted);
        var p50 = sorted[(int)(sorted.Length * 0.50)];
        var p95Idx = (int)(sorted.Length * 0.95);
        if (p95Idx >= sorted.Length) p95Idx = sorted.Length - 1;
        var p95 = sorted[p95Idx];
        var maxVal = sorted[sorted.Length - 1];
        var sum = 0L;
        foreach (var v in sorted) sum += v;
        var avg = sum / sorted.Length;
        Log.Info("[PERF] LayoutSummary count=" + sorted.Length + " p50=" + p50 + "ms p95=" + p95 + "ms max=" + maxVal + "ms avg=" + avg + "ms");
    }
'@
Replace-Exact $viewPath $focusOld $focusNew "layout perf methods"

Log "STEP 5: unwire on detach and log summary"
$detOld = @'
    protected override async void OnDetachedFromVisualTree(Avalonia.VisualTreeAttachmentEventArgs e)
    {
        if (DataContext is LibraryViewModel vm)
        {
            vm.FocusSearchRequested -= OnFocusSearchRequested;
'@
$detNew = @'
    protected override async void OnDetachedFromVisualTree(Avalonia.VisualTreeAttachmentEventArgs e)
    {
        LayoutUpdated -= OnPerfLayoutUpdated;
        LogPerfLayoutSummary();
        if (DataContext is LibraryViewModel vm)
        {
            vm.FocusSearchRequested -= OnFocusSearchRequested;
'@
Replace-Exact $viewPath $detOld $detNew "unwire layout + summary on detach"

Log "STEP 6: OnLoaded stopwatch"
$olOld = @'
    protected override async void OnLoaded(RoutedEventArgs e)
    {
        base.OnLoaded(e);
        try
        {
            if (DataContext is LibraryViewModel vm)
            {
                Log.Info("[LibraryView] OnLoaded -> vm.LoadAsync");
                await vm.LoadAsync();
            }
        }
        catch (Exception ex) { Log.Exception("[LibraryView] OnLoaded failed", ex); }
    }
'@
$olNew = @'
    protected override async void OnLoaded(RoutedEventArgs e)
    {
        base.OnLoaded(e);
        try
        {
            if (DataContext is LibraryViewModel vm)
            {
                var perfSw = Stopwatch.StartNew();
                Log.Info("[LibraryView] OnLoaded -> vm.LoadAsync");
                await vm.LoadAsync();
                Log.Info("[PERF] OnLoaded vm.LoadAsync=" + perfSw.ElapsedMilliseconds + "ms");
            }
        }
        catch (Exception ex) { Log.Exception("[LibraryView] OnLoaded failed", ex); }
    }
'@
Replace-Exact $viewPath $olOld $olNew "OnLoaded stopwatch"

Log "STEP 7: build gatekeeper (App.csproj R22)"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1 | Out-String
Log $buildOut
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 8: CHANGELOG prepend entry and marker"
if (Test-Path -LiteralPath $changelogPath) {
    $changelog = [System.IO.File]::ReadAllText($changelogPath)
    $marker = "<!-- patch 0.8.1b applied -->"
    if ($changelog.Contains($marker)) {
        Log "  marker already present; skip"
    } else {
        $date = Get-Date -Format 'yyyy-MM-dd'
        $entry = "## [$version] - $date`r`n`r`n### Added`r`n- Baseline perf instrumentation in LibraryView: LayoutUpdated interval sampling, LogPerfLayoutSummary (p50/p95/max/avg on detach), OnLoaded vm.LoadAsync Stopwatch. Temporary; removed in 0.8.1.1.`r`n`r`n$marker`r`n`r`n"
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
Log "=== patch 0.8.1b DONE ==="
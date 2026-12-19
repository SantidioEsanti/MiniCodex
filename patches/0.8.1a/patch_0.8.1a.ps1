# patch_0.8.1a.ps1 - Baseline: LibraryViewModel (VM) perf instrumentation (measurement-only)

$version = '0.8.1a'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.8.1a STARTING ==="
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

$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\LibraryViewModel.cs'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log ("projectRoot=" + $projectRoot + " version=" + $version)
Log ("backupDir=" + $backupDir)

Log "STEP 1: backup"
Assert (Test-Path -LiteralPath $vmPath) ("missing " + $vmPath)
Copy-Item -LiteralPath $vmPath -Destination (Join-Path $backupDir 'LibraryViewModel.cs') -Force
Log "  backup LibraryViewModel.cs"
if (Test-Path -LiteralPath $changelogPath) {
    Copy-Item -LiteralPath $changelogPath -Destination (Join-Path $backupDir 'CHANGELOG.md') -Force
    Log "  backup CHANGELOG.md"
} else {
    Log "  CHANGELOG.md not found; skip backup"
}

Log "STEP 2: using System.Diagnostics and PERF marker"
Replace-Exact $vmPath `
    "using System.ComponentModel;`r`nusing System.Runtime.CompilerServices;" `
    "using System.ComponentModel;`r`nusing System.Diagnostics;`r`nusing System.Runtime.CompilerServices;" `
    "add using System.Diagnostics"

Replace-Exact $vmPath `
    "    private CancellationTokenSource _lifetimeCts = new CancellationTokenSource();" `
    "    private CancellationTokenSource _lifetimeCts = new CancellationTokenSource();`r`n`r`n    // --- PERF baseline (0.8.1a) instrumentation ---" `
    "add PERF marker"

Log "STEP 3: LoadAsync stopwatch and memory"
$loadOld = @'
    public async Task LoadAsync(CancellationToken ct = default)
    {
        Log.Info("[LibraryViewModel] LoadAsync begin");
        if (_models == null || _files == null || _previews == null)
        {
            SetStatus(StatusState.Scanning, 0, App.Loc?.Get("Library.ServicesNotInitialized") ?? "Services not initialized.");
            return;
        }
        IsBusy = true;
        try
        {
            SetStatus(StatusState.Loading);
            await RefreshIntegrationFlagsAsync(ct);
            _selectedTag = null; // Reset filter to "All Models" on load
            await LoadTagsAsync(ct);
            await LoadCollectionsAsync(ct);
            await ReloadModelsCoreAsync(ct);
        }
        finally { IsBusy = false; }
        Log.Info("[LibraryViewModel] LoadAsync done cards=" + Cards.Count);
    }
'@
$loadNew = @'
    public async Task LoadAsync(CancellationToken ct = default)
    {
        var perfSw = Stopwatch.StartNew();
        var memBefore = Log.MemoryMb();
        Log.Info("[LibraryViewModel] LoadAsync begin mem_before=" + memBefore + "MB");
        if (_models == null || _files == null || _previews == null)
        {
            SetStatus(StatusState.Scanning, 0, App.Loc?.Get("Library.ServicesNotInitialized") ?? "Services not initialized.");
            return;
        }
        IsBusy = true;
        try
        {
            SetStatus(StatusState.Loading);
            await RefreshIntegrationFlagsAsync(ct);
            _selectedTag = null; // Reset filter to "All Models" on load
            await LoadTagsAsync(ct);
            await LoadCollectionsAsync(ct);
            await ReloadModelsCoreAsync(ct);
        }
        finally { IsBusy = false; }
        var memAfter = Log.MemoryMb();
        Log.Info("[PERF] LoadAsync total=" + perfSw.ElapsedMilliseconds + "ms mem_before=" + memBefore + "MB mem_after=" + memAfter + "MB mem_delta=" + (memAfter - memBefore) + "MB cards=" + Cards.Count);
        Log.Info("[LibraryViewModel] LoadAsync done cards=" + Cards.Count);
    }
'@
Replace-Exact $vmPath $loadOld $loadNew "LoadAsync instrumentation"

Log "STEP 4: DebouncedSearchAsync stopwatch"
$searchOld = @'
    private async Task DebouncedSearchAsync()
    {
        _searchCts?.Cancel();
        _searchCts = new CancellationTokenSource();
        var ct = _searchCts.Token;
        try
        {
            await Task.Delay(200, ct);
            await ReloadModelsAsync(ct);
        }
        catch (OperationCanceledException) { }
    }
'@
$searchNew = @'
    private async Task DebouncedSearchAsync()
    {
        var perfSw = Stopwatch.StartNew();
        var perfQueryLen = SearchQuery?.Length ?? 0;
        _searchCts?.Cancel();
        _searchCts = new CancellationTokenSource();
        var ct = _searchCts.Token;
        var perfCancelled = false;
        try
        {
            await Task.Delay(200, ct);
            await ReloadModelsAsync(ct);
        }
        catch (OperationCanceledException) { perfCancelled = true; }
        finally
        {
            Log.Info("[PERF] Search total=" + perfSw.ElapsedMilliseconds + "ms query_len=" + perfQueryLen + " cancelled=" + perfCancelled + " cards=" + Cards.Count);
        }
    }
'@
Replace-Exact $vmPath $searchOld $searchNew "DebouncedSearchAsync instrumentation"

Log "STEP 5: ReloadModelsCore stopwatch and logs"
Replace-Exact $vmPath `
    "        if (_models == null || _files == null || _previews == null) return;`r`n        await _loadSemaphore.WaitAsync(ct);" `
    "        if (_models == null || _files == null || _previews == null) return;`r`n        var perfSw = Stopwatch.StartNew();`r`n        await _loadSemaphore.WaitAsync(ct);" `
    "ReloadModelsCore stopwatch start"

$psOld = @'
                        Avalonia.Threading.Dispatcher.UIThread.Post(() =>
                        {
                            PreviewsDone++;
                            UpdatePreviewsStatus();
                        });
'@
$psNew = @'
                        Avalonia.Threading.Dispatcher.UIThread.Post(() =>
                        {
                            PreviewsDone++;
                            UpdatePreviewsStatus();
                            if (PreviewsDone == PreviewsTotal && PreviewsTotal > 0)
                            {
                                Log.Info("[PERF] PreviewStorm all_done count=" + PreviewsTotal + " since_reload=" + perfSw.ElapsedMilliseconds + "ms");
                            }
                        });
'@
Replace-Exact $vmPath $psOld $psNew "PreviewStorm transition"

$rcOld = @'
            UpdatePreviewsStatus();
            Raise(nameof(IsEmpty));
        }
        catch (Exception ex)
        {
            Log.Exception("[LibraryViewModel] ReloadModelsCoreAsync failed", ex);
        }
'@
$rcNew = @'
            UpdatePreviewsStatus();
            Raise(nameof(IsEmpty));
            Log.Info("[PERF] ReloadModelsCore cards_built=" + perfSw.ElapsedMilliseconds + "ms cards=" + models.Count);
        }
        catch (Exception ex)
        {
            Log.Exception("[LibraryViewModel] ReloadModelsCoreAsync failed", ex);
        }
'@
Replace-Exact $vmPath $rcOld $rcNew "ReloadModelsCore cards_built"

Log "STEP 6: DoScanAsync stopwatch and logs"
Replace-Exact $vmPath `
    "    private async Task DoScanAsync(List<string> folderList, CancellationToken ct)`r`n    {`r`n        IsBusy = true;" `
    "    private async Task DoScanAsync(List<string> folderList, CancellationToken ct)`r`n    {`r`n        var perfSw = Stopwatch.StartNew();`r`n        long perfScannerMs = 0;`r`n        var memBefore = Log.MemoryMb();`r`n        IsBusy = true;" `
    "DoScanAsync stopwatch start"

$scanSwOld = @'
            await _scanner!.ScanAsync(folderList, progress, ct);
        }
        catch (Exception ex) { Log.Exception("[LibraryViewModel] DoScanAsync exception", ex); }
'@
$scanSwNew = @'
            await _scanner!.ScanAsync(folderList, progress, ct);
            perfScannerMs = perfSw.ElapsedMilliseconds;
        }
        catch (Exception ex) { Log.Exception("[LibraryViewModel] DoScanAsync exception", ex); }
'@
Replace-Exact $vmPath $scanSwOld $scanSwNew "DoScanAsync scanner ms"

$dsOld = @'
            try { await LoadTagsAsync(ct); } catch { }
            try { await ReloadModelsCoreAsync(ct); } catch { }
            IsBusy = false;
        }
    }
'@
$dsNew = @'
            try { await LoadTagsAsync(ct); } catch { }
            try { await ReloadModelsCoreAsync(ct); } catch { }
            IsBusy = false;
            var memAfter = Log.MemoryMb();
            Log.Info("[PERF] Scan total=" + perfSw.ElapsedMilliseconds + "ms scanner=" + perfScannerMs + "ms reload=" + (perfSw.ElapsedMilliseconds - perfScannerMs) + "ms mem_delta=" + (memAfter - memBefore) + "MB cards=" + Cards.Count);
        }
    }
'@
Replace-Exact $vmPath $dsOld $dsNew "DoScanAsync final log"

Log "STEP 7: build gatekeeper (App.csproj R22)"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1 | Out-String
Log $buildOut
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 8: CHANGELOG prepend entry and marker"
if (Test-Path -LiteralPath $changelogPath) {
    $changelog = [System.IO.File]::ReadAllText($changelogPath)
    $marker = "<!-- patch 0.8.1a applied -->"
    if ($changelog.Contains($marker)) {
        Log "  marker already present; skip"
    } else {
        $date = Get-Date -Format 'yyyy-MM-dd'
        $entry = "## [$version] - $date`r`n`r`n### Added`r`n- Baseline perf instrumentation in LibraryViewModel (LoadAsync, DebouncedSearchAsync, ReloadModelsCoreAsync, DoScanAsync). Measurement only, no behavior change.`r`n`r`n$marker`r`n`r`n"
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
Log "=== patch 0.8.1a DONE ==="
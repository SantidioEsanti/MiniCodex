# patch_0.8.7a-card-reuse.ps1 - Fix: reuse ModelCardViewModel by Model.Id in reload, skip re-decode

$version = '0.8.7a-card-reuse'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.8.7a-card-reuse STARTING ==="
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

$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardViewModel.cs'
$libVmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\LibraryViewModel.cs'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log ("projectRoot=" + $projectRoot + " version=" + $version)
Log ("backupDir=" + $backupDir)

Log "STEP 1: backup"
Assert (Test-Path -LiteralPath $vmPath) ("missing " + $vmPath)
Assert (Test-Path -LiteralPath $libVmPath) ("missing " + $libVmPath)
Copy-Item -LiteralPath $vmPath -Destination (Join-Path $backupDir 'ModelCardViewModel.cs') -Force
Copy-Item -LiteralPath $libVmPath -Destination (Join-Path $backupDir 'LibraryViewModel.cs') -Force
Log "  backup ModelCardViewModel.cs"
Log "  backup LibraryViewModel.cs"
if (Test-Path -LiteralPath $changelogPath) {
    Copy-Item -LiteralPath $changelogPath -Destination (Join-Path $backupDir 'CHANGELOG.md') -Force
    Log "  backup CHANGELOG.md"
} else {
    Log "  CHANGELOG.md not found; skip backup"
}

Log "STEP 2: add RefreshFromModel to ModelCardViewModel"
$refreshAnchor = @'
    public bool HasRotation => _previews.All(b => b != null);
'@
$refreshNew = @'
    public bool HasRotation => _previews.All(b => b != null);

    public void RefreshFromModel(Model fresh)
    {
        if (fresh == null) return;
        if (ReferenceEquals(Model, fresh)) return;
        if (Model.Id != fresh.Id) return;

        var titleChanged = Model.Title != fresh.Title;
        var statusChanged = Model.Status != fresh.Status;

        Model.Title = fresh.Title;
        Model.Status = fresh.Status;
        Model.Author = fresh.Author;
        Model.SourceUrl = fresh.SourceUrl;
        Model.Difficulty = fresh.Difficulty;
        Model.Notes = fresh.Notes;
        Model.RealHeightMm = fresh.RealHeightMm;
        Model.ModelHeightMm = fresh.ModelHeightMm;
        Model.ScaleRatio = fresh.ScaleRatio;
        Model.OrientationJson = fresh.OrientationJson;
        Model.UpdatedAt = fresh.UpdatedAt;

        if (titleChanged) Raise(nameof(Title));
        if (statusChanged) Raise(nameof(StatusText));
    }
'@
Replace-Exact $vmPath $refreshAnchor $refreshNew "RefreshFromModel"

Log "STEP 3: rewrite ReloadModelsCoreAsync with diff-based card reuse"
$reloadOld = @'
            Cards.Clear();
            _lastClickedIndex = -1;
            SelectedCards.Clear();
            Raise(nameof(SelectedCount));
            Raise(nameof(HasSelection));
            Raise(nameof(IsMultiSelection));
            PreviewsDone = 0;
            PreviewsTotal = models.Count;
            Log.Info("[LibraryViewModel] ReloadModels cards=" + models.Count);

            var lifetimeToken = _lifetimeCts.Token;
            foreach (var m in models)
            {
                var card = new ModelCardViewModel(m, OnOpenRequested, OnAddTagForModel, OnRemoveFromLibrary,
                    _integration, _hasSlicer, _hasEditor, OnCardClickedInternal, AppServices.BitmapCache);
                Cards.Add(card);

                _ = Task.Run(async () =>
                {
                    if (lifetimeToken.IsCancellationRequested) return;
                    await _previewSemaphore.WaitAsync(lifetimeToken).ConfigureAwait(false);
                    try
                    {
                        if (lifetimeToken.IsCancellationRequested) return;
                        await card.LoadDetailsAsync(_files, _previews, lifetimeToken).ConfigureAwait(false);
                    }
                    catch (OperationCanceledException) { }
                    catch (Exception ex) { Log.Exception("[LibraryViewModel] LoadDetails failed", ex); }
                    finally
                    {
                        _previewSemaphore.Release();
                        Avalonia.Threading.Dispatcher.UIThread.Post(() =>
                        {
                            if (myGen != _reloadGeneration) return;
                            PreviewsDone++;
                            UpdatePreviewsStatus();
                            if (PreviewsDone == PreviewsTotal && PreviewsTotal > 0)
                            {
                                Log.Info("[PERF] PreviewStorm all_done count=" + PreviewsTotal + " since_reload=" + perfSw.ElapsedMilliseconds + "ms");
                            }
                        });
                    }
                }, lifetimeToken);
            }

            UpdatePreviewsStatus();
            Raise(nameof(IsEmpty));
            Log.Info("[PERF] ReloadModelsCore cards_built=" + perfSw.ElapsedMilliseconds + "ms cards=" + models.Count);
'@
$reloadNew = @'
            var existingById = new Dictionary<string, ModelCardViewModel>(Cards.Count);
            foreach (var c in Cards) existingById[c.Model.Id] = c;
            Cards.Clear();
            _lastClickedIndex = -1;
            SelectedCards.Clear();
            Raise(nameof(SelectedCount));
            Raise(nameof(HasSelection));
            Raise(nameof(IsMultiSelection));

            var lifetimeToken = _lifetimeCts.Token;
            int keptCount = 0;
            var cardsToLoad = new List<ModelCardViewModel>();

            foreach (var m in models)
            {
                if (existingById.TryGetValue(m.Id, out var existing))
                {
                    existing.RefreshFromModel(m);
                    Cards.Add(existing);
                    if (existing.HasRotation)
                    {
                        keptCount++;
                    }
                    else
                    {
                        cardsToLoad.Add(existing);
                    }
                }
                else
                {
                    var card = new ModelCardViewModel(m, OnOpenRequested, OnAddTagForModel, OnRemoveFromLibrary,
                        _integration, _hasSlicer, _hasEditor, OnCardClickedInternal, AppServices.BitmapCache);
                    Cards.Add(card);
                    cardsToLoad.Add(card);
                }
            }

            PreviewsDone = keptCount;
            PreviewsTotal = models.Count;
            Log.Info("[LibraryViewModel] ReloadModels cards=" + models.Count + " kept=" + keptCount + " load=" + cardsToLoad.Count);

            foreach (var card in cardsToLoad)
            {
                _ = Task.Run(async () =>
                {
                    if (lifetimeToken.IsCancellationRequested) return;
                    await _previewSemaphore.WaitAsync(lifetimeToken).ConfigureAwait(false);
                    try
                    {
                        if (lifetimeToken.IsCancellationRequested) return;
                        await card.LoadDetailsAsync(_files, _previews, lifetimeToken).ConfigureAwait(false);
                    }
                    catch (OperationCanceledException) { }
                    catch (Exception ex) { Log.Exception("[LibraryViewModel] LoadDetails failed", ex); }
                    finally
                    {
                        _previewSemaphore.Release();
                        Avalonia.Threading.Dispatcher.UIThread.Post(() =>
                        {
                            if (myGen != _reloadGeneration) return;
                            PreviewsDone++;
                            UpdatePreviewsStatus();
                            if (PreviewsDone == PreviewsTotal && PreviewsTotal > 0)
                            {
                                Log.Info("[PERF] PreviewStorm all_done count=" + PreviewsTotal + " kept=" + keptCount + " since_reload=" + perfSw.ElapsedMilliseconds + "ms");
                            }
                        });
                    }
                }, lifetimeToken);
            }

            UpdatePreviewsStatus();
            Raise(nameof(IsEmpty));
            if (PreviewsDone == PreviewsTotal && PreviewsTotal > 0)
            {
                Log.Info("[PERF] PreviewStorm all_done count=" + PreviewsTotal + " kept=" + keptCount + " since_reload=" + perfSw.ElapsedMilliseconds + "ms (immediate)");
            }
            Log.Info("[PERF] ReloadModelsCore cards_built=" + perfSw.ElapsedMilliseconds + "ms cards=" + models.Count + " kept=" + keptCount);
'@
Replace-Exact $libVmPath $reloadOld $reloadNew "ReloadModelsCore diff-based reuse"

Log "STEP 4: build gatekeeper (App.csproj R22)"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1 | Out-String
Log $buildOut
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 5: CHANGELOG prepend entry and marker"
if (Test-Path -LiteralPath $changelogPath) {
    $changelog = [System.IO.File]::ReadAllText($changelogPath)
    $marker = "<!-- patch 0.8.7a-card-reuse applied -->"
    if ($changelog.Contains($marker)) {
        Log "  marker already present; skip"
    } else {
        $date = Get-Date -Format 'yyyy-MM-dd'
        $entry = "## [$version] - $date`r`n`r`n### Fixed`r`n- Library reload now reuses existing ModelCardViewModel by Model.Id instead of recreating all cards. Bitmaps and loaded details preserved. Warm reload of 1000 cards expected to drop from 2.5-5s to ~100-300ms when all cards cached. Partial-state cards (no HasRotation) fall back to LoadDetailsAsync. RefreshFromModel copies mutable Model fields and raises Title/StatusText bindings.`r`n`r`n$marker`r`n`r`n"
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
Log "=== patch 0.8.7a-card-reuse DONE ==="
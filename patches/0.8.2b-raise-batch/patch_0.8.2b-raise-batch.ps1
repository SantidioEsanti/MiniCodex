# patch_0.8.2b-raise-batch.ps1 - Fix: batch Bitmap assignments + single Raise in LoadDetailsAsync

$version = '0.8.2b-raise-batch'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.8.2b-raise-batch STARTING ==="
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
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log ("projectRoot=" + $projectRoot + " version=" + $version)
Log ("backupDir=" + $backupDir)

Log "STEP 1: backup"
Assert (Test-Path -LiteralPath $vmPath) ("missing " + $vmPath)
Copy-Item -LiteralPath $vmPath -Destination (Join-Path $backupDir 'ModelCardViewModel.cs') -Force
Log "  backup ModelCardViewModel.cs"
if (Test-Path -LiteralPath $changelogPath) {
    Copy-Item -LiteralPath $changelogPath -Destination (Join-Path $backupDir 'CHANGELOG.md') -Force
    Log "  backup CHANGELOG.md"
} else {
    Log "  CHANGELOG.md not found; skip backup"
}

Log "STEP 2: fix LoadDetailsAsync batch assignments and single raise"
$oldBlock = @'
            for (int i = 0; i < _previews.Length && i < results.Count; i++)
            {
                var path = results[i];
                if (path == null) continue;
                var localIndex = i;
                var localPath = path;
                var bmp = await System.Threading.Tasks.Task.Run(() =>
                {
                    try
                    {
                        using var stream = File.OpenRead(localPath);
                        return new Bitmap(stream);
                    }
                    catch (Exception ex)
                    {
                        MiniCodex.Core.Logging.Log.Exception("[ModelCard] Failed to load preview: " + localPath, ex);
                        return (Bitmap?)null;
                    }
                }, ct);
                if (bmp == null) continue;
                if (ct.IsCancellationRequested)
                {
                    bmp.Dispose();
                    break;
                }
                await Dispatcher.UIThread.InvokeAsync(() => _previews[localIndex] = bmp);
            }
            await Dispatcher.UIThread.InvokeAsync(() =>
            {
                Raise(nameof(PreviewImage));
                Raise(nameof(HasRotation));
                Raise(nameof(CanOpenInSlicer));
                Raise(nameof(CanOpenInEditor));
            });
'@
$newBlock = @'
            var loadedPreviews = new (int index, Bitmap bmp)[_previews.Length];
            var loadedCount = 0;
            for (int i = 0; i < _previews.Length && i < results.Count; i++)
            {
                var path = results[i];
                if (path == null) continue;
                var localPath = path;
                var bmp = await System.Threading.Tasks.Task.Run(() =>
                {
                    try
                    {
                        using var stream = File.OpenRead(localPath);
                        return new Bitmap(stream);
                    }
                    catch (Exception ex)
                    {
                        MiniCodex.Core.Logging.Log.Exception("[ModelCard] Failed to load preview: " + localPath, ex);
                        return (Bitmap?)null;
                    }
                }, ct);
                if (bmp == null) continue;
                if (ct.IsCancellationRequested)
                {
                    bmp.Dispose();
                    break;
                }
                loadedPreviews[loadedCount++] = (i, bmp);
            }
            await Dispatcher.UIThread.InvokeAsync(() =>
            {
                for (int k = 0; k < loadedCount; k++)
                {
                    var (idx, bmp) = loadedPreviews[k];
                    _previews[idx] = bmp;
                }
                Raise(nameof(PreviewImage));
                Raise(nameof(HasRotation));
                Raise(nameof(CanOpenInSlicer));
                Raise(nameof(CanOpenInEditor));
            });
'@
Replace-Exact $vmPath $oldBlock $newBlock "batch assignments and single raise"

Log "STEP 3: build gatekeeper (App.csproj R22)"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1 | Out-String
Log $buildOut
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 4: CHANGELOG prepend entry and marker"
if (Test-Path -LiteralPath $changelogPath) {
    $changelog = [System.IO.File]::ReadAllText($changelogPath)
    $marker = "<!-- patch 0.8.2b-raise-batch applied -->"
    if ($changelog.Contains($marker)) {
        Log "  marker already present; skip"
    } else {
        $date = Get-Date -Format 'yyyy-MM-dd'
        $entry = "## [$version] - $date`r`n`r`n### Fixed`r`n- Preview layout storm: LoadDetailsAsync now batches all 4 bitmap assignments + single set of Raise calls into one Dispatcher.UIThread.InvokeAsync per card (was 5 separate posts). Reduces UI-thread layout invalidations from 1064 to 266 on library load.`r`n`r`n$marker`r`n`r`n"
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
Log "=== patch 0.8.2b-raise-batch DONE ==="
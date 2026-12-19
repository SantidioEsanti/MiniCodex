# patch_0.8.4a-previews-count-fix.ps1 - Fix: previews done count accumulation across reloads

$version = '0.8.4a-previews-count-fix'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.8.4a-previews-count-fix STARTING ==="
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

Log "STEP 2: add reload generation field"
$fieldOld = @'
    private CancellationTokenSource _lifetimeCts = new CancellationTokenSource();

    // --- PERF baseline (0.8.1a) instrumentation ---
'@
$fieldNew = @'
    private CancellationTokenSource _lifetimeCts = new CancellationTokenSource();
    private int _reloadGeneration = 0;

    // --- PERF baseline (0.8.1a) instrumentation ---
'@
Replace-Exact $vmPath $fieldOld $fieldNew "reload generation field"

Log "STEP 3: capture generation at start of ReloadModelsCoreAsync try block"
$captureOld = @'
        try
        {
            var models = await _models.SearchAsync(
                string.IsNullOrWhiteSpace(SearchQuery) ? null : SearchQuery,
                FilterTagIds, ct);
'@
$captureNew = @'
        try
        {
            var myGen = Interlocked.Increment(ref _reloadGeneration);
            var models = await _models.SearchAsync(
                string.IsNullOrWhiteSpace(SearchQuery) ? null : SearchQuery,
                FilterTagIds, ct);
'@
Replace-Exact $vmPath $captureOld $captureNew "generation capture"

Log "STEP 4: guard previews done increment by generation"
$guardOld = @'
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
$guardNew = @'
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
'@
Replace-Exact $vmPath $guardOld $guardNew "generation guard"

Log "STEP 5: build gatekeeper (App.csproj R22)"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1 | Out-String
Log $buildOut
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 6: CHANGELOG prepend entry and marker"
if (Test-Path -LiteralPath $changelogPath) {
    $changelog = [System.IO.File]::ReadAllText($changelogPath)
    $marker = "<!-- patch 0.8.4a-previews-count-fix applied -->"
    if ($changelog.Contains($marker)) {
        Log "  marker already present; skip"
    } else {
        $date = Get-Date -Format 'yyyy-MM-dd'
        $entry = "## [$version] - $date`r`n`r`n### Fixed`r`n- Previews done counter accumulation across reloads: ReloadModelsCoreAsync now increments a generation counter (Interlocked); Dispatcher.UIThread.Post callbacks from stale reloads are skipped (guard: myGen != _reloadGeneration). Fixes previews=X/Y showing 2x/3x total after multiple Settings-Library switches. Also prevents stale PreviewStorm all_done logs.`r`n`r`n$marker`r`n`r`n"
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
Log "=== patch 0.8.4a-previews-count-fix DONE ==="
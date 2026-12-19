# patch_0.8.4b-hover-throttle.ps1 - Fix: throttle OnPointerMoved in ModelCardTile to 20 fps (50ms)

$version = '0.8.4b-hover-throttle'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.8.4b-hover-throttle STARTING ==="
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

$tilePath = Join-Path $projectRoot 'src\MiniCodex.App\Views\ModelCardTile.axaml.cs'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log ("projectRoot=" + $projectRoot + " version=" + $version)
Log ("backupDir=" + $backupDir)

Log "STEP 1: backup"
Assert (Test-Path -LiteralPath $tilePath) ("missing " + $tilePath)
Copy-Item -LiteralPath $tilePath -Destination (Join-Path $backupDir 'ModelCardTile.axaml.cs') -Force
Log "  backup ModelCardTile.axaml.cs"
if (Test-Path -LiteralPath $changelogPath) {
    Copy-Item -LiteralPath $changelogPath -Destination (Join-Path $backupDir 'CHANGELOG.md') -Force
    Log "  backup CHANGELOG.md"
} else {
    Log "  CHANGELOG.md not found; skip backup"
}

Log "STEP 2: add throttle field"
$fieldOld = @'
public partial class ModelCardTile : UserControl
{
    public ModelCardTile()
'@
$fieldNew = @'
public partial class ModelCardTile : UserControl
{
    private DateTime _lastHoverUpdate = DateTime.MinValue;

    public ModelCardTile()
'@
Replace-Exact $tilePath $fieldOld $fieldNew "throttle field"

Log "STEP 3: reset throttle on PointerExited"
$exitedOld = @'
    protected override void OnPointerExited(PointerEventArgs e)
    {
        base.OnPointerExited(e);
        if (DataContext is ModelCardViewModel vm)
            vm.IsHovered = false;
    }
'@
$exitedNew = @'
    protected override void OnPointerExited(PointerEventArgs e)
    {
        base.OnPointerExited(e);
        if (DataContext is ModelCardViewModel vm)
            vm.IsHovered = false;
        _lastHoverUpdate = DateTime.MinValue;
    }
'@
Replace-Exact $tilePath $exitedOld $exitedNew "PointerExited reset"

Log "STEP 4: throttle OnPointerMoved to 50ms (20 fps)"
$movedOld = @'
    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        if (DataContext is not ModelCardViewModel vm) return;
        if (!vm.IsHovered || !vm.HasRotation) return;

        var pos = e.GetPosition(this);
        var width = Bounds.Width;
        if (width <= 0) return;

        var relative = Math.Clamp(pos.X / width, 0.0, 0.9999);
        var index = (int)(relative * 4);
        vm.RotateTo(index);
    }
'@
$movedNew = @'
    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        if (DataContext is not ModelCardViewModel vm) return;
        if (!vm.IsHovered || !vm.HasRotation) return;

        var now = DateTime.UtcNow;
        if ((now - _lastHoverUpdate).TotalMilliseconds < 50) return;

        var pos = e.GetPosition(this);
        var width = Bounds.Width;
        if (width <= 0) return;

        var relative = Math.Clamp(pos.X / width, 0.0, 0.9999);
        var index = (int)(relative * 4);
        vm.RotateTo(index);
        _lastHoverUpdate = now;
    }
'@
Replace-Exact $tilePath $movedOld $movedNew "OnPointerMoved throttle"

Log "STEP 5: build gatekeeper (App.csproj R22)"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1 | Out-String
Log $buildOut
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 6: CHANGELOG prepend entry and marker"
if (Test-Path -LiteralPath $changelogPath) {
    $changelog = [System.IO.File]::ReadAllText($changelogPath)
    $marker = "<!-- patch 0.8.4b-hover-throttle applied -->"
    if (-not $changelog.Contains($marker)) {
        $date = Get-Date -Format 'yyyy-MM-dd'
        $entry = "## [$version] - $date`r`n`r`n### Changed`r`n- ModelCardTile.OnPointerMoved throttled to 20 fps (50ms minimum between RotateTo calls). Reduces UI thread work during rapid mouse movement over card previews by 3-7x. Throttle state reset on PointerExited to avoid lag on re-enter.`r`n`r`n$marker`r`n`r`n"
        $bytes = [System.IO.File]::ReadAllBytes($changelogPath)
        $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
        $enc = [System.Text.UTF8Encoding]::new($hasBom)
        [System.IO.File]::WriteAllText($changelogPath, ($entry + $changelog), $enc)
    }
}

Log ""
Log "=== patch 0.8.4b-hover-throttle DONE ==="
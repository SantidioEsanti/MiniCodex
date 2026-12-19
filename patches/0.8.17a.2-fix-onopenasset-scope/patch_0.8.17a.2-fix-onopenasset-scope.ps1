# patch_0.8.17a.2-fix-onopenasset-scope.ps1 - Persist onOpenAsset as field
Write-Host "=== MiniCodex patch 0.8.17a.2-fix-onopenasset-scope STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.17a.2-fix-onopenasset-scope'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$target        = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardViewModel.cs'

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
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount (first 60: '$($Old.Substring(0,[Math]::Min(60,$Old.Length)))')"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"
Log "target      = $target"

# STEP 1: Backup
Log "STEP 1: backup ModelCardViewModel.cs"
Copy-Item -LiteralPath $target -Destination (Join-Path $backupDir "ModelCardViewModel.cs.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight (R21, A9)
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)

$anchorField = '    private readonly IAssetRepository? _assets;'
$cnt1 = [regex]::Matches($content, [regex]::Escape($anchorField)).Count
Log "  gate1: _assets field anchor count = $cnt1 (must be 1)"
Assert ($cnt1 -eq 1) "_assets field anchor count=$cnt1 - file state unexpected"

$anchorAssign = '        _assets = assets;'
$cnt2 = [regex]::Matches($content, [regex]::Escape($anchorAssign)).Count
Log "  gate2: _assets assignment anchor count = $cnt2 (must be 1)"
Assert ($cnt2 -eq 1) "_assets assignment anchor count=$cnt2"

$anchorUsage = 'HoverAssets.Add(new CardAssetThumbnail(img, onOpenAsset ?? (_ => { })));'
$cnt3 = [regex]::Matches($content, [regex]::Escape($anchorUsage)).Count
Log "  gate3: HoverAssets.Add anchor count = $cnt3 (must be 1)"
Assert ($cnt3 -eq 1) "HoverAssets.Add anchor count=$cnt3 - not in 0.8.17a state"

$cnt4 = [regex]::Matches($content, [regex]::Escape('private readonly Action<Asset> _onOpenAsset;')).Count
Log "  gate4: _onOpenAsset field count = $cnt4 (must be 0)"
Assert ($cnt4 -eq 0) "_onOpenAsset field already present - patch may already be applied"

$cnt5 = [regex]::Matches($content, [regex]::Escape('_onOpenAsset = onOpenAsset ?? (_ => { });')).Count
Log "  gate5: _onOpenAsset assignment count = $cnt5 (must be 0)"
Assert ($cnt5 -eq 0) "_onOpenAsset assignment already present - patch may already be applied"

# STEP 3: Add _onOpenAsset field
Log "STEP 3: add _onOpenAsset field"
$newField = '    private readonly IAssetRepository? _assets;' + "`r`n" + '    private readonly Action<Asset> _onOpenAsset;'
$content = Replace-Exact -Content $content -Old $anchorField -New $newField -ExpectedCount 1
Log "  step3: field added"

# STEP 4: Add assignment in ctor
Log "STEP 4: add _onOpenAsset assignment in ctor"
$newAssign = '        _assets = assets;' + "`r`n" + '        _onOpenAsset = onOpenAsset ?? (_ => { });'
$content = Replace-Exact -Content $content -Old $anchorAssign -New $newAssign -ExpectedCount 1
Log "  step4: assignment added"

# STEP 5: Use field instead of param in LoadHoverAssetsAsync
Log "STEP 5: use _onOpenAsset in LoadHoverAssetsAsync"
$content = Replace-Exact -Content $content -Old $anchorUsage -New 'HoverAssets.Add(new CardAssetThumbnail(img, _onOpenAsset));' -ExpectedCount 1
Log "  step5: usage updated"

[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

# STEP 6: Build
Log "STEP 6: build gatekeeper (App.csproj, Debug)"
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

# STEP 7: CHANGELOG
Log "STEP 7: CHANGELOG"
$marker = '<!-- patch 0.8.17a.2-fix-onopenasset-scope applied -->'
$entry = @'
## 0.8.17a.2 - Fix onOpenAsset scope in ModelCardViewModel

- CS0103 at line 146: onOpenAsset referenced in LoadHoverAssetsAsync, but it was a ctor parameter (not visible in instance methods).
- Fix: persist onOpenAsset as private field _onOpenAsset; use field in LoadHoverAssetsAsync.
- Root cause different from 0.8.17a.1 (that was lexical: orphaned semicolons). R17 not triggered.
- Also fixes the unused-parameter warning the compiler would have raised.

'@
if (Test-Path $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    if ($cl.Contains($marker)) { Log "  marker already present - skipping" }
    else {
        $cl2 = $entry + $marker + "`r`n`r`n" + $cl
        [System.IO.File]::WriteAllText($changelogPath, $cl2, (New-Object System.Text.UTF8Encoding($false)))
        Log "  prepended entry + marker"
    }
}

Log ""
Log "=== patch $version DONE ==="
Write-Host ""
Write-Host "Smoke (run manually, R24 absolute path):"
Write-Host "  dotnet run --project 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'"
Write-Host ""
Write-Host "Expected: app starts. No visual change yet (lightbox UI pending 0.8.17b)."
Write-Host "Click thumbnail: no window; no crash; IsLightboxOpen=true silently."
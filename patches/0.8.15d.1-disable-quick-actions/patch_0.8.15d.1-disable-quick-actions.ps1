# patch_0.8.15d.1-disable-quick-actions.ps1 - Disable hover quick-actions (keep markup)
Write-Host "=== MiniCodex patch 0.8.15d.1-disable-quick-actions STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.15d.1-disable-quick-actions'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$target        = Join-Path $projectRoot 'src\MiniCodex.App\Views\ModelCardTile.axaml'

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
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"
Log "target      = $target"

# STEP 1: Backup (R5, R6)
Log "STEP 1: backup ModelCardTile.axaml"
$bkPath = Join-Path $backupDir "ModelCardTile.axaml.bak_$version"
Copy-Item -LiteralPath $target -Destination $bkPath -Force
Log "  backed up -> $bkPath"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)
$sha = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
Log "  SHA256 prefix: $($sha.Substring(0,16)) (PACK after 0.8.15d: CE8BF4E36B1E)"
if ($sha.Substring(0,16) -ne 'CE8BF4E36B1E') {
    Log "  WARN: SHA256 differs from PACK; proceeding on anchor-gate only"
}

$anchorOld = '                <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Bottom"' + "`r`n" +
             '                            Margin="8" Spacing="4" IsVisible="{Binding IsHovered}">'

$cntOld = [regex]::Matches($content, [regex]::Escape($anchorOld)).Count
Log "  gate1: quick-actions StackPanel anchor count = $cntOld (must be 1)"
Assert ($cntOld -eq 1) "quick-actions StackPanel anchor not found or ambiguous"

$cntNew = [regex]::Matches($content, [regex]::Escape('0.8.15d.1: quick actions disabled')).Count
Log "  gate2: disable-comment count = $cntNew (must be 0)"
Assert ($cntNew -eq 0) "disable-comment already present - patch may already be applied"

$cntFalse = [regex]::Matches($content, [regex]::Escape('Margin="8" Spacing="4" IsVisible="False">')).Count
Log "  gate3: IsVisible=False anchor count = $cntFalse (must be 0)"
Assert ($cntFalse -eq 0) "IsVisible=False already present - patch may already be applied"

# STEP 3: disable via IsVisible=False, keep markup
Log "STEP 3: disable quick-actions (IsVisible=False), keep buttons"
$anchorNew = '                <!-- 0.8.15d.1: quick actions disabled; set IsVisible="{Binding IsHovered}" to re-enable -->' + "`r`n" +
             '                <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Bottom"' + "`r`n" +
             '                            Margin="8" Spacing="4" IsVisible="False">'

$content = Replace-Exact -Content $content -Old $anchorOld -New $anchorNew -ExpectedCount 1
Log "  inserted [disable-comment + IsVisible=False]"

[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

# STEP 4: build gatekeeper
Log "STEP 4: build gatekeeper (App.csproj, Debug)"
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

# STEP 5: CHANGELOG
Log "STEP 5: CHANGELOG prepend entry + marker"
$marker = '<!-- patch 0.8.15d.1-disable-quick-actions applied -->'
$entry = @'
## 0.8.15d.1 - Disable hover quick-actions (markup kept)

- ModelCardTile.axaml: bottom-right quick-action panel (Slicer/Editor/Folder) hidden via IsVisible=False.
- Markup preserved; re-enable by setting IsVisible="{Binding IsHovered}" (see inline comment).
- Context menu (right click) covers all the same actions, so UX is not degraded.
- Mechanism documented: 0.8.15d added it; 0.8.15d.1 disables it.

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
}

Log ""
Log "=== patch $version DONE ==="
Write-Host ""
Write-Host "Smoke (run manually, R24 absolute path):"
Write-Host "  dotnet run --project 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'"
Write-Host ""
Write-Host "Expected: hover no longer shows Slicer/Editor/Folder buttons."
Write-Host "Context menu (right click) still has all actions. Card otherwise unchanged."
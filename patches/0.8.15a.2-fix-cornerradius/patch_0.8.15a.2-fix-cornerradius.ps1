# patch_0.8.15a.2-fix-cornerradius.ps1 - Fix CornerRadius Value= syntax in Theme.axaml
Write-Host "=== MiniCodex patch 0.8.15a.2-fix-cornerradius STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.15a.2-fix-cornerradius'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$themeAxaml    = Join-Path $projectRoot 'src\MiniCodex.App\Theme.axaml'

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
Log "themeAxaml  = $themeAxaml"

# STEP 1: Backup (R5, R6) - only Theme.axaml
Log "STEP 1: backup Theme.axaml"
$bkPath = Join-Path $backupDir "Theme.axaml.bak_$version"
Copy-Item -LiteralPath $themeAxaml -Destination $bkPath -Force
Log "  backed up -> $bkPath"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
Assert (Test-Path -LiteralPath $themeAxaml) "Theme.axaml missing - was 0.8.15a.1 applied?"

$themeContent = [System.IO.File]::ReadAllText($themeAxaml)

$badCard = '    <CornerRadius x:Key="Card.CornerRadius" Value="8" />'
$badOverlay = '    <CornerRadius x:Key="Overlay.CornerRadius" Value="12" />'

$cnt1 = [regex]::Matches($themeContent, [regex]::Escape($badCard)).Count
$cnt2 = [regex]::Matches($themeContent, [regex]::Escape($badOverlay)).Count
Log "  gate1: bad Card.CornerRadius line count = $cnt1 (must be 1)"
Log "  gate2: bad Overlay.CornerRadius line count = $cnt2 (must be 1)"
Assert ($cnt1 -eq 1) "bad Card.CornerRadius anchor not found or ambiguous"
Assert ($cnt2 -eq 1) "bad Overlay.CornerRadius anchor not found or ambiguous"

$cntFixed = [regex]::Matches($themeContent, [regex]::Escape('<CornerRadius x:Key="Card.CornerRadius">8</CornerRadius>')).Count
Log "  gate3: fixed Card.CornerRadius count = $cntFixed (must be 0)"
Assert ($cntFixed -eq 0) "already fixed - patch may already be applied"

# STEP 3: fix both lines (struct initialization via content, not Value=)
Log "STEP 3: replace Value= with content form"
$goodCard = '    <CornerRadius x:Key="Card.CornerRadius">8</CornerRadius>'
$goodOverlay = '    <CornerRadius x:Key="Overlay.CornerRadius">12</CornerRadius>'

$themeContent = Replace-Exact -Content $themeContent -Old $badCard -New $goodCard -ExpectedCount 1
Log "  replaced [Card.CornerRadius]"
$themeContent = Replace-Exact -Content $themeContent -Old $badOverlay -New $goodOverlay -ExpectedCount 1
Log "  replaced [Overlay.CornerRadius]"

[System.IO.File]::WriteAllText($themeAxaml, $themeContent, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $themeAxaml"

# STEP 4: build gatekeeper (R19, R22, Debug)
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

# STEP 5: CHANGELOG (R10)
Log "STEP 5: CHANGELOG prepend entry + marker"
$marker = '<!-- patch 0.8.15a.2-fix-cornerradius applied -->'
$entry = @'
## 0.8.15a.2 - Fix CornerRadius struct syntax in Theme.axaml

- AVLN2000/AVLN3000 at Theme.axaml lines 119, 124: CornerRadius has no Value property (struct).
- Fix: use content form <CornerRadius x:Key="...">N</CornerRadius> (matches existing App.axaml pattern).
- Affected: Card.CornerRadius, Overlay.CornerRadius.
- 0.8.15a.1 URI fix remains valid (Source="/Theme.axaml" works).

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
} else {
    Log "  WARN: CHANGELOG.md not found - skipping"
}

Log ""
Log "=== patch $version DONE ==="
Write-Host ""
Write-Host "Smoke (run manually, R24 absolute path):"
Write-Host "  dotnet run --project 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'"
Write-Host ""
Write-Host "Expected: app starts; appearance IDENTICAL to pre-0.8.15a state."
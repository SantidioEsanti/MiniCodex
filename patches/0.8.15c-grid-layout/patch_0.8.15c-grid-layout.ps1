# patch_0.8.15c-grid-layout.ps1 - Center cards, even spacing (UniformGridLayout)
Write-Host "=== MiniCodex patch 0.8.15c-grid-layout STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.15c-grid-layout'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$tileFile      = Join-Path $projectRoot 'src\MiniCodex.App\Views\ModelCardTile.axaml'
$libFile       = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.axaml'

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
Log "tileFile    = $tileFile"
Log "libFile     = $libFile"

# STEP 1: Backup (R5, R6)
Log "STEP 1: backup both files"
$bk1 = Join-Path $backupDir "ModelCardTile.axaml.bak_$version"
$bk2 = Join-Path $backupDir "LibraryView.axaml.bak_$version"
Copy-Item -LiteralPath $tileFile -Destination $bk1 -Force
Copy-Item -LiteralPath $libFile  -Destination $bk2 -Force
Log "  backed up -> $bk1"
Log "  backed up -> $bk2"

# STEP 2: Pre-flight (R21, A1, A9)
Log "STEP 2: pre-flight checks"

$tileContent = [System.IO.File]::ReadAllText($tileFile)
$libContent  = [System.IO.File]::ReadAllText($libFile)

$sha1 = (Get-FileHash -LiteralPath $tileFile -Algorithm SHA256).Hash
$sha2 = (Get-FileHash -LiteralPath $libFile  -Algorithm SHA256).Hash
Log "  tile SHA256 prefix: $($sha1.Substring(0,16)) (PACK after 0.8.15b: 80ECC019D4F9...)"
Log "  lib  SHA256 prefix: $($sha2.Substring(0,16)) (PACK expected:    55DC3500D7D3...)"
if ($sha1.Substring(0,16) -ne '80ECC019D4F9') {
    Log "  WARN tile SHA differs - proceeding on anchor-gate"
}
if ($sha2.Substring(0,16) -ne '55DC3500D7D3') {
    Log "  WARN lib SHA differs - proceeding on anchor-gate"
}

$oldTileMargin = 'x:DataType="vm:ModelCardViewModel" Margin="6,6,6,20" ClipToBounds="False">'
$cntTM = [regex]::Matches($tileContent, [regex]::Escape($oldTileMargin)).Count
Log "  gate1: tile Margin anchor count = $cntTM (must be 1)"
Assert ($cntTM -eq 1) "tile Margin anchor count=$cntTM - already applied or changed"

$cntTMnew = [regex]::Matches($tileContent, [regex]::Escape('x:DataType="vm:ModelCardViewModel" Margin="0" ClipToBounds="False">')).Count
Log "  gate2: tile Margin=0 count = $cntTMnew (must be 0)"
Assert ($cntTMnew -eq 0) "tile already Margin=0 - patch may already be applied"

$cntUni = [regex]::Matches($libContent, [regex]::Escape('<UniformGridLayout')).Count
Log "  gate3: UniformGridLayout count = $cntUni (must be 1)"
Assert ($cntUni -eq 1) "UniformGridLayout count=$cntUni - wrong file or changed"

$cntJust = [regex]::Matches($libContent, [regex]::Escape('ItemsJustification')).Count
Log "  gate4: ItemsJustification count = $cntJust (must be 0)"
Assert ($cntJust -eq 0) "ItemsJustification already present - patch may already be applied"

# STEP 3: fix ModelCardTile.axaml (remove Margin)
Log "STEP 3: ModelCardTile.axaml - remove Margin (goes into layout)"
$newTileMargin = 'x:DataType="vm:ModelCardViewModel" Margin="0" ClipToBounds="False">'
$tileContent = Replace-Exact -Content $tileContent -Old $oldTileMargin -New $newTileMargin -ExpectedCount 1
Log "  replaced [tile Margin]"

[System.IO.File]::WriteAllText($tileFile, $tileContent, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $tileFile"

# STEP 4: fix LibraryView.axaml (UniformGridLayout)
Log "STEP 4: LibraryView.axaml - center + even spacing"
$oldLayout = '                            <UniformGridLayout MinItemWidth="232" MinItemHeight="272"' + "`r`n" +
             '                                               MinColumnSpacing="0" MinRowSpacing="0"' + "`r`n" +
             '                                               ItemsStretch="Fill"' + "`r`n" +
             '                                               Orientation="Horizontal" />'

$newLayout = '                            <UniformGridLayout MinItemWidth="232" MinItemHeight="272"' + "`r`n" +
             '                                               MinColumnSpacing="16" MinRowSpacing="16"' + "`r`n" +
             '                                               ItemsStretch="None"' + "`r`n" +
             '                                               ItemsJustification="Center"' + "`r`n" +
             '                                               Orientation="Horizontal" />'

$libContent = Replace-Exact -Content $libContent -Old $oldLayout -New $newLayout -ExpectedCount 1
Log "  replaced [UniformGridLayout]"

[System.IO.File]::WriteAllText($libFile, $libContent, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $libFile"

# STEP 5: build gatekeeper (R19, R22, Debug)
Log "STEP 5: build gatekeeper (App.csproj, Debug)"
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

# STEP 6: CHANGELOG
Log "STEP 6: CHANGELOG prepend entry + marker"
$marker = '<!-- patch 0.8.15c-grid-layout applied -->'
$entry = @'
## 0.8.15c - Card grid: center + even spacing (HY3D-style)

- LibraryView.axaml UniformGridLayout: ItemsStretch Fill -> None (cards no longer stretch).
- Added ItemsJustification="Center" (group centered, virtualization preserved).
- MinColumnSpacing=0 -> 16, MinRowSpacing=0 -> 16 (even spacing).
- ModelCardTile.axaml Margin "6,6,6,20" -> "0" (spacing moved to layout).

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
Write-Host "Expected: cards centered in grid, equal 16px spacing between all cards,"
Write-Host "no stretch when window is wide."
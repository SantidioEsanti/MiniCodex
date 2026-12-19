# patch_0.8.15b.1-card-polish.ps1 - Remove "-" placeholder from StatusText
Write-Host "=== MiniCodex patch 0.8.15b.1-card-polish STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.15b.1-card-polish'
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
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"
Log "target      = $target"

# STEP 1: Backup (R5, R6)
Log "STEP 1: backup ModelCardViewModel.cs"
$bkPath = Join-Path $backupDir "ModelCardViewModel.cs.bak_$version"
Copy-Item -LiteralPath $target -Destination $bkPath -Force
Log "  backed up -> $bkPath"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)
$sha = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
Log "  SHA256 prefix: $($sha.Substring(0,16)) (PACK expected: 0EE165554F79FCDA)"
if ($sha.Substring(0,16) -ne '0EE165554F79FCDA') {
    Log "  WARN: SHA256 differs from PACK; proceeding on anchor-gate only"
}

$old = '    public string StatusText => Model.Status ?? "-";'
$cnt = [regex]::Matches($content, [regex]::Escape($old)).Count
Log "  gate1: StatusText anchor count = $cnt (must be 1)"
Assert ($cnt -eq 1) "StatusText anchor count=$cnt - already applied or changed"

$cntNew = [regex]::Matches($content, [regex]::Escape('Model.Status ?? ""')).Count
Log "  gate2: new StatusText count = $cntNew (must be 0)"
Assert ($cntNew -eq 0) "Already replaced - patch may already be applied"

# STEP 3: replace
Log "STEP 3: replace StatusText"
$new = '    public string StatusText => Model.Status ?? "";'
$content = Replace-Exact -Content $content -Old $old -New $new -ExpectedCount 1
Log "  replaced [StatusText]"

[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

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

# STEP 5: CHANGELOG
Log "STEP 5: CHANGELOG prepend entry + marker"
$marker = '<!-- patch 0.8.15b.1-card-polish applied -->'
$entry = @'
## 0.8.15b.1 - Card polish: remove "-" from StatusText

- ModelCardViewModel.StatusText: "-" -> "" (empty) when Model.Status is null.
- Visual: no more dash at bottom-right of card info panel.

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
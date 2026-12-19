# patch_0.3.0a-recovery.ps1 - Recovery for 0.3.0: update CHANGELOG (version already set in csproj, About is dynamic)

$version = '0.3.0a-recovery'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.3.0a-recovery STARTING ==="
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

if (-not (Test-Path -LiteralPath $patchDir)) { New-Item -ItemType Directory -Force -Path $patchDir | Out-Null }
if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Force -Path $backupDir | Out-Null }
Set-Location -LiteralPath $projectRoot

$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log ("projectRoot=" + $projectRoot + " version=" + $version)
Log ("backupDir=" + $backupDir)

Log "STEP 1: backup"
if (Test-Path -LiteralPath $changelogPath) {
    Copy-Item -LiteralPath $changelogPath -Destination (Join-Path $backupDir 'CHANGELOG.md') -Force
    Log "  backup CHANGELOG.md"
}

Log "STEP 2: verify csproj version is 0.3.0"
$csprojPath = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$csprojContent = [System.IO.File]::ReadAllText($csprojPath)
Assert ($csprojContent.Contains("<Version>0.3.0</Version>")) "csproj must have <Version>0.3.0</Version>"
Log "  csproj version verified: 0.3.0"

Log "STEP 3: build gatekeeper (App.csproj R22, Release config)"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Release --nologo 2>&1 | Out-String
Log $buildOut
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 4: CHANGELOG prepend entry and marker"
if (Test-Path -LiteralPath $changelogPath) {
    $changelog = [System.IO.File]::ReadAllText($changelogPath)
    $marker = "<!-- patch 0.3.0 applied -->"
    if (-not $changelog.Contains($marker)) {
        $date = Get-Date -Format 'yyyy-MM-dd'
        $entry = "## [0.3.0] - $date`r`n`r`n### Changed`r`n- Major performance release. UI is now completely responsive on libraries up to 1000+ models. Warm reload is instant (6ms), cold scan preview generation is 2.6x faster. Top bar is now responsive.`r`n- Bumped project version to 0.3.0.`r`n`r`n$marker`r`n`r`n"
        $bytes = [System.IO.File]::ReadAllBytes($changelogPath)
        $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
        $enc = [System.Text.UTF8Encoding]::new($hasBom)
        [System.IO.File]::WriteAllText($changelogPath, ($entry + $changelog), $enc)
        Log "  prepend entry + marker"
    }
}

Log ""
Log "=== patch 0.3.0a-recovery DONE ==="
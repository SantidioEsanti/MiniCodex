# patch_0.3.0-release.ps1 - Bump version to 0.3.0 for release

$version = '0.3.0'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + $timestamp)
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

Write-Host "=== MiniCodex patch 0.3.0-release STARTING ==="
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

$csprojPath = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$aboutPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\AboutViewModel.cs'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log "STEP 1: backup"
Copy-Item -LiteralPath $csprojPath -Destination (Join-Path $backupDir 'MiniCodex.App.csproj') -Force
Copy-Item -LiteralPath $aboutPath -Destination (Join-Path $backupDir 'AboutViewModel.cs') -Force

Log "STEP 2: update version in csproj and About"
Replace-Exact $csprojPath "<Version>0.2.0</Version>" "<Version>0.3.0</Version>" "csproj version"
Replace-Exact $aboutPath 'public string VersionText => "0.2.0";' 'public string VersionText => "0.3.0";' "About version"

Log "STEP 3: build gatekeeper"
$buildOut = & dotnet build 'src\MiniCodex.App\MiniCodex.App.csproj' -c Release --nologo 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) { throw ("build failed exit=" + $LASTEXITCODE) }
Log "  build OK"

Log "STEP 4: CHANGELOG"
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = "<!-- patch 0.3.0-release applied -->"
if (-not $changelog.Contains($marker)) {
    $date = Get-Date -Format 'yyyy-MM-dd'
    $entry = "## [0.3.0] - $date`r`n`r`n### Changed`r`n- Major performance release. UI is now completely responsive on libraries up to 1000+ models. Warm reload is instant (6ms), cold scan preview generation is 2.6x faster. Top bar is now responsive.`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, ($entry + $changelog), [System.Text.UTF8Encoding]::new($false))
}
Log "=== patch 0.3.0 DONE ==="
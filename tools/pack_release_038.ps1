# pack_release_038.ps1 - Zip the portable build into a GitHub-release-ready archive
# Usage: powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\pack_release_038.ps1"
# Requires: dist\MiniCodex-v0.3.8-win-x64\ (produced by prepare_release_038.ps1)

$ErrorActionPreference = 'Stop'

$version     = '0.3.8'
$projectRoot = 'D:\AI\MiniCodex'
$distRoot    = Join-Path $projectRoot 'dist'
$srcDir      = Join-Path $distRoot ("MiniCodex-v$version-win-x64")
$zipPath     = Join-Path $distRoot ("MiniCodex-v$version-win-x64.zip")
$sumsPath    = Join-Path $distRoot 'SHA256SUMS.txt'

function Write-Step {
    param([string]$msg)
    Write-Host ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $msg)
}

Write-Step "MiniCodex pack v$version"
Write-Step "srcDir  = $srcDir"
Write-Step "zipPath = $zipPath"

# STEP 1: verify source
Write-Step "STEP 1: verify source folder"
if (-not (Test-Path -LiteralPath $srcDir)) {
    throw "source folder not found: $srcDir. Run prepare_release_038.ps1 first."
}
if (-not (Test-Path -LiteralPath (Join-Path $srcDir 'MiniCodex.exe'))) {
    throw "MiniCodex.exe not found in $srcDir. Build first."
}
Write-Step "  OK: source ready"

# STEP 2: remove previous zip
Write-Step "STEP 2: remove previous zip (if any)"
if (Test-Path -LiteralPath $zipPath) {
    Remove-Item -LiteralPath $zipPath -Force
    Write-Step "  removed old: $zipPath"
}

# STEP 3: compress
Write-Step "STEP 3: compress -> zip (Optimal level)"
Compress-Archive -Path $srcDir -DestinationPath $zipPath -CompressionLevel Optimal -Force
Write-Step "  zip created"

# STEP 4: size + SHA256
Write-Step "STEP 4: size + SHA256"
$zipInfo = Get-Item -LiteralPath $zipPath
$sizeMB  = [Math]::Round($zipInfo.Length / 1MB, 2)
$sizeKB  = [Math]::Round($zipInfo.Length / 1KB, 1)
$sha     = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash

Write-Step "  file:   $($zipInfo.Name)"
Write-Step "  size:   $sizeMB MB ($sizeKB KB)"
Write-Step "  sha256: $sha"

# STEP 5: write SHA256SUMS.txt
Write-Step "STEP 5: write SHA256SUMS.txt"
$line = "{0}  {1}" -f $sha, $zipInfo.Name
[System.IO.File]::WriteAllText($sumsPath, $line + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
Write-Step "  wrote: $sumsPath"

# STEP 6: summary
Write-Step "=== DONE ==="
Write-Step "Archive:   $zipPath"
Write-Step "Checksum:  $sumsPath"
Write-Step ""
Write-Step "Paste into GitHub release notes (Downloads table):"
Write-Step "  | File | Size | SHA256 |"
Write-Step "  |---|---|---|"
Write-Step ("  | {0} | {1} MB | {2} |" -f $zipInfo.Name, $sizeMB, $sha)
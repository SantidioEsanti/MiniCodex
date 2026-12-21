# prepare_release_038.ps1 - Build portable MiniCodex v0.3.8 (win-x64, self-contained)
# Usage: powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\prepare_release_038.ps1"
# Output: D:\AI\MiniCodex\dist\MiniCodex-v0.3.8-win-x64\

$ErrorActionPreference = 'Stop'

$version     = '0.3.8'
$projectRoot = 'D:\AI\MiniCodex'
$csproj      = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$distRoot    = Join-Path $projectRoot 'dist'
$publishDir  = Join-Path $distRoot ("MiniCodex-v$version-win-x64")

function Write-Step {
    param([string]$msg)
    Write-Host ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $msg)
}

Write-Step "MiniCodex release prep v$version"
Write-Step "projectRoot = $projectRoot"
Write-Step "publishDir  = $publishDir"

# STEP 1: verify csproj version
Write-Step "STEP 1: verify csproj version"
$csprojText = [System.IO.File]::ReadAllText($csproj)
$escVer = [regex]::Escape($version)
if ($csprojText -notmatch "<Version>$escVer</Version>") {
    throw "csproj Version is not $version. Bump it first (release sync patch)."
}
if ($csprojText -notmatch "<FileVersion>$escVer\.0</FileVersion>") {
    throw "csproj FileVersion is not $version.0. Bump it first."
}
Write-Step "  OK: csproj Version = $version"

# STEP 2: clean previous publish
Write-Step "STEP 2: clean previous publish"
if (Test-Path -LiteralPath $publishDir) {
    Remove-Item -LiteralPath $publishDir -Recurse -Force
    Write-Step "  removed old: $publishDir"
}
New-Item -ItemType Directory -Force -Path $publishDir | Out-Null
New-Item -ItemType Directory -Force -Path $distRoot | Out-Null

# STEP 3: dotnet publish (self-contained win-x64)
Write-Step "STEP 3: dotnet publish (Release, win-x64, self-contained)"
$publishArgs = @(
    'publish', $csproj,
    '-c', 'Release',
    '-r', 'win-x64',
    '--self-contained', 'true',
    '-p:PublishSingleFile=false',
    '-p:PublishReadyToRun=false',
    '-p:PublishTrimmed=false',
    '-p:NuGetAudit=false',
    '-o', $publishDir
)
$buildOut = & dotnet @publishArgs 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Write-Host "  $_" }
if ($buildExit -ne 0) { throw "dotnet publish failed with exit code $buildExit" }
Write-Step "  publish OK"

# STEP 4: copy lang files
Write-Step "STEP 4: copy lang files"
$langSrc = Join-Path $projectRoot 'lang'
$langDst = Join-Path $publishDir 'lang'
if (Test-Path -LiteralPath $langSrc) {
    New-Item -ItemType Directory -Force -Path $langDst | Out-Null
    $copied = 0
    Get-ChildItem -LiteralPath $langSrc -Filter '*.json' | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $langDst $_.Name) -Force
        $copied++
    }
    Write-Step "  copied $copied lang files -> $langDst"
} else {
    Write-Step "  WARN: lang folder not found at $langSrc"
}

# STEP 5: copy default background (docs/bg.jpg -> data/backgrounds/bg.jpg)
Write-Step "STEP 5: copy default background (docs/bg.jpg)"
$bgSrc = Join-Path $projectRoot 'docs\bg.jpg'
if (Test-Path -LiteralPath $bgSrc) {
    $bgDstDir = Join-Path $publishDir 'data\backgrounds'
    New-Item -ItemType Directory -Force -Path $bgDstDir | Out-Null
    Copy-Item -LiteralPath $bgSrc -Destination (Join-Path $bgDstDir 'bg.jpg') -Force
    Write-Step "  copied docs/bg.jpg -> data/backgrounds/bg.jpg"
} else {
    Write-Step "  WARN: docs/bg.jpg not found; default gradient fallback will apply"
}
Write-Step "  NOTE: data/theme.json NOT shipped - first run creates it with defaults"
Write-Step "        (Background.Image = 'backgrounds/bg.jpg')"

# STEP 6: write README.txt
Write-Step "STEP 6: write README.txt"
$readmeLines = @(
    "MiniCodex v$version - Portable 3D Model Library",
    "",
    "Requirements:",
    "  - Windows 10 or 11 (x64)",
    "  - No .NET 8 runtime needed (self-contained)",
    "",
    "Quick start:",
    "  1. Extract this folder anywhere",
    "  2. Run MiniCodex.exe",
    "  3. Library -> Scan folder -> select your 3D models directory",
    "",
    "First launch creates the data/ folder:",
    "  data/library.db    - SQLite database (models, tags, collections)",
    "  data/theme.json    - Theme colors, shadows, background settings (editable)",
    "  data/cache/        - Preview PNG cache (regenerable)",
    "  data/assets/       - Imported reference/photo assets",
    "  data/backgrounds/  - Photo background images + blurred caches",
    "",
    "Customization:",
    "  - Settings -> Appearance: pick a background image, adjust blur and dim",
    "  - Settings -> Integrations: configure slicers and 3D editors",
    "  - Advanced: edit data/theme.json directly, restart the app",
    "",
    "Default background: data/backgrounds/bg.jpg",
    "",
    "Project: https://github.com/SantidioEsanti/MiniCodex",
    "License: MIT"
)
$readme = $readmeLines -join "`r`n"
[System.IO.File]::WriteAllText((Join-Path $publishDir 'README.txt'), $readme, (New-Object System.Text.UTF8Encoding($false)))
Write-Step "  wrote README.txt"

# STEP 7: size summary
Write-Step "STEP 7: size summary"
$allFiles = @(Get-ChildItem -LiteralPath $publishDir -Recurse -File)
$totalBytes = ($allFiles | Measure-Object -Property Length -Sum).Sum
$totalMB = [Math]::Round($totalBytes / 1MB, 2)
$exePath = Join-Path $publishDir 'MiniCodex.exe'
$exeExists = Test-Path -LiteralPath $exePath
Write-Step "  files:      $($allFiles.Count)"
Write-Step "  total size: $totalMB MB"
Write-Step "  exe:        $(if ($exeExists) { 'OK' } else { 'MISSING' })"

if (-not $exeExists) { throw "MiniCodex.exe not produced - publish failed" }

Write-Step "=== READY: $publishDir ==="
Write-Step "Next: run tools\pack_release_038.ps1 to produce the zip"